import Foundation
import Combine

enum TableTreeMode {
    case source
    case target
}

@MainActor
class DataManager: ObservableObject {
    @Published var tables: [ServiceNowTable] = []
    @Published var relationshipTypes: [RelationshipType] = []
    @Published var suggestedRelationships: [SuggestedRelationship] = []
    @Published var extendedSuggestedRelationships: [ExtendedSuggestedRelationship] = []
    @Published var packages: [ServiceNowPackage] = []
    @Published var sourceTreeNodes: [TableTreeNode] = []
    @Published var targetTreeNodes: [TableTreeNode] = []
    @Published var selectedSourceTable: String?
    @Published var selectedTargetTable: String?
    @Published var graphNodes: [GraphNode] = []
    @Published var graphEdges: [GraphEdge] = []
    @Published var pathGraphs: [PathGraph] = []
    @Published var isLoading = false
    @Published var isGeneratingGraph = false
    @Published var errorMessage: String?
    @Published var hasLoadedData = false
    @Published var hasAttemptedGeneration = false
    
    var allTreeNodes: [TableTreeNode] = []
    private var sourceSearchFilter: String = ""
    private var targetSearchFilter: String = ""
    private var currentPaths: [[String]] = []
    private var initialSourceTable: String?
    private var initialTargetTable: String?
    
    private var tablesByName: [String: ServiceNowTable] = [:]
    private var tablesBySysId: [String: ServiceNowTable] = [:]
    private var relationshipTypesById: [String: RelationshipType] = [:]
    
    // CMDB CI base table sys_id
    private let cmdbBaseSysId = "52d5ff8ce412021008dda4ccc40080e1"
    
    func loadData(from directory: URL) async {
        isLoading = true
        errorMessage = nil
        hasLoadedData = false
        
        // Clear any existing table selections when loading new data
        selectedSourceTable = nil
        selectedTargetTable = nil
        
        print("Loading CMDB data from: \(directory.path)")
        
        do {
            try await loadTables(from: directory)
            try await loadRelationshipTypes(from: directory)
            try await loadSuggestedRelationships(from: directory)
            try await loadExtendedSuggestedRelationships(from: directory)
            try await loadPackages(from: directory)
            buildTreeStructure()
            
            print("Successfully loaded \(tables.count) tables, \(relationshipTypes.count) relationship types, \(suggestedRelationships.count) suggested relationships")
            
            // Apply initial table selections from command line if provided
            applyInitialTableSelections()
            
            hasLoadedData = true
            isLoading = false
        } catch {
            let errorMsg = "Failed to load data from \(directory.path): \(error.localizedDescription)"
            print("Error: \(errorMsg)")
            errorMessage = errorMsg
            isLoading = false
        }
    }
    
    private func loadTables(from directory: URL) async throws {
        let tablesURL = directory.appendingPathComponent("sys_db_object.json")
        
        guard FileManager.default.fileExists(atPath: tablesURL.path) else {
            throw DataError.fileNotFound("sys_db_object.json not found in selected directory")
        }
        
        let data = try Data(contentsOf: tablesURL)
        
        do {
            let response = try JSONDecoder().decode(ServiceNowTableResponse.self, from: data)
            tables = response.records
            tablesByName = Dictionary(uniqueKeysWithValues: tables.map { ($0.name, $0) })
            tablesBySysId = Dictionary(uniqueKeysWithValues: tables.map { ($0.sysId, $0) })
        } catch {
            throw DataError.invalidFormat("Failed to parse sys_db_object.json: \(error.localizedDescription)")
        }
    }
    
    private func loadRelationshipTypes(from directory: URL) async throws {
        let relTypesURL = directory.appendingPathComponent("cmdb_rel_type.json")
        
        guard FileManager.default.fileExists(atPath: relTypesURL.path) else {
            throw DataError.fileNotFound("cmdb_rel_type.json not found in selected directory")
        }
        
        let data = try Data(contentsOf: relTypesURL)
        
        do {
            let response = try JSONDecoder().decode(RelationshipTypeResponse.self, from: data)
            relationshipTypes = response.records
            relationshipTypesById = Dictionary(uniqueKeysWithValues: relationshipTypes.map { ($0.sysId, $0) })
        } catch {
            throw DataError.invalidFormat("Failed to parse cmdb_rel_type.json: \(error.localizedDescription)")
        }
    }
    
    private func loadSuggestedRelationships(from directory: URL) async throws {
        let suggestedURL = directory.appendingPathComponent("cmdb_rel_type_suggest.json")
        
        guard FileManager.default.fileExists(atPath: suggestedURL.path) else {
            throw DataError.fileNotFound("cmdb_rel_type_suggest.json not found in selected directory")
        }
        
        let data = try Data(contentsOf: suggestedURL)
        
        do {
            let response = try JSONDecoder().decode(SuggestedRelationshipResponse.self, from: data)
            suggestedRelationships = response.records
        } catch {
            throw DataError.invalidFormat("Failed to parse cmdb_rel_type_suggest.json: \(error.localizedDescription)")
        }
    }
    
    private func loadExtendedSuggestedRelationships(from directory: URL) async throws {
        let extendedURL = directory.appendingPathComponent("em_suggested_relation_type.json")
        
        guard FileManager.default.fileExists(atPath: extendedURL.path) else {
            // This file is optional, don't throw an error if missing
            extendedSuggestedRelationships = []
            return
        }
        
        let data = try Data(contentsOf: extendedURL)
        
        do {
            let response = try JSONDecoder().decode(ExtendedSuggestedRelationshipResponse.self, from: data)
            extendedSuggestedRelationships = response.records
        } catch {
            throw DataError.invalidFormat("Failed to parse em_suggested_relation_type.json: \(error.localizedDescription)")
        }
    }
    
    private func loadPackages(from directory: URL) async throws {
        let packagesURL = directory.appendingPathComponent("sys_package.json")
        
        guard FileManager.default.fileExists(atPath: packagesURL.path) else {
            throw DataError.fileNotFound("sys_package.json not found in selected directory")
        }
        
        let data = try Data(contentsOf: packagesURL)
        
        do {
            let response = try JSONDecoder().decode(ServiceNowPackageResponse.self, from: data)
            packages = response.records
        } catch {
            throw DataError.invalidFormat("Failed to parse sys_package.json: \(error.localizedDescription)")
        }
    }
    
    private func isTableCMDBExtended(_ table: ServiceNowTable) -> Bool {
        // Check if this table or any of its parent classes extend from CMDB CI base table
        var currentTable = table
        var visited: Set<String> = []
        
        while true {
            // Avoid infinite loops
            if visited.contains(currentTable.sysId) {
                break
            }
            visited.insert(currentTable.sysId)
            
            // Check if current table is the CMDB CI base table
            if currentTable.sysId == cmdbBaseSysId {
                return true
            }
            
            // Traverse up the inheritance hierarchy
            guard let superClassId = currentTable.superClassOptional,
                  !superClassId.isEmpty,
                  let parentTable = tablesBySysId[superClassId] else {
                break
            }
            
            currentTable = parentTable
        }
        
        return false
    }
    
    private func buildTreeStructure() {
        // Filter to only include CMDB tables
        let cmdbTables = tables.filter { isTableCMDBExtended($0) }
        
        // Build inheritance hierarchy
        allTreeNodes = buildInheritanceTree(from: cmdbTables)
        
        // Initialize both tree views - show path if table is already selected, otherwise full tree
        showSelectedTablePath(for: .source)
        showSelectedTablePath(for: .target)
        
        // Apply current search filters
        applySourceSearchFilter()
        applyTargetSearchFilter()
    }
    
    private func buildInheritanceTree(from cmdbTables: [ServiceNowTable]) -> [TableTreeNode] {
        // Create a mapping of table sys_id to table for quick lookup
        let tableMap = Dictionary(uniqueKeysWithValues: cmdbTables.map { ($0.sysId, $0) })
        
        // Find root tables (tables that don't have a parent in our CMDB set or have no parent)
        var rootTables: [ServiceNowTable] = []
        var childrenByParent: [String: [ServiceNowTable]] = [:]
        
        for table in cmdbTables {
            if let superClassId = table.superClassOptional,
               !superClassId.isEmpty,
               let parentTable = tableMap[superClassId] {
                // This table has a parent in our CMDB set
                childrenByParent[parentTable.sysId, default: []].append(table)
            } else {
                // This is a root table
                rootTables.append(table)
            }
        }
        
        // Build tree nodes recursively starting from root tables
        return rootTables.map { rootTable in
            buildTreeNode(for: rootTable, childrenMap: childrenByParent, tableMap: tableMap)
        }.sorted { $0.label < $1.label }
    }
    
    private func buildTreeNode(for table: ServiceNowTable, childrenMap: [String: [ServiceNowTable]], tableMap: [String: ServiceNowTable]) -> TableTreeNode {
        let children = childrenMap[table.sysId, default: []].map { childTable in
            buildTreeNode(for: childTable, childrenMap: childrenMap, tableMap: tableMap)
        }.sorted { $0.label < $1.label }
        
        return TableTreeNode(name: table.name, label: table.label, children: children)
    }
    
    func updateSearchFilter(_ searchText: String, for mode: TableTreeMode) {
        switch mode {
        case .source:
            sourceSearchFilter = searchText.lowercased()
            applySourceSearchFilter()
        case .target:
            targetSearchFilter = searchText.lowercased()
            applyTargetSearchFilter()
        }
    }
    
    func getPathsToExactMatches(_ searchText: String) -> Set<String> {
        guard !searchText.isEmpty else { return Set() }
        
        let lowercaseSearch = searchText.lowercased()
        var pathsToExpand = Set<String>()
        
        for rootNode in allTreeNodes {
            findExactMatchPaths(in: rootNode, searchText: lowercaseSearch, currentPath: [], pathsToExpand: &pathsToExpand)
        }
        
        return pathsToExpand
    }
    
    func showSelectedTablePath(for mode: TableTreeMode) {
        let selectedTable: String?
        switch mode {
        case .source:
            selectedTable = selectedSourceTable
        case .target:
            selectedTable = selectedTargetTable
        }
        
        guard let tableName = selectedTable else {
            // No selection, show full tree
            if mode == .source {
                sourceTreeNodes = allTreeNodes
            } else {
                targetTreeNodes = allTreeNodes
            }
            return
        }
        
        // Filter tree to show only path to selected table
        let pathsToExpand = getPathsToExactMatches(tableName)
        
        if !pathsToExpand.isEmpty {
            // Create filtered tree showing only the path to the selected table
            let filteredNodes = allTreeNodes.compactMap { rootNode in
                filterTreeNodeToShowPath(rootNode, pathsToExpand: pathsToExpand)
            }
            
            if mode == .source {
                sourceTreeNodes = filteredNodes
            } else {
                targetTreeNodes = filteredNodes
            }
        } else {
            // Fallback to full tree if path not found
            if mode == .source {
                sourceTreeNodes = allTreeNodes
            } else {
                targetTreeNodes = allTreeNodes
            }
        }
    }
    
    private func filterTreeNodeToShowPath(_ node: TableTreeNode, pathsToExpand: Set<String>) -> TableTreeNode? {
        // Check if this node or any of its descendants are in the path
        let nodeInPath = pathsToExpand.contains(node.name)
        
        // Filter children recursively
        let filteredChildren = node.children.compactMap { child in
            filterTreeNodeToShowPath(child, pathsToExpand: pathsToExpand)
        }
        
        // Include this node if:
        // 1. The node itself is in the path, OR
        // 2. Any of its children are included (and thus are in the path)
        if nodeInPath || !filteredChildren.isEmpty {
            return TableTreeNode(
                name: node.name,
                label: node.label,
                children: filteredChildren
            )
        }
        
        return nil
    }
    
    private func findExactMatchPaths(in node: TableTreeNode, searchText: String, currentPath: [String], pathsToExpand: inout Set<String>) {
        let newPath = currentPath + [node.name]
        
        // Check for exact matches (case-insensitive)
        let nameMatches = node.name.lowercased() == searchText
        let labelMatches = node.label.lowercased() == searchText
        
        if nameMatches || labelMatches {
            // Add all nodes in the path to this exact match
            for pathNode in newPath {
                pathsToExpand.insert(pathNode)
            }
        }
        
        // Continue searching in children
        for child in node.children {
            findExactMatchPaths(in: child, searchText: searchText, currentPath: newPath, pathsToExpand: &pathsToExpand)
        }
    }
    
    private func applySourceSearchFilter() {
        if sourceSearchFilter.isEmpty {
            sourceTreeNodes = allTreeNodes
        } else {
            sourceTreeNodes = allTreeNodes.compactMap { rootNode in
                filterTreeNode(rootNode, with: sourceSearchFilter)
            }
        }
    }
    
    private func applyTargetSearchFilter() {
        if targetSearchFilter.isEmpty {
            targetTreeNodes = allTreeNodes
        } else {
            targetTreeNodes = allTreeNodes.compactMap { rootNode in
                filterTreeNode(rootNode, with: targetSearchFilter)
            }
        }
    }
    
    private func filterTreeNode(_ node: TableTreeNode, with searchFilter: String) -> TableTreeNode? {
        // Check if this node matches the search
        let nodeMatches = node.name.lowercased().contains(searchFilter) ||
                         node.label.lowercased().contains(searchFilter)
        
        // Filter children recursively
        let filteredChildren = node.children.compactMap { child in
            filterTreeNode(child, with: searchFilter)
        }
        
        // Include this node if:
        // 1. The node itself matches, OR
        // 2. Any of its children match (and thus are included)
        if nodeMatches || !filteredChildren.isEmpty {
            return TableTreeNode(
                name: node.name,
                label: node.label,
                children: filteredChildren
            )
        }
        
        return nil
    }
    
    
    func generateGraph() {
        Task {
            await performGraphGeneration()
        }
    }
    
    private func performGraphGeneration() async {
        hasAttemptedGeneration = true
        isGeneratingGraph = true
        
        guard let sourceTable = selectedSourceTable,
              let targetTable = selectedTargetTable else {
            graphNodes = []
            graphEdges = []
            pathGraphs = []
            isGeneratingGraph = false
            return
        }
        
        print("Starting graph generation from \(sourceTable) to \(targetTable)")
        let startTime = CFAbsoluteTimeGetCurrent()
        
        // Add a small delay to ensure the loading animation is visible
        try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 second
        
        let pathTables = findPath(from: sourceTable, to: targetTable)
        
        let endTime = CFAbsoluteTimeGetCurrent()
        print("Path finding completed in \(String(format: "%.2f", endTime - startTime)) seconds")
        
        // Validate all tables in path exist and filter out any that don't
        let validPathTables = pathTables.filter { tableName in
            let exists = tablesByName[tableName] != nil
            if !exists {
                print("Warning: Table '\(tableName)' in path not found in tablesByName")
            }
            return exists
        }
        
        // If no valid path found, clear all graph data
        if validPathTables.isEmpty {
            print("No valid path found between \(sourceTable) and \(targetTable)")
            graphNodes = []
            graphEdges = []
            pathGraphs = []
            currentPaths = []
            isGeneratingGraph = false
            return
        }
        
        graphNodes = validPathTables.compactMap { tableName in
            guard let table = tablesByName[tableName] else { return nil }
            let isSelected = tableName == sourceTable || tableName == targetTable
            return GraphNode(from: table, isSelected: isSelected)
        }
        
        let combinedGraph = buildCombinedGraph()
        
        // Generate PathGraphs if we have valid paths
        if !currentPaths.isEmpty {
            pathGraphs = generatePathGraphs(from: currentPaths, combinedGraph: combinedGraph)
        } else {
            pathGraphs = []
        }
        
        graphEdges = buildEdgesFromPaths(using: combinedGraph.edgeLabels)
        
        print("Generated graph with \(graphNodes.count) nodes and \(graphEdges.count) edges")
        print("Generated \(pathGraphs.count) path graphs")
        print("Path: \(validPathTables.joined(separator: " → "))")
        
        isGeneratingGraph = false
    }
    
    private func findPath(from source: String, to target: String) -> [String] {
        // Validate that both source and target tables exist
        guard tablesByName[source] != nil else {
            print("Warning: Source table '\(source)' not found")
            return []
        }
        guard tablesByName[target] != nil else {
            print("Warning: Target table '\(target)' not found")
            return []
        }
        
        let combinedGraph = buildCombinedGraph()
        
        // Find all paths from source to target
        let allPaths = findAllPaths(from: source, to: target, in: combinedGraph.adjacencyGraph)
        
        if !allPaths.isEmpty {
            print("Found \(allPaths.count) path(s) from \(source) to \(target)")
            for (index, path) in allPaths.enumerated() {
                print("Path \(index + 1): \(path.joined(separator: " → "))")
            }
            
            // Store all paths for edge building
            self.currentPaths = allPaths
            
            // Generate individual PathGraphs
            self.pathGraphs = generatePathGraphs(from: allPaths, combinedGraph: combinedGraph)
            
            // Return all unique tables from all paths
            let uniqueTables = Array(Set(allPaths.flatMap { $0 }))
            return uniqueTables
        }
        
        // Fallback: return direct connection if both tables exist
        return [source, target]
    }
    
    private func buildCombinedGraph() -> (adjacencyGraph: [String: Set<String>], edgeLabels: [String: [String: String]]) {
        var graph: [String: Set<String>] = [:]
        var edgeLabels: [String: [String: String]] = [:]
        
        // Graph 1: Table inheritance hierarchy from sys_db_object
        for table in tables {
            if let superClass = table.superClassOptional {
                if let superTable = tablesByName.values.first(where: { $0.sysId == superClass }) {
                    // Add unidirectional edge for inheritance (parent -> child only)
                    graph[superTable.name, default: Set()].insert(table.name)
                    
                    // Store edge labels
                    edgeLabels[superTable.name, default: [:]][table.name] = "parent of"
                }
            }
        }
        
        // Graph 2: CMDB relationship graph from cmdb_rel_type_suggest joined with cmdb_rel_type
        for suggestion in suggestedRelationships {
            // Only add if both tables exist in our table set
            if tablesByName[suggestion.baseClass] != nil && tablesByName[suggestion.dependentClass] != nil {
                // Add unidirectional edge for CMDB relationships (base_class -> dependent_class only)
                graph[suggestion.baseClass, default: Set()].insert(suggestion.dependentClass)
                
                // Get the relationship type label from cmdb_rel_type
                let relationshipLabel = relationshipTypesById[suggestion.cmdbRelType]?.parentDescriptor ?? "Related"
                
                // Store edge labels with parent descriptor only
                edgeLabels[suggestion.baseClass, default: [:]][suggestion.dependentClass] = relationshipLabel
            }
        }
        
        // Add extended suggested relationships if available
        for suggestion in extendedSuggestedRelationships {
            // Only add if both tables exist in our table set
            if tablesByName[suggestion.baseClass] != nil && tablesByName[suggestion.dependentClass] != nil {
                // Add unidirectional edge for extended CMDB relationships (base_class -> dependent_class only)
                graph[suggestion.baseClass, default: Set()].insert(suggestion.dependentClass)
                
                // Get the relationship type label from cmdb_rel_type
                let relationshipLabel = relationshipTypesById[suggestion.cmdbRelType]?.parentDescriptor ?? "Related"
                
                // Store edge labels with parent descriptor only
                edgeLabels[suggestion.baseClass, default: [:]][suggestion.dependentClass] = relationshipLabel
            }
        }
        
        print("Built combined graph with \(graph.keys.count) nodes and \(graph.values.flatMap { $0 }.count) edges")
        
        return (graph, edgeLabels)
    }
    
    private func findAllPaths(from source: String, to target: String, in graph: [String: Set<String>], maxDepth: Int = 8) -> [[String]] {
        var allPaths: [[String]] = []
        var queue: [(String, [String])] = [(source, [source])]
        var iterationCount = 0
        let maxIterations = 50000 // Prevent infinite loops
        let maxPathsToFind = 10 // Limit number of paths for performance
        
        while !queue.isEmpty && iterationCount < maxIterations && allPaths.count < maxPathsToFind {
            iterationCount += 1
            let (current, path) = queue.removeFirst()
            
            // Prevent infinite loops with depth limit
            if path.count > maxDepth {
                continue
            }
            
            if current == target {
                allPaths.append(path)
                continue // Don't return immediately, keep looking for more paths
            }
            
            for neighbor in graph[current, default: Set()] {
                // Avoid cycles in the current path (but allow visiting nodes in different paths)
                if !path.contains(neighbor) {
                    queue.append((neighbor, path + [neighbor]))
                }
            }
        }
        
        if iterationCount >= maxIterations {
            print("Warning: Path finding hit iteration limit (\(maxIterations)), found \(allPaths.count) paths")
        }
        
        // Sort paths by length (shortest first)
        return allPaths.sorted { $0.count < $1.count }
    }
    
    private func generatePathGraphs(from paths: [[String]], combinedGraph: (adjacencyGraph: [String: Set<String>], edgeLabels: [String: [String: String]])) -> [PathGraph] {
        return paths.enumerated().compactMap { (index, path) in
            // Create nodes for this path
            let pathNodes = path.compactMap { tableName -> GraphNode? in
                guard let table = tablesByName[tableName] else { return nil }
                let isSelected = tableName == selectedSourceTable || tableName == selectedTargetTable
                return GraphNode(from: table, isSelected: isSelected)
            }
            
            // Create edges for this path
            let pathEdges = buildEdgesForSinglePath(path, using: combinedGraph.edgeLabels)
            
            // Only create PathGraph if we have valid nodes and edges
            guard !pathNodes.isEmpty && !pathEdges.isEmpty else { return nil }
            
            return PathGraph(pathIndex: index, nodes: pathNodes, edges: pathEdges)
        }
    }
    
    private func buildEdgesForSinglePath(_ path: [String], using edgeLabels: [String: [String: String]]) -> [GraphEdge] {
        var edges: [GraphEdge] = []
        
        for i in 0..<(path.count - 1) {
            let from = path[i]
            let to = path[i + 1]
            
            // Get the relationship label from the combined graph
            let relationshipLabel = edgeLabels[from]?[to] ?? "Related"
            let isInheritance = relationshipLabel.contains("parent of")
            
            edges.append(GraphEdge(from: from, to: to, relationshipType: relationshipLabel, isInheritance: isInheritance))
        }
        
        return edges
    }
    
    private func buildEdgesFromPaths(using edgeLabels: [String: [String: String]]) -> [GraphEdge] {
        var edges: [GraphEdge] = []
        var edgeSet: Set<String> = [] // Track unique edges to avoid duplicates
        
        // Build edges from all paths
        for path in currentPaths {
            for i in 0..<(path.count - 1) {
                let from = path[i]
                let to = path[i + 1]
                let edgeKey = "\(from)->\(to)"
                
                // Only add unique edges
                if !edgeSet.contains(edgeKey) {
                    edgeSet.insert(edgeKey)
                    
                    // Get the relationship label from the combined graph
                    let relationshipLabel = edgeLabels[from]?[to] ?? "Related"
                    let isInheritance = relationshipLabel.contains("parent of")
                    
                    edges.append(GraphEdge(from: from, to: to, relationshipType: relationshipLabel, isInheritance: isInheritance))
                }
            }
        }
        
        return edges
    }
    
    // Keep the old function for backward compatibility
    private func buildEdges(for tables: [String], using edgeLabels: [String: [String: String]]) -> [GraphEdge] {
        var edges: [GraphEdge] = []
        
        for i in 0..<(tables.count - 1) {
            let from = tables[i]
            let to = tables[i + 1]
            
            // Get the relationship label from the combined graph
            let relationshipLabel = edgeLabels[from]?[to] ?? "Related"
            let isInheritance = relationshipLabel.contains("parent of")
            
            edges.append(GraphEdge(from: from, to: to, relationshipType: relationshipLabel, isInheritance: isInheritance))
        }
        
        return edges
    }
    
    // MARK: - Command Line Support
    
    func resetGenerationState() {
        hasAttemptedGeneration = false
        pathGraphs = []
        graphNodes = []
        graphEdges = []
        currentPaths = []
    }
    
    func setInitialSourceTable(_ tableName: String) {
        initialSourceTable = tableName
        print("Set initial source table: \(tableName)")
    }
    
    func setInitialTargetTable(_ tableName: String) {
        initialTargetTable = tableName
        print("Set initial target table: \(tableName)")
    }
    
    private func applyInitialTableSelections() {
        if let sourceTable = initialSourceTable {
            if tablesByName[sourceTable] != nil {
                selectedSourceTable = sourceTable
                print("Applied command line source table: \(sourceTable)")
            } else {
                print("Warning: Command line source table '\(sourceTable)' not found in loaded data")
            }
        }
        
        if let targetTable = initialTargetTable {
            if tablesByName[targetTable] != nil {
                selectedTargetTable = targetTable
                print("Applied command line target table: \(targetTable)")
            } else {
                print("Warning: Command line target table '\(targetTable)' not found in loaded data")
            }
        }
        
        // If both tables are set, automatically generate the graph
        if selectedSourceTable != nil && selectedTargetTable != nil {
            print("Both tables selected from command line, generating graph automatically")
            generateGraph()
        }
    }
}