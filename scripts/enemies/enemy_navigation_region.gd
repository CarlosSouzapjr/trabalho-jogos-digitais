extends NavigationRegion2D
class_name EnemyNavigationRegion

signal navigation_baked

@export_node_path("Polygon2D") var navigation_bounds_path: NodePath
@export_node_path("Node") var geometry_root_path: NodePath = NodePath("..")
@export_range(0.0, 64.0, 0.5) var agent_radius: float = 20.0
@export_flags_2d_physics var static_collision_mask: int = 5

var room_outline := PackedVector2Array()
var profile_maps: Dictionary[Vector2i, RID] = {}
var profile_regions: Array[RID] = []
var profile_polygons: Array[NavigationPolygon] = []


func _ready() -> void:
	call_deferred("_build_navigation")


func _build_navigation() -> void:
	var bounds := get_node_or_null(navigation_bounds_path) as Polygon2D
	if bounds == null or bounds.polygon.size() < 3:
		push_error("EnemyNavigationRegion requires a Polygon2D with at least three points.")
		return

	var geometry_root := get_node_or_null(geometry_root_path)
	if geometry_root == null:
		push_error("EnemyNavigationRegion requires a valid geometry root.")
		return

	room_outline.clear()
	for point in bounds.polygon:
		room_outline.append(to_local(bounds.to_global(point)))
	navigation_polygon = _bake_polygon(agent_radius, static_collision_mask, geometry_root)
	await get_tree().physics_frame
	await get_tree().physics_frame
	navigation_baked.emit()


func map_for(clearance: float, airborne: bool) -> RID:
	if room_outline.is_empty():
		return RID()
	var mask := static_collision_mask & ~4 if airborne else static_collision_mask
	var radius := ceilf(clearance)
	if not airborne and radius <= agent_radius:
		radius = agent_radius
	var profile := Vector2i(ceili(radius * 2.0), mask)
	if profile_maps.has(profile):
		return profile_maps[profile]
	var polygon := navigation_polygon
	if radius != agent_radius or mask != static_collision_mask:
		polygon = _bake_polygon(radius, mask, get_node(geometry_root_path))
	var map := NavigationServer2D.map_create()
	var region := NavigationServer2D.region_create()
	NavigationServer2D.region_set_navigation_polygon(region, polygon)
	NavigationServer2D.region_set_transform(region, global_transform)
	NavigationServer2D.region_set_map(region, map)
	NavigationServer2D.map_set_active(map, true)
	profile_maps[profile] = map
	profile_regions.append(region)
	profile_polygons.append(polygon)
	return map


func contains_position(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(to_local(point), room_outline)


func _bake_polygon(radius: float, mask: int, geometry_root: Node) -> NavigationPolygon:
	var polygon := NavigationPolygon.new()
	polygon.agent_radius = radius
	polygon.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	polygon.parsed_collision_mask = mask
	polygon.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	polygon.add_outline(room_outline)

	var source_geometry := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(polygon, source_geometry, geometry_root)
	NavigationServer2D.bake_from_source_geometry_data(polygon, source_geometry)
	return polygon


func _exit_tree() -> void:
	for region in profile_regions:
		NavigationServer2D.free_rid(region)
	for map in profile_maps.values():
		NavigationServer2D.free_rid(map)
	profile_regions.clear()
	profile_maps.clear()
	profile_polygons.clear()
