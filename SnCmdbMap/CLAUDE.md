# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ServiceNow CMDB Relationship Mapper is a macOS SwiftUI application that analyzes and visualizes ServiceNow Configuration Management Database (CMDB) table relationships. The application helps users understand the complex inheritance and relationship structures between ServiceNow tables by providing an interactive tree view and graph visualization.

## Build and Development Commands

### Build
```bash
swift build
```

### Run Application
```bash
swift run SnCmdbMap [source_table] [target_table]
```

### Run with Environment Variable
```bash
export CMDB_DATA_DIR="/path/to/cmdb/data"
swift run SnCmdbMap cmdb_ci_datacenter cmdb_ci_server
```

### Build for Release
```bash
swift build -c release
```

## Architecture Overview

### Core Components

**DataManager** (`DataManager.swift`): 
- Central state management using `@MainActor` and `ObservableObject`
- Loads and processes ServiceNow JSON data files
- Implements pathfinding algorithms to discover relationships between tables
- Manages inheritance hierarchy building from `sys_db_object.json`
- Generates multiple `PathGraph` objects for each discovered path between source/target tables

**GraphView** (`GraphView.swift`):
- Unified graph visualization using single-view architecture
- Always displays one graph at a time with navigation controls for multiple paths
- Supports 6 layout algorithms (grid, horizontal, vertical, circular, force-directed, hierarchical)
- Features scrollable graph area with automatic content sizing
- Includes state management for "no paths found" vs "tables not selected"

**GraphLayout** (`GraphLayout.swift`):
- Comprehensive graph layout engine with 6 different algorithms
- Physics-based force-directed layout with 50-iteration simulation
- Hierarchical layout using level-order traversal
- Dynamic content sizing based on node positions and bounds

**TableTreeView** (`TableTreeView.swift`):
- Hierarchical tree navigation of CMDB tables with inheritance-based structure
- Dedicated search fields for source and target table selection
- Automatic focus management and search cancellation with value restoration
- Click-to-search functionality with expanded clickable areas
- Real-time tree filtering with smart expansion for exact matches

**Models** (`Models.swift`):
- `ServiceNowTable`: Core table definition with inheritance relationships
- `GraphNode`/`GraphEdge`: Graph visualization primitives with positioning data
- `PathGraph`: Container for individual path visualization (nodes + edges + metadata)
- `RelationshipType`: CMDB relationship type definitions
- `SuggestedRelationship`: ServiceNow relationship suggestions

### Data Flow Architecture

1. **Data Loading**: JSON files (`sys_db_object.json`, `cmdb_rel_type.json`, etc.) → `DataManager.loadData()`
2. **Graph Building**: Raw data → Combined inheritance + relationship graph → `buildCombinedGraph()`
3. **Path Finding**: BFS pathfinding with cycle detection → Multiple paths between source/target
4. **Path Graph Generation**: Each path → Individual `PathGraph` with isolated nodes/edges
5. **Visualization**: Single graph view with navigation controls → Layout engine positioning → Scrollable display

### Key Architectural Patterns

**Graph Data Structure**: Combines two graph types into unified adjacency list:
- Inheritance graph: Parent-child relationships from `super_class` field
- CMDB relationship graph: Joined data from `cmdb_rel_type_suggest` + `cmdb_rel_type`

**Single-View Graph Architecture**: Unified interface for all path visualizations:
- One graph displayed at a time with Previous/Next navigation controls
- Top control bar: Navigation buttons, path indicators (X of Y), length, layout selector
- Scrollable graph area with dynamic content sizing based on layout algorithm
- Bottom description showing the actual table path sequence
- State management distinguishing between "no tables selected" and "no paths found"

**Command Line Integration**: Supports both interactive and automated usage:
- Environment variable `CMDB_DATA_DIR` for automatic data loading
- Command line arguments for source/target table pre-selection
- Help system with usage examples

## Data Requirements

The application requires ServiceNow JSON export files:
- `sys_db_object.json` (required): Table definitions with inheritance hierarchy
- `cmdb_rel_type.json` (required): CMDB relationship type definitions  
- `cmdb_rel_type_suggest.json` (required): Suggested relationships between tables
- `em_suggested_relation_type.json` (optional): Extended relationship suggestions
- `sys_package.json` (required): Package information for table organization

## Development Notes

### Platform Requirements
- macOS 14.0+ (specified in Package.swift)
- Swift 6.2+ toolchain
- SwiftUI framework

### Performance Considerations
- Pathfinding limited to 10 paths maximum and 8 depth levels to prevent infinite loops
- Large JSON files (>7MB) loaded asynchronously with progress indicators
- Lazy loading used in tree view for better memory efficiency
- Graph layout calculations cached per geometry change

### State Management
- All UI state managed through `@Published` properties in `DataManager`
- `hasAttemptedGeneration` flag distinguishes between different empty states
- Graph navigation state (`currentGraphIndex`) separate from data state for performance
- Search field focus management with `@FocusState` for improved UX
- Automatic state reset when table selections change

### Graph Layout Algorithms
- **Grid Layout** (default): Organized rectangular arrangement for clear visualization
- **Horizontal/Vertical**: Linear arrangements for simple path sequences
- **Circular**: Nodes arranged in circle for relationship overview
- **Force-Directed**: Physics simulation with repulsion/attraction forces for organic layouts
- **Hierarchical**: Level-based arrangement following inheritance and relationship hierarchy
- Dynamic content sizing ensures all layouts work with scrollable interface

### User Interface Patterns
- **Dedicated Search Fields**: Separate source/target search with "Label (name)" format display
- **Click-to-Search**: Large clickable areas for better accessibility
- **Search Auto-Expansion**: Tree automatically expands to show exact matches
- **State-Aware Empty Views**: Different messages for "select tables" vs "no paths found"
- **Scrollable Graph Canvas**: No content clipping, full exploration of large layouts