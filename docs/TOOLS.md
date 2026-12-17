# Tools

The MCP server exposes 138 tools. Most are ported from
[LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server); see its
[COMMANDS.md](https://github.com/LuDattilo/revit-mcp-server/blob/main/COMMANDS.md) for parameter examples.
Lengths are in millimeters. Your AI client sees each tool's full description and parameters.

Regenerate this file from the built server with `node server/scripts/list-tools.mjs > docs/TOOLS.md`.

| Tool | Description |
|---|---|
| `add_prefix_suffix` | Add prefix/suffix to parameter values. |
| `add_shared_parameter` | Add a shared parameter from the shared parameter file to categories. |
| `ai_element_filter` | An intelligent Revit element querying tool designed specifically for AI assistants to retrieve detailed element information from Revit projects. |
| `align_viewports` | Align viewports across sheets by placement or model coordinates. |
| `analyze_model_statistics` | Analyze model complexity with element counts. |
| `apply_view_template` | Apply or remove a view template on one or more views. |
| `audit_families` | Comprehensive family audit: health score, unused families, in-place families, instance counts per family/type, category breakdown, and cleanup recommendations. |
| `batch_create_sheets` | Create multiple sheets at once with title blocks and optional view placement. |
| `batch_export` | Export multiple views/sheets to PDF, DWG, DXF, DGN, or image formats. |
| `batch_modify_view_range` | Batch-modify view range (cut plane, top, bottom) for plan views. |
| `batch_rename` | Batch rename elements using find/replace, prefix, suffix, or regex. |
| `bulk_modify_parameter_values` | Bulk set, prefix, suffix, find/replace, or clear parameter values. |
| `cad_link_cleanup` | Analyze and clean up imported/linked CAD files in the model. |
| `calculate_rai` | Calculate Rapporto Aeroilluminante (RAI) — window-to-floor area ratio per Italian building code DM 5/7/1975. |
| `change_element_type` | Change the family type of one or more elements. |
| `check_family_health` | Analyze loaded families for file size, import issues, and naming. |
| `check_model_health` | Comprehensive BIM model health audit. |
| `clash_detection` | Detect geometric intersections (clashes) between two sets of elements. |
| `clear_parameter_values` | Clear parameter values on elements by category, view, or selection. |
| `color_elements` | Colorize elements by parameter value with auto or custom colors. |
| `copy_elements` | Copy elements with translation offset, optionally to another level. |
| `create_array` | Create linear or radial arrays of elements. |
| `create_callout_from_rooms` | Create callout views from rooms with auto-naming and crop regions. |
| `create_color_legend` | Color-code elements by parameter and place a color legend on a sheet. |
| `create_dimensions` | Create dimension lines between references or elements. |
| `create_door_schedule_by_room` | Create a Door Schedule organized by room with family, type, and dimensions |
| `create_elevations_from_rooms` | Create interior elevation views for rooms (N/S/E/W). |
| `create_filled_region` | Create a filled region in a view from boundary points. |
| `create_floor` | Create a floor element from boundary points on a level. |
| `create_grid` | Create grid lines (linear or arc) with optional naming pattern. |
| `create_level` | Create new levels at specified elevations. |
| `create_line_based_element` | Create line-based elements (walls, beams, pipes, ducts, etc.). |
| `create_material` | Create a new material or duplicate an existing one. |
| `create_material_takeoff_schedule` | Create a Material Takeoff schedule with quantities by category |
| `create_placeholder_sheets` | Create multiple placeholder sheets with sequential numbering. |
| `create_point_based_element` | Place point-based family instances at coordinates. |
| `create_revision` | List, create, or assign revisions to sheets. |
| `create_room` | Create rooms at specified locations with optional parameters. |
| `create_room_finish_schedule` | Create a Room Finish Schedule with Number, Name, Level, Area, and finish fields |
| `create_schedule` | Create native Revit schedule with all types (regular, key, material takeoff, sheet/view list, etc.), presets, fields, filters, sorting, grouping, and display options. |
| `create_sheet` | Create a new sheet with a title block. |
| `create_sheet_list_schedule` | Create a Sheet List schedule with sheet numbers, names, and revision info |
| `create_structural_framing_system` | Create a beam system from boundary lines on a level. |
| `create_surface_based_element` | Create surface-based elements (floors, ceilings, roofs) from points. |
| `create_text_note` | Create a text note in a view at specified coordinates. |
| `create_view` | Create floor plan, ceiling plan, section, elevation, or 3D views. |
| `create_view_filter` | Create, apply, or list view filters with parameter-based rules. |
| `create_view_list_schedule` | Create a View List schedule with view names, types, scales, and sheet placement |
| `create_view_template` | Create a new view template from an existing view. |
| `create_views_from_rooms` | Automatically create Callout, Section, or Elevation views from rooms. |
| `create_window_schedule_by_room` | Create a Window Schedule organized by room with family, type, dimensions, and sill/head heights |
| `create_workset` | Create a new user workset in the current workshared project. |
| `delete_element` | Delete elements by ID with optional dryRun preview. |
| `delete_schedule` | Delete a Revit schedule by ID or name. |
| `delete_selection` | Delete currently selected elements with optional dryRun preview. |
| `delete_workset` | Delete a user workset and move its elements to another workset. |
| `duplicate_schedule` | Duplicate a Revit schedule by ID or name with a new name. |
| `duplicate_sheet_with_content` | Duplicate a sheet including all annotations and detail items. |
| `duplicate_sheet_with_views` | Duplicate a sheet and its placed views onto a new sheet. |
| `duplicate_view` | Duplicate a view (independent, dependent, or with detailing). |
| `export_elements_data` | Export elements by category with selected parameters. |
| `export_families` | Export loaded families as .rfa files to a folder. |
| `export_room_data` | Export room data from the current Revit project. |
| `export_schedule` | Export a schedule view to CSV/TSV/TXT. |
| `export_shared_parameter_file` | Export the shared parameter file contents as structured data. |
| `export_to_excel` | Export elements by category to an Excel (.xlsx) file with color-coded columns. |
| `filter_by_parameter_value` | Filter and select elements by parameter value conditions. |
| `find_undimensioned_elements` | Find elements in the active view (or a specified view) that are not referenced by any dimension. |
| `find_untagged_elements` | Find elements in the active view (or a specified view) that do not have any tags. |
| `get_available_family_types` | Get available family types in the current Revit project. |
| `get_compound_structure` | Get the compound structure (layer stratigraphy) of a system family type (wall, floor, roof, ceiling). |
| `get_current_view_elements` | Get elements from the current active view in Revit. |
| `get_current_view_info` | Get details about the active view (type, scale, crop, etc.). |
| `get_element_parameters` | Get all parameters (instance and type) of one or more Revit elements by their IDs. |
| `get_elements_by_workset` | Get all elements belonging to a specific workset, with category summary and optional filtering. |
| `get_elements_in_spatial_volume` | Find all elements contained within spatial volumes: rooms, areas, or a custom bounding box. |
| `get_linked_elements` | Query elements from linked Revit models by category. |
| `get_material_properties` | Get detailed physical/thermal properties of a material. |
| `get_material_quantities` | Calculate material quantities and takeoffs from the current Revit project. |
| `get_materials` | List materials in the project, optionally filtered by class. |
| `get_phases` | List all phases in the project with their sequence order. |
| `get_project_info` | Get comprehensive project information from the active Revit document, including project metadata, phases, worksets, Revit links, and levels. |
| `get_room_openings` | Find doors and/or windows in rooms with full parameter extraction. |
| `get_schedule_data` | Read data from an existing schedule view. |
| `get_selected_elements` | Get info about currently selected elements in Revit. |
| `get_shared_parameters` | List shared parameters and their category bindings. |
| `get_warnings` | Get all warnings/errors in the current Revit model. |
| `get_worksets` | List worksets with element counts and open/close status. |
| `import_from_excel` | Import data from Excel into Revit element parameters. |
| `import_table` | Import a table (CSV/JSON) and apply values to element parameters. |
| `lines_per_view_count` | Count detail lines and model lines per view across the project. |
| `list_family_sizes` | List all families in the project with their instance count, type count, and metadata. |
| `list_schedulable_fields` | List all available schedule fields for a given Revit category. |
| `load_family` | Load a .rfa family, list loaded families, or duplicate a type. |
| `load_selection` | Load a previously saved element selection by name. |
| `manage_links` | List, reload, unload, or remove linked Revit/CAD/IFC files. |
| `manage_project_parameters` | Add, list, or delete project parameters with category bindings. |
| `manage_unplaced_views` | List or delete views not placed on any sheet. |
| `manage_view_templates` | List, create, apply, or modify view templates. |
| `match_element_properties` | Copy parameter values from a source element to target elements. |
| `measure_between_elements` | Measure distance between two elements or points. |
| `modify_element` | Move, rotate, or mirror elements in the model. |
| `modify_schedule` | Modify an existing Revit schedule: add/remove fields, set/clear filters, set/clear sorting, rename, or change display options. |
| `navigate_view` | Navigate views: activate a view, zoom to fit, zoom to specific elements, zoom in/out, or close a view. |
| `operate_element` | Perform operations: select, color, hide, unhide, pin, unpin, etc. |
| `override_graphics` | Override element graphics (color, lineweight, pattern, transparency). |
| `place_viewport` | Place a view on a sheet at specified coordinates. |
| `purge_unused` | Find and remove unused families, types, and materials. |
| `query_stored_data` | Query data previously stored via store_project_data. |
| `rename_families` | Rename loaded families with find/replace or prefix/suffix. |
| `rename_views` | Rename views using find/replace, prefix, suffix, or regex. |
| `rename_workset` | Rename an existing user workset. |
| `renumber_elements` | Renumber rooms, doors, windows, or parking by location or name. |
| `save_selection` | Save the current element selection with a name for later recall. |
| `say_hello` | Check the connection to Revit. |
| `section_box_from_selection` | Set or create a 3D section box fitted around selected elements. |
| `send_code_to_revit` | Execute custom C# code in Revit. |
| `set_active_workset` | Set the active workset. |
| `set_compound_structure` | Set or replace the compound structure (layer stratigraphy) of a system family type. |
| `set_element_parameters` | Set a parameter value on one or more elements. |
| `set_element_phase` | Assign created/demolished phase to elements. |
| `set_element_workset` | Move elements to a different workset. |
| `set_material_appearance` | Modify the visual appearance of a material: shading color, transparency, shininess, smoothness, pattern colors, and rendering properties (diffuse color, glossiness). |
| `set_material_assets` | Modify the structural and/or thermal asset properties of a material. |
| `set_material_properties` | Set identity and product information on Revit materials (Comments, Description, Manufacturer, Model, URL, Cost, Mark, Keynote, Name). |
| `set_view_crop` | Control the crop box of a view: enable/disable, set bounds from elements with offset or explicit coordinates, show/hide crop boundary. |
| `store_project_data` | Store key-value data in the Revit project as extensible storage. |
| `store_room_data` | Store custom key-value data on room elements. |
| `sync_csv_parameters` | Sync element parameters with a CSV file (import/export/roundtrip). |
| `tag_all_rooms` | Tag rooms in the current view with room tags. |
| `tag_all_walls` | Tag walls in the current view with wall tags. |
| `transfer_parameters` | Copy parameter values between elements of different categories. |
| `wipe_empty_tags` | Find and remove tags that have empty text or reference deleted/invalid elements. |
| `workflow_clash_review` | Detect clashes between two categories and visualize results. |
| `workflow_data_roundtrip` | Export parameters to CSV, edit externally, and re-import. |
| `workflow_model_audit` | Run a comprehensive model health audit with scoring. |
| `workflow_room_documentation` | Auto-generate room documentation: plans, sections, schedules. |
| `workflow_sheet_set` | Auto-create sheets from views with title blocks and viewports. |
