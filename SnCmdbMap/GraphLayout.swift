import Foundation
import SwiftUI

// MARK: - Graph Layout Types

enum GraphLayout: CaseIterable {
    case horizontal
    case vertical
    case circular
    case forceDirected
    case hierarchical
    case grid
    
    var displayName: String {
        switch self {
        case .horizontal: return "Horizontal Line"
        case .vertical: return "Vertical Line"
        case .circular: return "Circular"
        case .forceDirected: return "Force Directed"
        case .hierarchical: return "Hierarchical"
        case .grid: return "Grid"
        }
    }
    
    var shortName: String {
        switch self {
        case .horizontal: return "Linear"
        case .vertical: return "Vertical"
        case .circular: return "Circle"
        case .forceDirected: return "Force"
        case .hierarchical: return "Tree"
        case .grid: return "Grid"
        }
    }
    
    var iconName: String {
        switch self {
        case .horizontal: return "rectangle.grid.1x2"
        case .vertical: return "rectangle.grid.2x1"
        case .circular: return "circle"
        case .forceDirected: return "atom"
        case .hierarchical: return "tree"
        case .grid: return "grid"
        }
    }
}

// MARK: - Graph Layout Engine

class GraphLayoutEngine {
    private let nodes: [GraphNode]
    private let edges: [GraphEdge]
    private let nodeRadius: CGFloat
    private let spacing: CGFloat
    
    init(nodes: [GraphNode], edges: [GraphEdge], nodeRadius: CGFloat) {
        self.nodes = nodes
        self.edges = edges
        self.nodeRadius = nodeRadius
        self.spacing = nodeRadius * 5.0 // Dynamic spacing based on node size
    }
    
    func calculateLayout(_ layout: GraphLayout) -> [String: CGPoint] {
        switch layout {
        case .horizontal:
            return calculateHorizontalLayout()
        case .vertical:
            return calculateVerticalLayout()
        case .circular:
            return calculateCircularLayout()
        case .forceDirected:
            return calculateForceDirectedLayout()
        case .hierarchical:
            return calculateHierarchicalLayout()
        case .grid:
            return calculateGridLayout()
        }
    }
    
    // MARK: - Layout Implementations
    
    private func calculateHorizontalLayout() -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        
        guard !nodes.isEmpty else { return positions }
        
        if nodes.count == 1 {
            positions[nodes[0].tableName] = CGPoint.zero
        } else {
            let totalWidth = CGFloat(nodes.count - 1) * spacing
            let startX = -totalWidth / 2
            
            for (index, node) in nodes.enumerated() {
                let x = startX + CGFloat(index) * spacing
                positions[node.tableName] = CGPoint(x: x, y: 0)
            }
        }
        
        return positions
    }
    
    private func calculateVerticalLayout() -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        
        guard !nodes.isEmpty else { return positions }
        
        if nodes.count == 1 {
            positions[nodes[0].tableName] = CGPoint.zero
        } else {
            let totalHeight = CGFloat(nodes.count - 1) * spacing
            let startY = -totalHeight / 2
            
            for (index, node) in nodes.enumerated() {
                let y = startY + CGFloat(index) * spacing
                positions[node.tableName] = CGPoint(x: 0, y: y)
            }
        }
        
        return positions
    }
    
    private func calculateCircularLayout() -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        
        guard !nodes.isEmpty else { return positions }
        
        if nodes.count == 1 {
            positions[nodes[0].tableName] = CGPoint.zero
            return positions
        }
        
        let radius = max(spacing * 1.5, CGFloat(nodes.count) * nodeRadius * 0.8)
        let angleStep = 2 * CGFloat.pi / CGFloat(nodes.count)
        
        for (index, node) in nodes.enumerated() {
            let angle = CGFloat(index) * angleStep - CGFloat.pi / 2 // Start from top
            let x = radius * cos(angle)
            let y = radius * sin(angle)
            positions[node.tableName] = CGPoint(x: x, y: y)
        }
        
        return positions
    }
    
    private func calculateForceDirectedLayout() -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        
        guard !nodes.isEmpty else { return positions }
        
        // Initialize positions randomly in a small area
        let initialRadius: CGFloat = 50
        for (index, node) in nodes.enumerated() {
            let angle = CGFloat(index) * 2 * CGFloat.pi / CGFloat(nodes.count)
            let x = initialRadius * cos(angle)
            let y = initialRadius * sin(angle)
            positions[node.tableName] = CGPoint(x: x, y: y)
        }
        
        // Create adjacency map for connected nodes
        var adjacency: [String: Set<String>] = [:]
        for edge in edges {
            adjacency[edge.from, default: Set()].insert(edge.to)
            adjacency[edge.to, default: Set()].insert(edge.from)
        }
        
        // Force-directed algorithm parameters
        let iterations = 50
        let k = spacing // Ideal spring length
        let area = 400.0 * 400.0 // Virtual area
        let c = 0.8 // Cooling factor
        
        for iteration in 0..<iterations {
            var forces: [String: CGPoint] = [:]
            
            // Initialize forces
            for node in nodes {
                forces[node.tableName] = CGPoint.zero
            }
            
            // Calculate repulsive forces between all nodes
            for i in 0..<nodes.count {
                for j in (i+1)..<nodes.count {
                    let node1 = nodes[i]
                    let node2 = nodes[j]
                    
                    guard let pos1 = positions[node1.tableName],
                          let pos2 = positions[node2.tableName] else { continue }
                    
                    let dx = pos1.x - pos2.x
                    let dy = pos1.y - pos2.y
                    let distance = max(sqrt(dx*dx + dy*dy), 1.0) // Avoid division by zero
                    
                    let repulsiveForce = k * k / distance
                    let fx = (dx / distance) * repulsiveForce
                    let fy = (dy / distance) * repulsiveForce
                    
                    forces[node1.tableName]!.x += fx
                    forces[node1.tableName]!.y += fy
                    forces[node2.tableName]!.x -= fx
                    forces[node2.tableName]!.y -= fy
                }
            }
            
            // Calculate attractive forces for connected nodes
            for edge in edges {
                guard let pos1 = positions[edge.from],
                      let pos2 = positions[edge.to] else { continue }
                
                let dx = pos2.x - pos1.x
                let dy = pos2.y - pos1.y
                let distance = max(sqrt(dx*dx + dy*dy), 1.0)
                
                let attractiveForce = distance * distance / k
                let fx = (dx / distance) * attractiveForce
                let fy = (dy / distance) * attractiveForce
                
                forces[edge.from]!.x += fx
                forces[edge.from]!.y += fy
                forces[edge.to]!.x -= fx
                forces[edge.to]!.y -= fy
            }
            
            // Apply forces with cooling
            let temp = c * sqrt(area) * (1.0 - Double(iteration) / Double(iterations))
            
            for node in nodes {
                guard var force = forces[node.tableName],
                      let currentPos = positions[node.tableName] else { continue }
                
                let forceLength = sqrt(force.x*force.x + force.y*force.y)
                if forceLength > 0 {
                    let displacement = min(forceLength, temp)
                    force.x = (force.x / forceLength) * displacement
                    force.y = (force.y / forceLength) * displacement
                    
                    positions[node.tableName] = CGPoint(
                        x: currentPos.x + force.x,
                        y: currentPos.y + force.y
                    )
                }
            }
        }
        
        return positions
    }
    
    private func calculateHierarchicalLayout() -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        
        guard !nodes.isEmpty else { return positions }
        
        // Build adjacency list to determine hierarchy
        var outgoing: [String: Set<String>] = [:]
        var incoming: [String: Set<String>] = [:]
        
        for edge in edges {
            outgoing[edge.from, default: Set()].insert(edge.to)
            incoming[edge.to, default: Set()].insert(edge.from)
        }
        
        // Find root nodes (nodes with no incoming edges)
        var rootNodes: [GraphNode] = []
        for node in nodes {
            if incoming[node.tableName]?.isEmpty ?? true {
                rootNodes.append(node)
            }
        }
        
        // If no clear hierarchy, fall back to horizontal layout
        if rootNodes.isEmpty {
            rootNodes = Array(nodes.prefix(1)) // Use first node as root
        }
        
        // Perform level-order traversal to assign levels
        var levels: [[String]] = []
        var visited: Set<String> = []
        var queue: [(String, Int)] = []
        
        // Start with root nodes at level 0
        for root in rootNodes {
            queue.append((root.tableName, 0))
        }
        
        while !queue.isEmpty {
            let (nodeName, level) = queue.removeFirst()
            
            if visited.contains(nodeName) { continue }
            visited.insert(nodeName)
            
            // Ensure we have enough levels
            while levels.count <= level {
                levels.append([])
            }
            
            levels[level].append(nodeName)
            
            // Add children to next level
            for child in outgoing[nodeName] ?? [] {
                if !visited.contains(child) {
                    queue.append((child, level + 1))
                }
            }
        }
        
        // Add any remaining unvisited nodes to the last level
        let unvisited = Set(nodes.map { $0.tableName }).subtracting(visited)
        if !unvisited.isEmpty {
            if levels.isEmpty {
                levels.append([])
            }
            levels.append(Array(unvisited))
        }
        
        // Calculate positions based on levels
        let levelHeight = spacing * 1.5
        let totalHeight = CGFloat(levels.count - 1) * levelHeight
        let startY = -totalHeight / 2
        
        for (levelIndex, level) in levels.enumerated() {
            let y = startY + CGFloat(levelIndex) * levelHeight
            let levelWidth = CGFloat(level.count - 1) * spacing
            let startX = -levelWidth / 2
            
            for (nodeIndex, nodeName) in level.enumerated() {
                let x = level.count == 1 ? 0 : startX + CGFloat(nodeIndex) * spacing
                positions[nodeName] = CGPoint(x: x, y: y)
            }
        }
        
        return positions
    }
    
    private func calculateGridLayout() -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        
        guard !nodes.isEmpty else { return positions }
        
        // Calculate grid dimensions
        let nodeCount = nodes.count
        let columns = max(1, Int(ceil(sqrt(Double(nodeCount)))))
        let rows = max(1, Int(ceil(Double(nodeCount) / Double(columns))))
        
        let gridWidth = CGFloat(columns - 1) * spacing
        let gridHeight = CGFloat(rows - 1) * spacing
        let startX = -gridWidth / 2
        let startY = -gridHeight / 2
        
        for (index, node) in nodes.enumerated() {
            let row = index / columns
            let col = index % columns
            
            let x = startX + CGFloat(col) * spacing
            let y = startY + CGFloat(row) * spacing
            
            positions[node.tableName] = CGPoint(x: x, y: y)
        }
        
        return positions
    }
}