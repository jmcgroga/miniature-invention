import SwiftUI
import Foundation

struct GraphView: View {
    @ObservedObject var dataManager: DataManager
    @State private var nodePositions: [String: CGPoint] = [:]
    
    private let nodeRadius: CGFloat = 40
    private let nodeSpacing: CGFloat = 200
    
    @State private var selectedLayout: GraphLayout = .grid
    @State private var isAnimatingLayout = false
    @State private var currentGraphIndex: Int = 0
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                Color(NSColor.controlBackgroundColor)
                    .ignoresSafeArea()
                
                if dataManager.isGeneratingGraph {
                    workingAnimationView
                } else if dataManager.pathGraphs.isEmpty {
                    // Check if tables are selected and generation was attempted but no paths found
                    if dataManager.selectedSourceTable != nil && 
                       dataManager.selectedTargetTable != nil && 
                       dataManager.hasAttemptedGeneration {
                        noPathsFoundView
                    } else {
                        emptyStateView
                    }
                } else {
                    // Always use multi-graph layout
                    multiGraphContentView(in: geometry)
                }
            }
        }
        .onAppear {
            layoutNodes()
        }
        .onChange(of: dataManager.graphNodes) { _, _ in
            layoutNodes()
        }
        .onChange(of: dataManager.pathGraphs) { _, _ in
            currentGraphIndex = 0 // Reset to first graph when data changes
            layoutNodes()
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "network")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            Text("Select Source and Target Tables")
                .font(.title2)
                .fontWeight(.medium)
            
            Text("Choose a source and target table from the tree view to visualize their relationship path.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Text("💡 Use trackpad pinch gestures or zoom buttons to zoom in/out")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var noPathsFoundView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundColor(.orange)
            
            Text("No Relationship Path Found")
                .font(.title2)
                .fontWeight(.medium)
            
            VStack(spacing: 8) {
                if let sourceTable = dataManager.selectedSourceTable,
                   let targetTable = dataManager.selectedTargetTable {
                    Text("No relationship path exists between:")
                        .font(.body)
                        .foregroundColor(.secondary)
                    
                    VStack(spacing: 4) {
                        Text("Source: \(sourceTable)")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.blue)
                        
                        Text("Target: \(targetTable)")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.green)
                    }
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal)
            
            Text("💡 Try selecting different tables or check if the tables are related through CMDB inheritance or relationships.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var workingAnimationView: some View {
        VStack(spacing: 24) {
            // Animated network icon
            ZStack {
                // Outer rotating ring
                Circle()
                    .stroke(Color.blue.opacity(0.3), lineWidth: 3)
                    .frame(width: 80, height: 80)
                
                // Inner pulsing circle
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 60, height: 60)
                    .scaleEffect(isAnimatingLayout ? 1.2 : 0.8)
                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isAnimatingLayout)
                
                Image(systemName: "network")
                    .font(.system(size: 28))
                    .foregroundColor(.blue)
                    .rotationEffect(.degrees(isAnimatingLayout ? 360 : 0))
                    .animation(.linear(duration: 2.0).repeatForever(autoreverses: false), value: isAnimatingLayout)
            }
            
            VStack(spacing: 12) {
                Text("Generating Relationship Graph")
                    .font(.title2)
                    .fontWeight(.medium)
                
                if let sourceTable = dataManager.selectedSourceTable,
                   let targetTable = dataManager.selectedTargetTable {
                    VStack(spacing: 6) {
                        Text("Finding paths between:")
                            .font(.body)
                            .foregroundColor(.secondary)
                        
                        HStack(spacing: 8) {
                            Text(sourceTable)
                                .font(.body)
                                .fontWeight(.medium)
                                .foregroundColor(.blue)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(6)
                            
                            Image(systemName: "arrow.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(targetTable)
                                .font(.body)
                                .fontWeight(.medium)
                                .foregroundColor(.green)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.1))
                                .cornerRadius(6)
                        }
                    }
                }
                
                // Animated progress dots
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                            .opacity(isAnimatingLayout ? 1.0 : 0.3)
                            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true).delay(Double(index) * 0.2), value: isAnimatingLayout)
                    }
                }
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            isAnimatingLayout = true
        }
        .onDisappear {
            isAnimatingLayout = false
        }
    }
    
    
    private func multiGraphContentView(in geometry: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            // Controls section - fixed height
            if currentGraphIndex < dataManager.pathGraphs.count {
                let currentPathGraph = dataManager.pathGraphs[currentGraphIndex]
                
                navigationControlsView(for: currentPathGraph)
                
                // Graph section - takes remaining space
                graphDisplayView(for: currentPathGraph)
                
                // Path description section - fixed height at bottom
                pathDescriptionView(for: currentPathGraph)
            }
        }
    }
    
    private func navigationControlsView(for pathGraph: PathGraph) -> some View {
        HStack {
            // Navigation buttons grouped together
            HStack(spacing: 8) {
                // Previous button
                Button(action: previousGraph) {
                    Image(systemName: "chevron.left")
                        .font(.title2)
                }
                .buttonStyle(.bordered)
                .disabled(currentGraphIndex <= 0 || dataManager.pathGraphs.count <= 1)
                
                // Next button
                Button(action: nextGraph) {
                    Image(systemName: "chevron.right")
                        .font(.title2)
                }
                .buttonStyle(.bordered)
                .disabled(currentGraphIndex >= dataManager.pathGraphs.count - 1 || dataManager.pathGraphs.count <= 1)
            }
            
            Spacer()
            
            // Path indicators
            HStack(spacing: 16) {
                Text("Path \(currentGraphIndex + 1) of \(dataManager.pathGraphs.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("Length: \(pathGraph.nodes.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(.ultraThinMaterial)
                    )
            }
            
            Spacer()
            
            // Layout selector
            layoutSelectorView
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
    
    private func pathDescriptionView(for pathGraph: PathGraph) -> some View {
        VStack(spacing: 8) {
            Text(pathGraph.pathDescription)
                .font(.headline)
                .fontWeight(.semibold)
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
    
    private func graphDisplayView(for pathGraph: PathGraph) -> some View {
        ScrollView([.horizontal, .vertical]) {
            SinglePathGraphView(
                pathGraph: pathGraph,
                nodeRadius: nodeRadius,
                selectedSourceTable: dataManager.selectedSourceTable,
                selectedTargetTable: dataManager.selectedTargetTable,
                layout: selectedLayout
            )
            .id("\(currentGraphIndex)-\(selectedLayout)")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    
    private var layoutSelectorView: some View {
        VStack(spacing: 4) {
            Text("Layout")
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            Menu {
                ForEach(GraphLayout.allCases, id: \.self) { layout in
                    Button(layout.displayName) {
                        withAnimation(.easeInOut(duration: 0.6)) {
                            selectedLayout = layout
                            layoutNodes()
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: selectedLayout.iconName)
                        .font(.caption2)
                    Text(selectedLayout.shortName)
                        .font(.caption2)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.bordered)
            .help("Change graph layout")
            .disabled(isAnimatingLayout)
        }
    }
    
    
    private func layoutNodes() {
        guard !dataManager.graphNodes.isEmpty else {
            nodePositions = [:]
            return
        }
        
        isAnimatingLayout = true
        
        let layoutEngine = GraphLayoutEngine(
            nodes: dataManager.graphNodes,
            edges: dataManager.graphEdges,
            nodeRadius: nodeRadius
        )
        
        let newPositions = layoutEngine.calculateLayout(selectedLayout)
        
        // Apply new positions
        nodePositions = newPositions
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            isAnimatingLayout = false
        }
    }
    
    
    // MARK: - Graph Navigation Functions
    
    private func previousGraph() {
        guard currentGraphIndex > 0 else { return }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            currentGraphIndex -= 1
        }
    }
    
    private func nextGraph() {
        guard currentGraphIndex < dataManager.pathGraphs.count - 1 else { return }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            currentGraphIndex += 1
        }
    }
}

struct NodeView: View {
    let node: GraphNode
    let radius: CGFloat
    let isSelected: Bool
    let selectedSourceTable: String?
    let selectedTargetTable: String?
    
    var body: some View {
        // Node label as rectangle only
        VStack(spacing: 2) {
            Text(node.label)
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            
            Text(node.tableName)
                .font(.caption2)
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .frame(width: radius * 2.8, height: radius * 1.4)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(nodeColor)
                .stroke(borderColor, lineWidth: isSelected ? 3 : 1)
        )
        .shadow(radius: isSelected ? 4 : 2)
        .scaleEffect(isSelected ? 1.1 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
    
    private var nodeColor: Color {
        if node.isSelected {
            return node.tableName == selectedSourceTable ? .blue.opacity(0.8) : .green.opacity(0.8)
        }
        return .gray.opacity(0.2)
    }
    
    private var borderColor: Color {
        if isSelected {
            return .orange
        }
        if node.isSelected {
            return node.tableName == selectedSourceTable ? .blue : .green
        }
        return .gray
    }
}

struct EdgeView: View {
    let edge: GraphEdge
    let from: CGPoint
    let to: CGPoint
    let nodeRadius: CGFloat = 40
    
    private var connectionPoints: (from: CGPoint, to: CGPoint) {
        let nodeWidth = nodeRadius * 2.8
        let nodeHeight = nodeRadius * 1.4
        
        // Calculate rectangle bounds for both nodes
        let fromRect = CGRect(
            x: from.x - nodeWidth / 2,
            y: from.y - nodeHeight / 2,
            width: nodeWidth,
            height: nodeHeight
        )
        
        let toRect = CGRect(
            x: to.x - nodeWidth / 2,
            y: to.y - nodeHeight / 2,
            width: nodeWidth,
            height: nodeHeight
        )
        
        // Calculate the direction vector
        let dx = to.x - from.x
        let dy = to.y - from.y
        let distance = sqrt(dx * dx + dy * dy)
        
        // Avoid division by zero
        guard distance > 0 else { return (from, to) }
        
        // Normalize direction vector
        let unitX = dx / distance
        let unitY = dy / distance
        
        // Calculate connection points on rectangle edges
        let fromConnection = calculateRectangleEdgePoint(
            center: from,
            rect: fromRect,
            direction: CGPoint(x: unitX, y: unitY)
        )
        
        let toConnection = calculateRectangleEdgePoint(
            center: to,
            rect: toRect,
            direction: CGPoint(x: -unitX, y: -unitY)
        )
        
        return (fromConnection, toConnection)
    }
    
    var body: some View {
        let points = connectionPoints
        
        Path { path in
            path.move(to: points.from)
            path.addLine(to: points.to)
        }
        .stroke(edgeColor, style: StrokeStyle(
            lineWidth: edge.isInheritance ? 3 : 2,
            dash: edge.isInheritance ? [5, 5] : []
        ))
        
        // Arrow head
        arrowHead(at: points.to, from: points.from)
        
        // Edge label
        edgeLabel(from: points.from, to: points.to)
    }
    
    private func calculateRectangleEdgePoint(center: CGPoint, rect: CGRect, direction: CGPoint) -> CGPoint {
        // Calculate intersection with rectangle edges
        let halfWidth = rect.width / 2
        let halfHeight = rect.height / 2
        
        // Calculate intersection with each edge and pick the closest one in the direction
        var intersections: [CGPoint] = []
        
        // Right edge (direction.x > 0)
        if direction.x > 0 {
            let t = halfWidth / direction.x
            let y = direction.y * t
            if abs(y) <= halfHeight {
                intersections.append(CGPoint(x: center.x + halfWidth, y: center.y + y))
            }
        }
        
        // Left edge (direction.x < 0)
        if direction.x < 0 {
            let t = -halfWidth / direction.x
            let y = direction.y * t
            if abs(y) <= halfHeight {
                intersections.append(CGPoint(x: center.x - halfWidth, y: center.y + y))
            }
        }
        
        // Bottom edge (direction.y > 0)
        if direction.y > 0 {
            let t = halfHeight / direction.y
            let x = direction.x * t
            if abs(x) <= halfWidth {
                intersections.append(CGPoint(x: center.x + x, y: center.y + halfHeight))
            }
        }
        
        // Top edge (direction.y < 0)
        if direction.y < 0 {
            let t = -halfHeight / direction.y
            let x = direction.x * t
            if abs(x) <= halfWidth {
                intersections.append(CGPoint(x: center.x + x, y: center.y - halfHeight))
            }
        }
        
        // Return the closest intersection point, or center if no intersection found
        return intersections.first ?? center
    }
    
    private var edgeColor: Color {
        edge.isInheritance ? .purple : .blue
    }
    
    private func arrowHead(at toPoint: CGPoint, from fromPoint: CGPoint) -> some View {
        let angle = atan2(toPoint.y - fromPoint.y, toPoint.x - fromPoint.x)
        let arrowLength: CGFloat = 12
        let arrowAngle: CGFloat = 0.5
        
        let arrowPoint1 = CGPoint(
            x: toPoint.x - arrowLength * cos(angle - arrowAngle),
            y: toPoint.y - arrowLength * sin(angle - arrowAngle)
        )
        let arrowPoint2 = CGPoint(
            x: toPoint.x - arrowLength * cos(angle + arrowAngle),
            y: toPoint.y - arrowLength * sin(angle + arrowAngle)
        )
        
        return Path { path in
            path.move(to: toPoint)
            path.addLine(to: arrowPoint1)
            path.move(to: toPoint)
            path.addLine(to: arrowPoint2)
        }
        .stroke(edgeColor, lineWidth: 2)
    }
    
    private func edgeLabel(from fromPoint: CGPoint, to toPoint: CGPoint) -> some View {
        let midPoint = CGPoint(
            x: (fromPoint.x + toPoint.x) / 2,
            y: (fromPoint.y + toPoint.y) / 2 - 15
        )
        
        return Text(edge.relationshipType)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(edgeColor)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(.white)
                    .stroke(edgeColor, lineWidth: 1)
            )
            .position(midPoint)
    }
}

struct SinglePathGraphView: View {
    let pathGraph: PathGraph
    let nodeRadius: CGFloat
    let selectedSourceTable: String?
    let selectedTargetTable: String?
    let layout: GraphLayout
    
    @State private var nodePositions: [String: CGPoint] = [:]
    @State private var contentSize: CGSize = CGSize(width: 800, height: 600)
    
    var body: some View {
        ZStack {
            // Edges
            ForEach(pathGraph.edges) { edge in
                EdgeView(
                    edge: edge,
                    from: nodePositions[edge.from] ?? .zero,
                    to: nodePositions[edge.to] ?? .zero
                )
            }
            
            // Nodes
            ForEach(pathGraph.nodes) { node in
                NodeView(
                    node: node,
                    radius: nodeRadius * 0.8, // Slightly smaller for multi-graph view
                    isSelected: false, // No selection in multi-graph view
                    selectedSourceTable: selectedSourceTable,
                    selectedTargetTable: selectedTargetTable
                )
                .position(nodePositions[node.tableName] ?? .zero)
            }
        }
        .frame(width: contentSize.width, height: contentSize.height)
        .onAppear {
            layoutNodesForPath()
        }
        .onChange(of: layout) { _, _ in
            layoutNodesForPath()
        }
    }
    
    private func layoutNodesForPath() {
        let nodes = pathGraph.nodes
        guard !nodes.isEmpty else { return }
        
        let layoutEngine = GraphLayoutEngine(
            nodes: nodes,
            edges: pathGraph.edges,
            nodeRadius: nodeRadius
        )
        
        let newPositions = layoutEngine.calculateLayout(layout)
        
        // Calculate the bounds of the graph content
        let positions = Array(newPositions.values)
        guard !positions.isEmpty else { return }
        
        let minX = positions.map(\.x).min() ?? 0
        let maxX = positions.map(\.x).max() ?? 0
        let minY = positions.map(\.y).min() ?? 0
        let maxY = positions.map(\.y).max() ?? 0
        
        // Calculate content size including node radius and padding for proper bounds
        let padding = nodeRadius * 2
        let contentWidth = maxX - minX + padding * 2
        let contentHeight = maxY - minY + padding * 2
        
        // Ensure minimum canvas size
        let canvasWidth = max(contentWidth, 800)
        let canvasHeight = max(contentHeight, 600)
        
        // Update content size for ScrollView
        contentSize = CGSize(width: canvasWidth, height: canvasHeight)
        
        // Center the graph content within the canvas
        let centerX = canvasWidth / 2
        let centerY = canvasHeight / 2
        
        // Offset to center the original layout
        let offsetX = centerX - (minX + maxX) / 2
        let offsetY = centerY - (minY + maxY) / 2
        
        nodePositions = newPositions.mapValues { position in
            CGPoint(x: position.x + offsetX, y: position.y + offsetY)
        }
    }
}

#Preview {
    GraphView(dataManager: DataManager())
        .frame(width: 600, height: 400)
}