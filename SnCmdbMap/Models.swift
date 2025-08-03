import Foundation

// MARK: - Error Types

enum DataError: Error, LocalizedError {
    case fileNotFound(String)
    case invalidFormat(String)
    
    var errorDescription: String? {
        switch self {
        case .fileNotFound(let message):
            return message
        case .invalidFormat(let message):
            return message
        }
    }
}

// MARK: - ServiceNow Table Models

struct ServiceNowTable: Codable, Identifiable, Hashable {
    let id = UUID()
    let name: String
    let label: String
    let sysName: String
    let superClass: String  // Can be empty string, but always present
    let sysId: String
    let sysPackage: String
    let sysScope: String
    let isExtendable: String  // JSON contains "true"/"false" as strings, not booleans
    
    enum CodingKeys: String, CodingKey {
        case name, label
        case sysName = "sys_name"
        case superClass = "super_class"
        case sysId = "sys_id"
        case sysPackage = "sys_package"
        case sysScope = "sys_scope"
        case isExtendable = "is_extendable"
    }
    
    // Computed property to get boolean value
    var isExtendableBool: Bool {
        return isExtendable.lowercased() == "true"
    }
    
    // Computed property for optional super class (empty string treated as nil)
    var superClassOptional: String? {
        return superClass.isEmpty ? nil : superClass
    }
}

struct ServiceNowTableResponse: Codable {
    let records: [ServiceNowTable]
}

// MARK: - Relationship Type Models

struct RelationshipType: Codable, Identifiable, Hashable {
    let id = UUID()
    let sysId: String
    let name: String
    let parentDescriptor: String  // Always present in JSON
    let childDescriptor: String   // Always present in JSON
    let sysName: String          // Always present in JSON
    let sysScope: String         // Always present in JSON
    
    enum CodingKeys: String, CodingKey {
        case sysId = "sys_id"
        case name
        case parentDescriptor = "parent_descriptor"
        case childDescriptor = "child_descriptor"
        case sysName = "sys_name"
        case sysScope = "sys_scope"
    }
}

struct RelationshipTypeResponse: Codable {
    let records: [RelationshipType]
}

// MARK: - Suggested Relationship Models

struct SuggestedRelationship: Codable, Identifiable, Hashable {
    let id = UUID()
    let baseClass: String
    let dependentClass: String
    let cmdbRelType: String
    let parent: String  // Always present in JSON as "true"/"false" string
    
    enum CodingKeys: String, CodingKey {
        case baseClass = "base_class"
        case dependentClass = "dependent_class"
        case cmdbRelType = "cmdb_rel_type"
        case parent
    }
    
    // Computed property to get boolean value
    var isParent: Bool {
        return parent.lowercased() == "true"
    }
}

struct SuggestedRelationshipResponse: Codable {
    let records: [SuggestedRelationship]
}

// MARK: - Extended Suggested Relationship Models

struct ExtendedSuggestedRelationship: Codable, Identifiable, Hashable {
    let id = UUID()
    let baseClass: String
    let dependentClass: String
    let cmdbRelType: String
    let parent: String
    let child: String
    
    enum CodingKeys: String, CodingKey {
        case baseClass = "base_class"
        case dependentClass = "dependent_class"
        case cmdbRelType = "cmdb_rel_type"
        case parent
        case child
    }
    
    var isParent: Bool {
        return parent.lowercased() == "true"
    }
    
    var isChild: Bool {
        return child.lowercased() == "true"
    }
}

struct ExtendedSuggestedRelationshipResponse: Codable {
    let records: [ExtendedSuggestedRelationship]
}

// MARK: - Package Models

struct ServiceNowPackage: Codable, Identifiable, Hashable {
    let id = UUID()
    let source: String        // Always present in JSON
    let name: String
    let version: String       // Always present in JSON
    let sysId: String
    let licenseCategory: String  // Always present in JSON
    let sysClassName: String     // Always present in JSON
    let active: String           // Always present in JSON as "true"/"false" string
    
    enum CodingKeys: String, CodingKey {
        case source, name, version
        case sysId = "sys_id"
        case licenseCategory = "license_category"
        case sysClassName = "sys_class_name"
        case active
    }
    
    // Computed property to get boolean value
    var isActive: Bool {
        return active.lowercased() == "true"
    }
}

struct ServiceNowPackageResponse: Codable {
    let records: [ServiceNowPackage]
}

// MARK: - Graph Models

struct GraphNode: Identifiable, Hashable {
    let id = UUID()
    let tableName: String
    let label: String
    let package: String?
    let scope: String?
    let isSelected: Bool
    
    init(from table: ServiceNowTable, isSelected: Bool = false) {
        self.tableName = table.name
        self.label = table.label
        self.package = table.sysPackage.isEmpty ? nil : table.sysPackage
        self.scope = table.sysScope.isEmpty ? nil : table.sysScope
        self.isSelected = isSelected
    }
}

struct GraphEdge: Identifiable, Hashable {
    let id = UUID()
    let from: String
    let to: String
    let relationshipType: String
    let isInheritance: Bool
    
    init(from: String, to: String, relationshipType: String, isInheritance: Bool = false) {
        self.from = from
        self.to = to
        self.relationshipType = relationshipType
        self.isInheritance = isInheritance
    }
}

struct PathGraph: Identifiable, Hashable {
    let id = UUID()
    let pathIndex: Int
    let nodes: [GraphNode]
    let edges: [GraphEdge]
    let pathDescription: String
    
    init(pathIndex: Int, nodes: [GraphNode], edges: [GraphEdge]) {
        self.pathIndex = pathIndex
        self.nodes = nodes
        self.edges = edges
        self.pathDescription = "Path \(pathIndex + 1): \(nodes.map(\.tableName).joined(separator: " → "))"
    }
}

// MARK: - Tree View Models

struct TableTreeNode: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let label: String
    let children: [TableTreeNode]
    let isLeaf: Bool
    
    init(name: String, label: String, children: [TableTreeNode] = []) {
        self.name = name
        self.label = label
        self.children = children
        self.isLeaf = children.isEmpty
    }
}