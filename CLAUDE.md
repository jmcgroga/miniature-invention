# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ServiceNow CMDB Relationship Mapper is a macOS SwiftUI application that analyzes and visualizes ServiceNow Configuration Management Database (CMDB) table relationships. The application helps users understand the complex inheritance and relationship structures between ServiceNow tables by providing an interactive tree view and graph visualization.

## Project Structure

This is an **Xcode project** (.xcodeproj), not a Swift Package Manager project. The project includes:

- **Main App Target**: `SnCmdbMap` → Builds to "CMDB Map.app"
- **Test Targets**: `SnCmdbMapTests` (unit tests), `SnCmdbMapUITests` (UI tests)
- **Data Directory**: `CMDB JSON Files/` contains sample ServiceNow export files
- **Source Files**: Located in `SnCmdbMap/` directory

## Build and Development Commands

### Build (Xcode Command Line)
```bash
xcodebuild -project SnCmdbMap.xcodeproj -target SnCmdbMap -configuration Debug build
```

### Build for Release
```bash
xcodebuild -project SnCmdbMap.xcodeproj -target SnCmdbMap -configuration Release build
```

### Run Tests
```bash
xcodebuild test -project SnCmdbMap.xcodeproj -scheme SnCmdbMap
```

### Open in Xcode
```bash
open SnCmdbMap.xcodeproj
```

**Note**: This project uses Xcode's native build system, not Swift Package Manager. Command line Swift tools (`swift build`, `swift run`) are not applicable.

## Architecture Overview

### Core Components

**DataManager** (`DataManager.swift`): 
- Central state management using `@MainActor` and `ObservableObject`
- Loads and processes ServiceNow JSON data files
- Implements pathfinding algorithms to discover relationships between tables
- Manages inheritance hierarchy building from `sys_db_object.json`
- Generates multiple `PathGraph` objects for each discovered path between source/target tables

**GraphView** (`GraphView.swift`):
- Main graph visualization component with state-aware display logic
- Shows "working" animation, empty states, or multi-graph content based on data state
- Includes dedicated views for "no tables selected" vs "no paths found" scenarios
- Uses multi-graph layout system for displaying multiple relationship paths
- Features automatic graph index reset when data changes and layout management

**GraphLayout** (`GraphLayout.swift`):
- Comprehensive graph layout engine with multiple algorithms
- Provides node positioning calculations for different layout types
- Handles content sizing and bounds calculation for graph views
- Supports layout animation and transitions

**TableTreeView** (`TableTreeView.swift`):
- Hierarchical tree navigation of CMDB tables
- Implements inheritance-based tree structure using recursive `TableTreeNode`
- Supports search filtering and source/target table selection
- Uses expandable/collapsible nodes with lazy loading

**SettingsView** (`SettingsView.swift`):
- Configuration interface for data directory selection
- File browser integration for JSON data location
- Error display for data loading issues
- Directory path management and validation

**Models** (`Models.swift`):
- `ServiceNowTable`: Core table definition with inheritance relationships
- `GraphNode`/`GraphEdge`: Graph visualization primitives
- `PathGraph`: Container for individual path visualization (nodes + edges + metadata)
- `RelationshipType`: CMDB relationship type definitions
- `SuggestedRelationship`: ServiceNow relationship suggestions

### Data Flow Architecture

1. **Data Loading**: JSON files (`sys_db_object.json`, `cmdb_rel_type.json`, etc.) → `DataManager.loadData()`
2. **Graph Building**: Raw data → Combined inheritance + relationship graph → `buildCombinedGraph()`
3. **Path Finding**: BFS pathfinding with cycle detection → Multiple paths between source/target
4. **Path Graph Generation**: Each path → Individual `PathGraph` with isolated nodes/edges
5. **Visualization**: `PathGraph` array → UI switches between single/multi-graph display modes

### Key Architectural Patterns

**Graph Data Structure**: Combines two graph types into unified adjacency list:
- Inheritance graph: Parent-child relationships from `super_class` field
- CMDB relationship graph: Joined data from `cmdb_rel_type_suggest` + `cmdb_rel_type`

**Multi-Path Visualization**: Dynamic UI that detects single vs multiple paths:
- Single path: Traditional full-screen graph view with zoom/pan controls  
- Multiple paths: Vertical scroll view with individual `SinglePathGraphView` components
- Each path graph shows descriptive header with path length and table sequence

**Application Integration**: Supports both interactive and automated usage:
- Settings view for data directory selection via file browser
- Command line arguments for source/target table pre-selection
- Environment variable `CMDB_DATA_DIR` support for automated workflows
- Built-in JSON file validation and error reporting

## Data Requirements

The application requires ServiceNow JSON export files:
- `sys_db_object.json` (required): Table definitions with inheritance hierarchy
- `cmdb_rel_type.json` (required): CMDB relationship type definitions  
- `cmdb_rel_type_suggest.json` (required): Suggested relationships between tables
- `em_suggested_relation_type.json` (optional): Extended relationship suggestions
- `sys_package.json` (required): Package information for table organization

## Development Notes

### Platform Requirements
- macOS 14.0+ (deployment target in Xcode project)
- Xcode 15.0+ with Swift 5.9+ toolchain
- SwiftUI framework

### Performance Considerations
- Pathfinding limited to 10 paths maximum and 8 depth levels to prevent infinite loops
- Large JSON files (>7MB) loaded asynchronously with progress indicators
- Lazy loading used in tree view for better memory efficiency
- Graph layout calculations cached per geometry change

### State Management
- All UI state managed through `@Published` properties in `DataManager`
- `hasAttemptedGeneration` flag distinguishes between "no tables selected" and "no paths found" states
- Graph visualization state includes layout selection and current graph index tracking
- Command line arguments passed through app lifecycle via `CommandLineArgs` struct
- Settings view state management for directory selection and validation