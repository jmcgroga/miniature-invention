import SwiftUI

struct TableTreeView: View {
    @ObservedObject var dataManager: DataManager
    let mode: TableTreeMode
    @State private var expandedNodes: Set<String> = []
    @State private var hasConfiguredDirectory = UserDefaults.standard.string(forKey: "DataDirectory") != nil
    
    // Search states
    @State private var isSearching = false
    @State private var searchText = ""
    @State private var originalValue: String?
    @FocusState private var isFieldFocused: Bool
    
    private var currentTreeNodes: [TableTreeNode] {
        switch mode {
        case .source:
            return dataManager.sourceTreeNodes
        case .target:
            return dataManager.targetTreeNodes
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !dataManager.hasLoadedData && currentTreeNodes.isEmpty && !dataManager.isLoading {
                emptyStateView
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    if dataManager.hasLoadedData {
                        selectionView
                    }
                    
                    if currentTreeNodes.isEmpty && dataManager.hasLoadedData {
                        // Show message when search results in no matches
                        VStack(spacing: 16) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 48))
                                .foregroundColor(.secondary)
                            
                            Text("No Results Found")
                                .font(.title2)
                                .fontWeight(.medium)
                            
                            Text("Try adjusting your search terms or clear the search to see all tables.")
                                .font(.body)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 2) {
                                ForEach(currentTreeNodes) { node in
                                    TreeNodeView(
                                        node: node,
                                        level: 0,
                                        expandedNodes: $expandedNodes,
                                        mode: mode,
                                        isSearching: $isSearching,
                                        dataManager: dataManager
                                    )
                                }
                            }
                            .padding(.horizontal, 8)
                        }
                    }
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            hasConfiguredDirectory = UserDefaults.standard.string(forKey: "DataDirectory") != nil
        }
    }
    
    private var selectionView: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Selection field based on mode
            VStack(alignment: .leading, spacing: 4) {
                selectionField
            }
            
            Text("💡 Click any table name to select, click ▶ to expand/collapse")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
    
    private var selectionField: some View {
        HStack {
            if isSearching {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                        .font(.caption)
                    
                    TextField("Search for \(mode == .source ? "source" : "target") table...", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption)
                        .focused($isFieldFocused)
                        .onChange(of: searchText) { _, newValue in
                            dataManager.updateSearchFilter(newValue, for: mode)
                            if !newValue.isEmpty {
                                let exactMatchPaths = dataManager.getPathsToExactMatches(newValue)
                                if !exactMatchPaths.isEmpty {
                                    expandedNodes = exactMatchPaths
                                } else {
                                    expandedNodes = Set(currentTreeNodes.map { $0.name })
                                }
                            }
                        }
                    
                    Button("Cancel") {
                        cancelSearch()
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                }
            } else {
                HStack {
                    if let selectedTable = (mode == .source ? dataManager.selectedSourceTable : dataManager.selectedTargetTable),
                       let table = getTableByName(selectedTable) {
                        Text("\(table.label) (\(table.name))")
                            .foregroundColor(mode == .source ? .blue : .green)
                    } else {
                        Text("Select \(mode == .source ? "source" : "target") table...")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(.gray.opacity(0.3), lineWidth: 1)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    startSearch()
                }
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder.badge.plus")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            Text("Load CMDB Data")
                .font(.title2)
                .fontWeight(.medium)
            
            Text("Select a directory containing ServiceNow JSON files to begin analyzing table relationships.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func countNodesRecursively(_ nodes: [TableTreeNode]) -> Int {
        return nodes.reduce(0) { total, node in
            total + 1 + countNodesRecursively(node.children)
        }
    }
    
    // MARK: - Search Functions
    
    private func startSearch() {
        originalValue = mode == .source ? dataManager.selectedSourceTable : dataManager.selectedTargetTable
        searchText = ""
        isSearching = true
        
        // Show full tree when starting to search
        if mode == .source {
            dataManager.sourceTreeNodes = dataManager.allTreeNodes
        } else {
            dataManager.targetTreeNodes = dataManager.allTreeNodes
        }
        
        dataManager.updateSearchFilter("", for: mode)
        isFieldFocused = true
    }
    
    private func cancelSearch() {
        isSearching = false
        searchText = ""
        dataManager.updateSearchFilter("", for: mode) // Clear search filter
        isFieldFocused = false
        // Restore original value if it was changed
        if let original = originalValue {
            if mode == .source {
                dataManager.selectedSourceTable = original
            } else {
                dataManager.selectedTargetTable = original
            }
        }
        originalValue = nil
        
        // Restore the selected table path view or show full tree if no selection
        dataManager.showSelectedTablePath(for: mode)
        
        // If there's a selected table, expand its path
        let selectedTable = mode == .source ? dataManager.selectedSourceTable : dataManager.selectedTargetTable
        if let tableName = selectedTable {
            let pathsToExpand = dataManager.getPathsToExactMatches(tableName)
            expandedNodes = pathsToExpand
        }
    }
    
    private func getTableByName(_ name: String) -> ServiceNowTable? {
        return dataManager.tables.first { $0.name == name }
    }
}

struct TreeNodeView: View {
    let node: TableTreeNode
    let level: Int
    @Binding var expandedNodes: Set<String>
    let mode: TableTreeMode
    @Binding var isSearching: Bool
    let dataManager: DataManager
    
    private var isExpanded: Bool {
        expandedNodes.contains(node.name)
    }
    
    private var isSelected: Bool {
        if mode == .source {
            return dataManager.selectedSourceTable == node.name
        } else {
            return dataManager.selectedTargetTable == node.name
        }
    }
    
    private var nodeColor: Color {
        if isSelected {
            return mode == .source ? .blue : .green
        }
        return .clear
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                HStack(spacing: 0) {
                    ForEach(0..<level, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.clear)
                            .frame(width: 20)
                    }
                    
                    // Just spacing where the expand button used to be
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 16, height: 16)
                }
                
                HStack(spacing: 4) {
                    nodeContentView
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectNode()
                        }
                    
                    // Add separate expand/collapse button for parent nodes
                    if !node.isLeaf {
                        Button(action: toggleExpansion) {
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                                .animation(.easeInOut(duration: 0.2), value: isExpanded)
                        }
                        .buttonStyle(.plain)
                        .help(isExpanded ? "Collapse" : "Expand")
                    }
                }
                
                Spacer()
            }
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(nodeColor)
                    .opacity(isSelected ? 0.3 : 0.0)
            )
            
            if isExpanded {
                ForEach(node.children) { child in
                    TreeNodeView(
                        node: child,
                        level: level + 1,
                        expandedNodes: $expandedNodes,
                        mode: mode,
                        isSearching: $isSearching,
                        dataManager: dataManager
                    )
                }
            }
        }
    }
    
    private var nodeContentView: some View {
        HStack(spacing: 6) {
            Image(systemName: node.isLeaf ? "table" : "folder")
                .font(.caption)
                .foregroundColor(node.isLeaf ? .blue : .orange)
                .frame(width: 16)
            
            Text(node.label)
                .font(.caption)
                .foregroundColor(.primary) // Make both leaf and parent text primary color
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
    
    
    private func toggleExpansion() {
        if isExpanded {
            expandedNodes.remove(node.name)
        } else {
            expandedNodes.insert(node.name)
        }
    }
    
    private func selectNode() {
        // Only allow selection if searching is active
        if isSearching {
            if mode == .source {
                dataManager.selectedSourceTable = node.name
            } else {
                dataManager.selectedTargetTable = node.name
            }
            isSearching = false
            dataManager.updateSearchFilter("", for: mode) // Clear search filter
            dataManager.resetGenerationState() // Reset when selection changes
            
            // Show only the path to the selected table
            dataManager.showSelectedTablePath(for: mode)
            
            // Expand the path to the selected table
            let pathsToExpand = dataManager.getPathsToExactMatches(node.name)
            expandedNodes = pathsToExpand
        }
    }
}

#Preview {
    TableTreeView(dataManager: DataManager(), mode: .source)
        .frame(width: 300, height: 500)
}
