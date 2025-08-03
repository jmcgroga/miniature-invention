# ServiceNow CMDB Relationship Mapper

A macOS SwiftUI application that analyzes and visualizes ServiceNow Configuration Management Database (CMDB) table relationships. The application helps users understand the complex inheritance and relationship structures between ServiceNow tables by providing an interactive tree view and graph visualization.

## Features

- **Interactive Tree View**: Hierarchical navigation of CMDB tables with inheritance-based structure
- **Graph Visualization**: Visual representation of table relationships and inheritance paths
- **Multi-Path Discovery**: Finds and displays multiple relationship paths between selected tables
- **Search and Filter**: Quick table lookup with real-time filtering
- **Path Analysis**: Detailed analysis of relationship paths with metadata
- **Data Directory Management**: Configurable data source with file browser integration

## Requirements

- macOS 14.0 or later
- Xcode 15.0 or later (for development)
- ServiceNow JSON export files (see Required Files section)

## Installation

1. Download or clone this repository
2. Open `SnCmdbMap.xcodeproj` in Xcode
3. Build and run the application

## Usage

1. **Configure Data Directory**: Use the Settings view to select the folder containing your ServiceNow JSON export files
2. **Select Tables**: Choose source and target tables from the hierarchical tree view
3. **Visualize Relationships**: View the discovered relationship paths in the graph visualization
4. **Explore Paths**: Navigate between multiple paths when available

### Command Line Usage

The application supports command line arguments for automation:

```bash
# Pre-select source and target tables
./CMDB\ Map.app/Contents/MacOS/CMDB\ Map --source "incident" --target "cmdb_ci_computer"

# Set data directory via environment variable
CMDB_DATA_DIR="/path/to/json/files" ./CMDB\ Map.app/Contents/MacOS/CMDB\ Map
```

## Required Files

The application requires the following ServiceNow JSON export files in the configured data directory. Each file name corresponds to the ServiceNow table name:

### Required Files

| File Name | ServiceNow Table | Description |
|-----------|------------------|-------------|
| `sys_db_object.json` | sys_db_object | Table definitions with inheritance hierarchy |
| `cmdb_rel_type.json` | cmdb_rel_type | CMDB relationship type definitions |
| `cmdb_rel_type_suggest.json` | cmdb_rel_type_suggest | Suggested relationships between tables |
| `sys_package.json` | sys_package | Package information for table organization |

### Optional Files

| File Name | ServiceNow Table | Description |
|-----------|------------------|-------------|
| `em_suggested_relation_type.json` | em_suggested_relation_type | Extended relationship suggestions |

## Exporting Data from ServiceNow

To export the required JSON files from your ServiceNow instance:

1. Navigate to the respective table in ServiceNow
2. Use the export functionality to export as JSON
3. Save the files with the exact names listed above
4. Place all files in a single directory
5. Configure the application to use this directory

## Architecture

The application follows a clean SwiftUI architecture with the following key components:

- **DataManager**: Central state management and data processing
- **GraphView**: Main graph visualization with multi-path support  
- **TableTreeView**: Hierarchical table navigation
- **GraphLayout**: Graph positioning and layout algorithms
- **SettingsView**: Configuration interface

## Development

### Building

```bash
# Debug build
xcodebuild -project SnCmdbMap.xcodeproj -target SnCmdbMap -configuration Debug build

# Release build  
xcodebuild -project SnCmdbMap.xcodeproj -target SnCmdbMap -configuration Release build
```

### Testing

```bash
# Run all tests
xcodebuild test -project SnCmdbMap.xcodeproj -scheme SnCmdbMap
```

## Performance Notes

- Pathfinding is limited to 10 paths maximum and 8 depth levels to prevent infinite loops
- Large JSON files (>7MB) are loaded asynchronously with progress indicators
- Graph layout calculations are cached for better performance

## License

This project is provided as-is for analyzing ServiceNow CMDB relationships.