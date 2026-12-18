extends NavigationRegion2D
class_name EnemyNavigationRegion

signal navigation_baked

@export_node_path("Polygon2D") var navigation_bounds_path: NodePath
@export_node_path("Node") var geometry_root_path: NodePath = NodePath("..")
@export_range(0.0, 64.0, 0.5) var agent_radius: float = 20.0
@export_flags_2d_physics var static_collision_mask: int = 1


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

	var polygon := NavigationPolygon.new()
	polygon.agent_radius = agent_radius
	polygon.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	polygon.parsed_collision_mask = static_collision_mask
	polygon.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN

	var outline := PackedVector2Array()
	for point in bounds.polygon:
		outline.append(to_local(bounds.to_global(point)))
	polygon.add_outline(outline)

	var source_geometry := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(polygon, source_geometry, geometry_root)
	NavigationServer2D.bake_from_source_geometry_data(polygon, source_geometry)
	navigation_polygon = polygon

	await get_tree().physics_frame
	await get_tree().physics_frame
	navigation_baked.emit()
