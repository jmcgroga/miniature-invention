import SwiftUI
import Foundation

extension Notification.Name {
    static let showSettings = Notification.Name("showSettings")
}

@main
struct SnCmdbMapApp: App {
    @State private var commandLineArgs = CommandLineArgs()
    
    init() {
        // Parse command line arguments on app startup
        _commandLineArgs = State(initialValue: parseCommandLineArguments())
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView(commandLineArgs: commandLineArgs)
        }
        .windowStyle(.titleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    NotificationCenter.default.post(name: .showSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

struct CommandLineArgs {
    let sourceTable: String?
    let targetTable: String?
    let showHelp: Bool
    
    init(sourceTable: String? = nil, targetTable: String? = nil, showHelp: Bool = false) {
        self.sourceTable = sourceTable
        self.targetTable = targetTable
        self.showHelp = showHelp
    }
}

func parseCommandLineArguments() -> CommandLineArgs {
    let arguments = CommandLine.arguments
    
    // Check for help option
    if arguments.contains("-h") || arguments.contains("--help") {
        printHelpMessage()
        return CommandLineArgs(showHelp: true)
    }
    
    // Parse positional arguments (skip the first argument which is the program name)
    let positionalArgs = arguments.dropFirst().filter { !$0.hasPrefix("-") }
    
    let sourceTable = positionalArgs.count > 0 ? String(positionalArgs[positionalArgs.startIndex]) : nil
    let targetTable = positionalArgs.count > 1 ? String(positionalArgs[positionalArgs.index(positionalArgs.startIndex, offsetBy: 1)]) : nil
    
    if let source = sourceTable, let target = targetTable {
        print("Command line arguments: source='\(source)', target='\(target)'")
    } else if let source = sourceTable {
        print("Command line arguments: source='\(source)', target=<none>")
    }
    
    return CommandLineArgs(sourceTable: sourceTable, targetTable: targetTable)
}

func printHelpMessage() {
    print("""
    ServiceNow CMDB Relationship Mapper
    
    USAGE:
        SnCmdbMap [source_table] [target_table] [OPTIONS]
    
    ARGUMENTS:
        source_table    Optional source table name (e.g., cmdb_ci_datacenter)
        target_table    Optional target table name (e.g., cmdb_ci_aix_server)
    
    OPTIONS:
        -h, --help      Show this help message
    
    ENVIRONMENT VARIABLES:
        CMDB_DATA_DIR   Directory containing ServiceNow JSON data files
                        If set, data will be loaded automatically on startup
    
    DESCRIPTION:
        A SwiftUI application for analyzing ServiceNow Configuration Management 
        Database (CMDB) table relationships and visualizing paths between tables.
        
        If source and target tables are provided via command line, they will be
        automatically selected when data is loaded. If CMDB_DATA_DIR environment
        variable is set, data will be loaded automatically from that directory.
    
    EXAMPLES:
        # Interactive mode
        SnCmdbMap
        
        # With command line tables
        SnCmdbMap cmdb_ci_datacenter cmdb_ci_aix_server
        
        # With environment variable
        export CMDB_DATA_DIR="/path/to/cmdb/data"
        SnCmdbMap cmdb_ci_datacenter cmdb_ci_aix_server
        
        # Show help
        SnCmdbMap -h
    
    DATA FILES:
        The application requires ServiceNow JSON data files including:
        - sys_db_object.json (table definitions)
        - cmdb_rel_type.json (relationship types) 
        - cmdb_rel_type_suggest.json (suggested relationships)
        - em_suggested_relation_type.json (extended relationships, optional)
    
    Data can be loaded via:
    1. CMDB_DATA_DIR environment variable (automatic)
    2. "Load Data" button in the GUI (interactive)
    """)
}

struct ContentView: View {
    @StateObject private var dataManager = DataManager()
    let commandLineArgs: CommandLineArgs
    @State private var showingSettings = false
    @State private var hasConfiguredDirectory = UserDefaults.standard.string(forKey: "DataDirectory") != nil
    
    var body: some View {
        HSplitView {
            // Left section - Source and Target table selection
            VStack(spacing: 0) {
                HSplitView {
                    // Source table selection
                    VStack(spacing: 0) {
                        HStack {
                            Text("Source Table")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.blue)
                            Spacer()
                        }
                        .padding()
                        .background(Color(NSColor.windowBackgroundColor))
                        .overlay(
                            Rectangle()
                                .frame(height: 1)
                                .foregroundColor(Color(NSColor.separatorColor)),
                            alignment: .bottom
                        )
                        
                        TableTreeView(dataManager: dataManager, mode: .source)
                            .background(Color(NSColor.controlBackgroundColor))
                    }
                    
                    // Target table selection
                    VStack(spacing: 0) {
                        HStack {
                            Text("Target Table")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.green)
                            Spacer()
                        }
                        .padding()
                        .background(Color(NSColor.windowBackgroundColor))
                        .overlay(
                            Rectangle()
                                .frame(height: 1)
                                .foregroundColor(Color(NSColor.separatorColor)),
                            alignment: .bottom
                        )
                        
                        TableTreeView(dataManager: dataManager, mode: .target)
                            .background(Color(NSColor.controlBackgroundColor))
                    }
                }
                
                // Button bar below tree views
                buttonBarView
            }
            .frame(minWidth: 600, idealWidth: 700, maxWidth: 800)
            
            // Right main area - Graph view
            VStack(spacing: 0) {
                headerView
                GraphView(dataManager: dataManager)
                    .background(Color(NSColor.windowBackgroundColor))
            }
            .frame(minWidth: 500)
        }
        .navigationTitle("ServiceNow CMDB Relationship Mapper")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if dataManager.isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
                
                Menu {
                    Button("About") {
                        showAbout()
                    }
                    
                    Divider()
                    
                    Button("GitHub Repository") {
                        if let url = URL(string: "https://github.com/jmcgroga/turbo-robot") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert("Error", isPresented: .constant(dataManager.errorMessage != nil)) {
            Button("OK") {
                dataManager.errorMessage = nil
            }
        } message: {
            Text(dataManager.errorMessage ?? "")
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView(dataManager: dataManager)
        }
        .onReceive(NotificationCenter.default.publisher(for: .showSettings)) { _ in
            showingSettings = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            hasConfiguredDirectory = UserDefaults.standard.string(forKey: "DataDirectory") != nil
        }
        .onAppear {
            // Check for saved data directory setting and auto-load
            checkAndLoadFromSavedDirectory()
            
            // Set command line arguments when the view appears
            if let source = commandLineArgs.sourceTable {
                dataManager.setInitialSourceTable(source)
            }
            if let target = commandLineArgs.targetTable {
                dataManager.setInitialTargetTable(target)
            }
            
            // Check for CMDB_DATA_DIR environment variable and auto-load data
            checkAndLoadFromEnvironment()
        }
    }
    
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Relationship Graph")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                if let source = dataManager.selectedSourceTable,
                   let target = dataManager.selectedTargetTable {
                    Text("\(source) → \(target)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("Select source and target tables to visualize relationships")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            if !dataManager.graphNodes.isEmpty {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(dataManager.graphNodes.count) tables")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    Text("\(dataManager.graphEdges.count) relationships")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(NSColor.windowBackgroundColor))
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Color(NSColor.separatorColor)),
            alignment: .bottom
        )
    }
    
    private var buttonBarView: some View {
        HStack {
            // Left justified - Reload Data button
            Group {
                if !hasConfiguredDirectory {
                    Button("Load Data") {
                        Task {
                            let panel = NSOpenPanel()
                            panel.canChooseDirectories = true
                            panel.canChooseFiles = false
                            panel.allowsMultipleSelection = false 
                            panel.message = "Select directory containing ServiceNow JSON files"
                            
                            if panel.runModal() == .OK, let url = panel.url {
                                await dataManager.loadData(from: url)
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(dataManager.isLoading)
                } else {
                    Button("Reload Data") {
                        if let savedPath = UserDefaults.standard.string(forKey: "DataDirectory") {
                            let url = URL(fileURLWithPath: savedPath)
                            Task {
                                await dataManager.loadData(from: url)
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(dataManager.isLoading)
                }
            }
            
            Spacer()
            
            // Right justified - Generate Graph button
            if dataManager.selectedSourceTable != nil && dataManager.selectedTargetTable != nil {
                Button("Generate Graph") {
                    dataManager.generateGraph()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(Color(NSColor.windowBackgroundColor))
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Color(NSColor.separatorColor)),
            alignment: .top
        )
    }
    
    private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "ServiceNow CMDB Relationship Mapper"
        alert.informativeText = """
        A SwiftUI application for analyzing ServiceNow Configuration Management Database (CMDB) table relationships.
        
        Based on the turbo-robot Python project by jmcgroga.
        
        Features:
        • Load ServiceNow JSON data files
        • Browse tables in a hierarchical tree view
        • Visualize relationship paths between tables
        • Interactive graph with zoom and pan controls
        
        Select a directory containing ServiceNow JSON files (sys_db_object.json, cmdb_rel_type.json, etc.) to begin.
        """
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
    
    private func checkAndLoadFromSavedDirectory() {
        // Try to load from security-scoped bookmark first
        if let bookmarkData = UserDefaults.standard.data(forKey: "DataDirectoryBookmark") {
            do {
                var isStale = false
                let url = try URL(resolvingBookmarkData: bookmarkData, 
                                options: [.withSecurityScope], 
                                relativeTo: nil, 
                                bookmarkDataIsStale: &isStale)
                
                if isStale {
                    print("Bookmark is stale, clearing saved directory setting")
                    UserDefaults.standard.removeObject(forKey: "DataDirectoryBookmark")
                    UserDefaults.standard.removeObject(forKey: "DataDirectory")
                    dataManager.errorMessage = "Directory access expired. Please update Settings to reselect the data directory."
                    return
                }
                
                // Start accessing the security-scoped resource
                if url.startAccessingSecurityScopedResource() {
                    print("Found saved data directory bookmark: \(url.path)")
                    loadDataFromDirectory(url, useBookmark: true)
                } else {
                    print("Failed to start accessing security-scoped resource")
                    dataManager.errorMessage = "Failed to access saved directory. Please update Settings."
                }
            } catch {
                print("Failed to resolve bookmark: \(error)")
                // Fallback to path-based approach (for backward compatibility)
                loadFromSavedPath()
            }
        } else {
            // Fallback to path-based approach (for backward compatibility)
            loadFromSavedPath()
        }
    }
    
    private func loadFromSavedPath() {
        if let savedPath = UserDefaults.standard.string(forKey: "DataDirectory") {
            let url = URL(fileURLWithPath: savedPath)
            
            // Verify the directory still exists
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue {
                print("Found saved data directory setting: \(savedPath)")
                loadDataFromDirectory(url, useBookmark: false)
            } else {
                print("Warning: Saved data directory no longer exists: \(savedPath)")
                // Clear invalid setting
                UserDefaults.standard.removeObject(forKey: "DataDirectory")
                dataManager.errorMessage = "Saved data directory no longer exists. Please update Settings."
            }
        }
    }
    
    private func loadDataFromDirectory(_ url: URL, useBookmark: Bool) {
        // Validate required files exist
        let requiredFiles = ["sys_db_object.json", "cmdb_rel_type.json", "cmdb_rel_type_suggest.json"]
        let allFilesExist = requiredFiles.allSatisfy { filename in
            FileManager.default.fileExists(atPath: url.appendingPathComponent(filename).path)
        }
        
        if allFilesExist {
            // Load data from the saved directory
            Task {
                await dataManager.loadData(from: url)
                
                // Stop accessing security-scoped resource after loading
                if useBookmark {
                    url.stopAccessingSecurityScopedResource()
                }
            }
        } else {
            if useBookmark {
                url.stopAccessingSecurityScopedResource()
            }
            dataManager.errorMessage = "Saved data directory is missing required files. Please check Settings."
        }
    }
    
    private func checkAndLoadFromEnvironment() {
        // Only check environment variable if no saved directory setting exists
        if UserDefaults.standard.string(forKey: "DataDirectory") == nil {
            if let dataDir = ProcessInfo.processInfo.environment["CMDB_DATA_DIR"] {
                let url = URL(fileURLWithPath: dataDir)
                
                // Verify the directory exists
                var isDirectory: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue {
                    print("Found CMDB_DATA_DIR environment variable: \(dataDir)")
                    
                    // Load data from the specified directory
                    Task {
                        await dataManager.loadData(from: url)
                    }
                } else {
                    print("Warning: CMDB_DATA_DIR environment variable points to invalid directory: \(dataDir)")
                }
            } else {
                print("No saved directory setting or CMDB_DATA_DIR environment variable found, using interactive data loading")
            }
        }
    }
}

#Preview {
    ContentView(commandLineArgs: CommandLineArgs())
        .frame(width: 1000, height: 700)
}
