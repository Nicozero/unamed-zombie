extends RefCounted
class_name RuntimeNavigationBuilder

static func build_for_map(map_root: Node3D) -> NavigationRegion3D:
	if not is_instance_valid(map_root):
		return null
	var existing := map_root.get_node_or_null("RuntimeNavigationRegion") as NavigationRegion3D
	if is_instance_valid(existing) and existing.navigation_mesh != null:
		return existing
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navigation_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	navigation_mesh.geometry_collision_mask = 1
	navigation_mesh.agent_radius = 0.34
	navigation_mesh.agent_height = 1.65
	navigation_mesh.agent_max_climb = 0.5
	navigation_mesh.agent_max_slope = 45.0
	navigation_mesh.cell_size = 0.25
	navigation_mesh.cell_height = 0.1
	navigation_mesh.filter_low_hanging_obstacles = true
	navigation_mesh.filter_ledge_spans = true
	navigation_mesh.filter_walkable_low_height_spans = true
	var source_geometry := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, source_geometry, map_root)
	NavigationServer3D.bake_from_source_geometry_data(navigation_mesh, source_geometry)
	if navigation_mesh.get_polygon_count() <= 0:
		push_warning("Runtime navigation bake produced no polygons for %s; NPCs will use collision steering." % map_root.name)
		return null
	var region := NavigationRegion3D.new()
	region.name = "RuntimeNavigationRegion"
	region.navigation_mesh = navigation_mesh
	map_root.add_child(region)
	return region
