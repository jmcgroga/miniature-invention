import SwiftUI

struct SettingsView: View {
    @ObservedObject var dataManager: DataManager
    @State private var selectedDirectory: URL?
    @State private var directoryPath: String = ""
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Settings")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.bottom, 10)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Data Directory")
                    .font(.headline)
                
                Text("Select the directory containing ServiceNow JSON files (sys_db_object.json, cmdb_rel_type.json, etc.)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                HStack {
                    TextField("No directory selected", text: $directoryPath)
                        .textFieldStyle(.roundedBorder)
                        .disabled(true)
                    
                    Button("Browse...") {
                        selectDirectory()
                    }
                    .buttonStyle(.bordered)
                    
                    if selectedDirectory != nil {
                        Button("Clear") {
                            clearDirectory()
                        }
                        .buttonStyle(.bordered)
                    }
                }
                
                if let error = dataManager.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.top, 4)
                }
            }
            
            Spacer()
            
            HStack {
                Spacer()
                
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                
                Button("Save") {
                    saveSettings()
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedDirectory == nil)
            }
        }
        .padding(20)
        .frame(width: 500, height: 300)
        .onAppear {
            loadCurrentSettings()
        }
    }
    
    private func selectDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Select directory containing ServiceNow JSON files"
        
        if panel.runModal() == .OK, let url = panel.url {
            selectedDirectory = url
            directoryPath = url.path
            
            // Validate directory contains required files
            validateDirectory(url)
        }
    }
    
    private func clearDirectory() {
        selectedDirectory = nil
        directoryPath = ""
        dataManager.errorMessage = nil
        
        // Clear both the path and bookmark from UserDefaults
        UserDefaults.standard.removeObject(forKey: "DataDirectory")
        UserDefaults.standard.removeObject(forKey: "DataDirectoryBookmark")
    }
    
    private func validateDirectory(_ directory: URL) {
        let requiredFiles = [
            "sys_db_object.json",
            "cmdb_rel_type.json",
            "cmdb_rel_type_suggest.json"
        ]
        
        var missingFiles: [String] = []
        
        for filename in requiredFiles {
            let fileURL = directory.appendingPathComponent(filename)
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                missingFiles.append(filename)
            }
        }
        
        if !missingFiles.isEmpty {
            dataManager.errorMessage = "Missing required files: \(missingFiles.joined(separator: ", "))"
        } else {
            dataManager.errorMessage = nil
        }
    }
    
    private func loadCurrentSettings() {
        // Try to load from security-scoped bookmark first
        if let bookmarkData = UserDefaults.standard.data(forKey: "DataDirectoryBookmark") {
            do {
                var isStale = false
                let url = try URL(resolvingBookmarkData: bookmarkData, 
                                options: [.withSecurityScope], 
                                relativeTo: nil, 
                                bookmarkDataIsStale: &isStale)
                
                if isStale {
                    print("Bookmark is stale, user will need to re-select directory")
                    // Clear stale bookmark
                    UserDefaults.standard.removeObject(forKey: "DataDirectoryBookmark")
                    UserDefaults.standard.removeObject(forKey: "DataDirectory")
                } else {
                    selectedDirectory = url
                    directoryPath = url.path
                    validateDirectory(url)
                }
            } catch {
                print("Failed to resolve bookmark: \(error)")
                // Fallback to path-based approach (for backward compatibility)
                loadFromPath()
            }
        } else {
            // Fallback to path-based approach (for backward compatibility)
            loadFromPath()
        }
    }
    
    private func loadFromPath() {
        if let savedPath = UserDefaults.standard.string(forKey: "DataDirectory") {
            let url = URL(fileURLWithPath: savedPath)
            if FileManager.default.fileExists(atPath: url.path) {
                selectedDirectory = url
                directoryPath = savedPath
                validateDirectory(url)
            } else {
                // Directory no longer exists, clear the setting
                UserDefaults.standard.removeObject(forKey: "DataDirectory")
            }
        }
    }
    
    private func saveSettings() {
        guard let directory = selectedDirectory else { return }
        
        // Validate one more time before saving
        validateDirectory(directory)
        
        if dataManager.errorMessage == nil {
            do {
                // Create security-scoped bookmark for persistent access
                let bookmarkData = try directory.bookmarkData(options: [.withSecurityScope], 
                                                            includingResourceValuesForKeys: nil, 
                                                            relativeTo: nil)
                
                // Save both the path and the bookmark
                UserDefaults.standard.set(directory.path, forKey: "DataDirectory")
                UserDefaults.standard.set(bookmarkData, forKey: "DataDirectoryBookmark")
                
                // Automatically load data from the selected directory
                Task {
                    await dataManager.loadData(from: directory)
                }
                
                dismiss()
            } catch {
                dataManager.errorMessage = "Failed to create bookmark for directory access: \(error.localizedDescription)"
            }
        }
    }
}

#Preview {
    SettingsView(dataManager: DataManager())
}