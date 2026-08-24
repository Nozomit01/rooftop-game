extends Node3D

# Дополнительные коллизии крыши строятся уже после импорта FBX, то есть по
# реальным мировым координатам модели. Для периметра используется не прямоугольный
# AABB, а граница верхней поверхности roof collision, поэтому углы и неровная
# форма крыши больше не оставляют щелей, через которые можно выпасть.

@export var barrier_height: float = 2.6
@export var barrier_thickness: float = 0.14
@export var barrier_bottom_extra: float = 0.35
@export var boundary_overlap: float = 0.30
@export var corner_guard_size: float = 0.24
@export var top_surface_tolerance: float = 0.45
@export var edge_quantize_scale: float = 100.0

var _generated_root: Node3D
var _perimeter_body: StaticBody3D


func _ready() -> void:
	call_deferred("_build_runtime_collisions")


func _build_runtime_collisions() -> void:
	var building: Node = get_node_or_null("build_001")
	if building == null:
		push_warning("build_001 не найден: дополнительные коллизии крыши не созданы")
		return

	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedRoofCollisions"
	add_child(_generated_root)

	# На крыше было две крупные надстройки. Оставляем только одну:
	# автоматически убираем ту, которая занимает большую площадь по XZ.
	var apartment: Node = building.find_child("apartment_02_fine", true, false)
	if apartment != null:
		var rooftop_rooms: Array[MeshInstance3D] = []

		for mesh_name: String in ["polySurface3489", "polySurface3490"]:
			var mesh_node: MeshInstance3D = apartment.find_child(mesh_name, true, false) as MeshInstance3D
			if mesh_node != null:
				rooftop_rooms.append(mesh_node)
			else:
				push_warning("%s не найден" % mesh_name)

		var removed_room: MeshInstance3D = _find_largest_footprint_mesh(rooftop_rooms)

		for room_mesh: MeshInstance3D in rooftop_rooms:
			if room_mesh == removed_room:
				room_mesh.visible = false
				room_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue

			_add_exact_mesh_collision(room_mesh)
	else:
		push_warning("apartment_02_fine не найден: надстройки крыши не обработаны")

	var roof_shape: CollisionShape3D = _find_roof_collision_shape(building)
	if roof_shape != null:
		if _build_precise_perimeter(roof_shape):
			return

		var bounds: Dictionary = _get_world_bounds_from_shape(roof_shape)
		if bounds.has("min") and bounds.has("max"):
			var minimum: Vector3 = bounds["min"] as Vector3
			var maximum: Vector3 = bounds["max"] as Vector3
			_build_rectangle_fallback(minimum, maximum)
			return

	var roof_mesh: MeshInstance3D = building.find_child("polySurface3488", true, false) as MeshInstance3D
	if roof_mesh != null:
		var fallback_bounds: Dictionary = _get_world_bounds_from_mesh(roof_mesh)
		if fallback_bounds.has("min") and fallback_bounds.has("max"):
			var minimum_mesh: Vector3 = fallback_bounds["min"] as Vector3
			var maximum_mesh: Vector3 = fallback_bounds["max"] as Vector3
			_build_rectangle_fallback(minimum_mesh, maximum_mesh)
	else:
		push_warning("Не удалось вычислить границы крыши: защитный периметр не создан")


func _find_largest_footprint_mesh(meshes: Array[MeshInstance3D]) -> MeshInstance3D:
	var largest_mesh: MeshInstance3D = null
	var largest_area: float = -1.0

	for mesh_node: MeshInstance3D in meshes:
		if mesh_node == null:
			continue

		var bounds: Dictionary = _get_world_bounds_from_mesh(mesh_node)
		if not bounds.has("min") or not bounds.has("max"):
			continue

		var minimum: Vector3 = bounds["min"] as Vector3
		var maximum: Vector3 = bounds["max"] as Vector3

		var width: float = maxf(maximum.x - minimum.x, 0.0)
		var depth: float = maxf(maximum.z - minimum.z, 0.0)
		var area: float = width * depth

		if area > largest_area:
			largest_area = area
			largest_mesh = mesh_node

	return largest_mesh


func _add_exact_mesh_collision(mesh_node: MeshInstance3D) -> void:
	if mesh_node.mesh == null:
		return

	var shape: ConcavePolygonShape3D = mesh_node.mesh.create_trimesh_shape()
	if shape == null:
		return

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "%s_RuntimeCollision" % mesh_node.name
	mesh_node.add_child(body)

	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = shape
	body.add_child(collision)


func _find_roof_collision_shape(building: Node) -> CollisionShape3D:
	var roof_body: Node = building.find_child("RoofCollision", true, false)
	if roof_body == null:
		return null

	for child: Node in roof_body.get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	return null


func _build_precise_perimeter(collision: CollisionShape3D) -> bool:
	if not (collision.shape is ConcavePolygonShape3D):
		return false

	var concave: ConcavePolygonShape3D = collision.shape as ConcavePolygonShape3D
	var local_points: PackedVector3Array = concave.get_faces()
	if local_points.size() < 3:
		return false

	var world_points: PackedVector3Array = PackedVector3Array()
	var maximum_y: float = -INF
	for local_point: Vector3 in local_points:
		var world_point: Vector3 = collision.global_transform * local_point
		world_points.append(world_point)
		maximum_y = maxf(maximum_y, world_point.y)

	var edge_counts: Dictionary = {}
	var edge_points: Dictionary = {}

	for index: int in range(0, world_points.size(), 3):
		if index + 2 >= world_points.size():
			break

		var a: Vector3 = world_points[index]
		var b: Vector3 = world_points[index + 1]
		var c: Vector3 = world_points[index + 2]
		var normal: Vector3 = (b - a).cross(c - a).normalized()
		var average_y: float = (a.y + b.y + c.y) / 3.0

		# Берём только верхнюю, почти горизонтальную поверхность пола крыши.
		if absf(normal.y) < 0.65:
			continue
		if average_y < maximum_y - top_surface_tolerance:
			continue

		_count_edge(a, b, edge_counts, edge_points)
		_count_edge(b, c, edge_counts, edge_points)
		_count_edge(c, a, edge_counts, edge_points)

	_perimeter_body = StaticBody3D.new()
	_perimeter_body.name = "PreciseRoofPerimeter"
	_perimeter_body.top_level = true
	_generated_root.add_child(_perimeter_body)
	_perimeter_body.global_transform = Transform3D.IDENTITY

	var guard_points: Dictionary = {}
	var segment_count: int = 0

	for key: Variant in edge_counts.keys():
		var edge_count: int = int(edge_counts[key])
		if edge_count != 1:
			continue

		var pair_value: Variant = edge_points[key]
		if not (pair_value is Array):
			continue
		var pair: Array = pair_value as Array
		if pair.size() < 2:
			continue

		var start: Vector3 = pair[0] as Vector3
		var finish: Vector3 = pair[1] as Vector3
		if _create_boundary_segment(start, finish):
			segment_count += 1
			guard_points[_point_key(start)] = start
			guard_points[_point_key(finish)] = finish

	for guard_key: Variant in guard_points.keys():
		var point: Vector3 = guard_points[guard_key] as Vector3
		_create_corner_guard(point)

	if segment_count == 0:
		_perimeter_body.queue_free()
		_perimeter_body = null
		return false

	return true


func _count_edge(a: Vector3, b: Vector3, counts: Dictionary, points: Dictionary) -> void:
	var key: String = _edge_key(a, b)
	counts[key] = int(counts.get(key, 0)) + 1
	if not points.has(key):
		points[key] = [a, b]


func _edge_key(a: Vector3, b: Vector3) -> String:
	var a_key: String = _point_key(a)
	var b_key: String = _point_key(b)
	if a_key < b_key:
		return "%s|%s" % [a_key, b_key]
	return "%s|%s" % [b_key, a_key]


func _point_key(point: Vector3) -> String:
	var qx: int = int(round(point.x * edge_quantize_scale))
	var qz: int = int(round(point.z * edge_quantize_scale))
	return "%d:%d" % [qx, qz]


func _create_boundary_segment(start: Vector3, finish: Vector3) -> bool:
	if _perimeter_body == null:
		return false

	var flat_direction: Vector3 = Vector3(finish.x - start.x, 0.0, finish.z - start.z)
	var length: float = flat_direction.length()
	if length < 0.08:
		return false

	var midpoint: Vector3 = (start + finish) * 0.5
	var bottom_y: float = minf(start.y, finish.y) - barrier_bottom_extra
	var center_y: float = bottom_y + barrier_height * 0.5
	var angle: float = -atan2(flat_direction.z, flat_direction.x)

	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length + boundary_overlap, barrier_height, barrier_thickness)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.shape = box
	shape_node.position = Vector3(midpoint.x, center_y, midpoint.z)
	shape_node.rotation.y = angle
	_perimeter_body.add_child(shape_node)
	return true


func _create_corner_guard(point: Vector3) -> void:
	if _perimeter_body == null:
		return

	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(corner_guard_size, barrier_height, corner_guard_size)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.shape = box
	shape_node.position = Vector3(
		point.x,
		point.y - barrier_bottom_extra + barrier_height * 0.5,
		point.z
	)
	_perimeter_body.add_child(shape_node)


func _get_world_bounds_from_shape(collision: CollisionShape3D) -> Dictionary:
	if collision.shape is ConcavePolygonShape3D:
		var concave: ConcavePolygonShape3D = collision.shape as ConcavePolygonShape3D
		var points: PackedVector3Array = concave.get_faces()
		if points.is_empty():
			return {}

		var minimum: Vector3 = Vector3(INF, INF, INF)
		var maximum: Vector3 = Vector3(-INF, -INF, -INF)
		for local_point: Vector3 in points:
			var world_point: Vector3 = collision.global_transform * local_point
			minimum = minimum.min(world_point)
			maximum = maximum.max(world_point)
		return {"min": minimum, "max": maximum}

	return {}


func _get_world_bounds_from_mesh(mesh_node: MeshInstance3D) -> Dictionary:
	var aabb: AABB = mesh_node.get_aabb()
	var p: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array[Vector3] = [
		p,
		p + Vector3(s.x, 0, 0),
		p + Vector3(0, s.y, 0),
		p + Vector3(0, 0, s.z),
		p + Vector3(s.x, s.y, 0),
		p + Vector3(s.x, 0, s.z),
		p + Vector3(0, s.y, s.z),
		p + s,
	]

	var minimum: Vector3 = Vector3(INF, INF, INF)
	var maximum: Vector3 = Vector3(-INF, -INF, -INF)
	for corner: Vector3 in corners:
		var world_point: Vector3 = mesh_node.global_transform * corner
		minimum = minimum.min(world_point)
		maximum = maximum.max(world_point)
	return {"min": minimum, "max": maximum}


func _build_rectangle_fallback(minimum: Vector3, maximum: Vector3) -> void:
	var width: float = maxf(maximum.x - minimum.x, 1.0)
	var depth: float = maxf(maximum.z - minimum.z, 1.0)
	var center_x: float = (minimum.x + maximum.x) * 0.5
	var center_z: float = (minimum.z + maximum.z) * 0.5
	var bottom_y: float = minimum.y - barrier_bottom_extra
	var center_y: float = bottom_y + barrier_height * 0.5
	var thick: float = maxf(barrier_thickness, 0.14)

	_create_world_barrier(
		"PerimeterFront",
		Vector3(center_x, center_y, minimum.z),
		Vector3(width + thick * 2.0, barrier_height, thick)
	)
	_create_world_barrier(
		"PerimeterBack",
		Vector3(center_x, center_y, maximum.z),
		Vector3(width + thick * 2.0, barrier_height, thick)
	)
	_create_world_barrier(
		"PerimeterLeft",
		Vector3(minimum.x, center_y, center_z),
		Vector3(thick, barrier_height, depth + thick * 2.0)
	)
	_create_world_barrier(
		"PerimeterRight",
		Vector3(maximum.x, center_y, center_z),
		Vector3(thick, barrier_height, depth + thick * 2.0)
	)

	_create_world_barrier("CornerNW", Vector3(minimum.x, center_y, minimum.z), Vector3(thick * 1.5, barrier_height, thick * 1.5))
	_create_world_barrier("CornerNE", Vector3(maximum.x, center_y, minimum.z), Vector3(thick * 1.5, barrier_height, thick * 1.5))
	_create_world_barrier("CornerSW", Vector3(minimum.x, center_y, maximum.z), Vector3(thick * 1.5, barrier_height, thick * 1.5))
	_create_world_barrier("CornerSE", Vector3(maximum.x, center_y, maximum.z), Vector3(thick * 1.5, barrier_height, thick * 1.5))


func _create_world_barrier(node_name: String, world_position: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.top_level = true
	_generated_root.add_child(body)
	body.global_position = world_position

	var box: BoxShape3D = BoxShape3D.new()
	box.size = size

	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = box
	body.add_child(collision)
