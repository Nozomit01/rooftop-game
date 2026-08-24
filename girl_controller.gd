extends CharacterBody3D

@export_category("Hidden State")
@export var anxiety: float = 0.0
@export var anger: float = 0.0
@export var boredom: float = 0.0
@export var apathy: float = 0.0

@export_category("Placement")
@export var edge_inset: float = 0.85
@export var minimum_spawn_distance: float = 4.0
@export var maximum_spawn_distance: float = 11.0

@export_category("Behaviour")
@export var turn_speed: float = 3.2
@export var offscreen_move_delay: float = 1.0
@export var normal_reposition_min_time: float = 18.0
@export var normal_reposition_max_time: float = 32.0
@export var anxious_reposition_min_time: float = 10.0
@export var anxious_reposition_max_time: float = 18.0
@export var normal_edge_inset: float = 1.15
@export var anxious_edge_inset: float = 0.72
@export var apathy_freeze_threshold: float = 12.0

@export_category("Visual")
@export var texture_path: String = "res://models/girl/secretary_tex.png"

var _placed: bool = false
var dialogue_stage: String = "intro"
var opened_with_silence: bool = false
var smalltalk_topics: int = 0
var asked_view: bool = false
var asked_roof: bool = false
var asked_edge: bool = false
var asked_nervous: bool = false
var first_conversation_finished: bool = false

var dialogue_player: Node3D = null
var is_in_dialogue: bool = false
var edge_facing_yaw: float = 0.0

var behavior_player: CharacterBody3D = null
var behavior_camera: Camera3D = null
var roof_minimum: Vector3 = Vector3.ZERO
var roof_maximum: Vector3 = Vector3.ZERO
var roof_floor_y: float = 0.0
var behavior_ready: bool = false
var offscreen_time: float = 0.0
var time_until_reposition: float = 24.0
var reposition_requested: bool = false
var current_spot_index: int = -1


func _ready() -> void:
	call_deferred("_prepare_visual")
	call_deferred("_place_near_roof_edge")
	set_process(true)


func _process(delta: float) -> void:
	# Тело не анимируется и не крутится за игроком.
	# Здесь только логика смены места, причём исключительно вне кадра.
	if not behavior_ready or behavior_player == null:
		return
	if is_in_dialogue:
		offscreen_time = 0.0
		return
	if apathy >= apathy_freeze_threshold:
		offscreen_time = 0.0
		return

	if behavior_camera == null or not is_instance_valid(behavior_camera):
		behavior_camera = get_viewport().get_camera_3d()
		if behavior_camera == null:
			return

	time_until_reposition -= delta

	var head_point: Vector3 = global_position + Vector3(0.0, 1.15, 0.0)
	var visible_to_camera: bool = (
		not behavior_camera.is_position_behind(head_point)
		and behavior_camera.is_position_in_frustum(head_point)
	)

	if visible_to_camera:
		offscreen_time = 0.0
		return

	offscreen_time += delta

	if offscreen_time < offscreen_move_delay:
		return

	if reposition_requested or time_until_reposition <= 0.0:
		if _reposition_offscreen():
			reposition_requested = false
			_reset_reposition_timer()
		offscreen_time = 0.0


func get_interaction_text() -> String:
	return "Поговорить"


func interact(player: Node) -> void:
	if player != null and player.has_method("start_world_dialogue"):
		player.call("start_world_dialogue", self)


func on_dialogue_started(player_node: Node) -> void:
	is_in_dialogue = true
	dialogue_player = player_node as Node3D



func on_dialogue_ended() -> void:
	is_in_dialogue = false
	dialogue_player = null

	# После содержательного разговора девушка может сменить место,
	# но только когда игрок реально отвернётся.
	if smalltalk_topics > 0 or first_conversation_finished:
		reposition_requested = true



func get_available_dialogue_choices(_player: Node) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var game_state: Node = get_node_or_null("/root/GameState")

	if dialogue_stage == "intro":
		choices.append({
			"id": "intro_smoke",
			"text": "Просто вышел покурить.",
		})
		choices.append({
			"id": "intro_seen",
			"text": "Слушай, мы вроде раньше виделись.",
		})
		choices.append({
			"id": "intro_alone",
			"text": "Ты чего тут одна?",
		})
		choices.append({
			"id": "intro_silence",
			"text": "...",
		})

		if game_state != null and game_state.has_method("get_seen_ending_count"):
			var seen_count: int = int(game_state.call("get_seen_ending_count"))
			if seen_count > 0:
				choices.append({
					"id": "intro_deja_vu",
					"text": "Странно. Такое чувство, будто мы уже разговаривали.",
				})

	elif dialogue_stage == "recognition":
		choices.append({
			"id": "recognition_new",
			"text": "Я недавно переехал. Наверное, перепутал.",
		})
		choices.append({
			"id": "recognition_face",
			"text": "У тебя просто лицо знакомое.",
		})
		choices.append({
			"id": "recognition_how_long",
			"text": "Давно здесь сидишь?",
		})
		choices.append({
			"id": "recognition_leave",
			"text": "Ладно. Не буду мешать.",
		})

		if anxiety >= 1.5:
			choices.append({
				"id": "recognition_nervous",
				"text": "Ты как-то нервничаешь.",
			})

	elif dialogue_stage == "smalltalk":
		if not asked_view:
			choices.append({
				"id": "small_view",
				"text": "Вид отсюда хороший.",
			})

		if not asked_roof:
			choices.append({
				"id": "small_roof",
				"text": "Часто сюда выходишь?",
			})

		if not asked_edge:
			choices.append({
				"id": "small_edge",
				"text": "Ты чего всё вниз смотришь?",
			})

		if anxiety >= 3.0 and not asked_nervous:
			choices.append({
				"id": "small_nervous",
				"text": "Ты точно в порядке?",
			})

		choices.append({
			"id": "small_silence",
			"text": "...",
		})

		if smalltalk_topics >= 2:
			choices.append({
				"id": "small_stay",
				"text": "Я пока тут посижу.",
			})

		choices.append({
			"id": "small_leave",
			"text": "Ладно, не буду мешать.",
		})

	elif dialogue_stage == "pause":
		if first_conversation_finished:
			choices.append({
				"id": "pause_nevermind",
				"text": "Да ничего. Просто так.",
			})

	return choices


func select_dialogue_choice(choice_id: String, _player: Node) -> Dictionary:
	var game_state: Node = get_node_or_null("/root/GameState")

	match choice_id:
		# ---------------- INTRO ----------------
		"intro_smoke":
			dialogue_stage = "recognition"
			return {
				"response": "А. Значит, крышу уже освоил. Быстро.",
				"continue": true,
			}

		"intro_seen":
			dialogue_stage = "smalltalk"
			return {
				"response": "Нет. Я тебя вообще впервые вижу.",
				"continue": true,
			}

		"intro_alone":
			_apply_state_change(1.5, 0.0, 0.5, 0.0)
			dialogue_stage = "recognition"
			return {
				"response": "А ты чего тут не один? Хотя стоп. Мы вообще знакомы?",
				"continue": true,
			}

		"intro_silence":
			opened_with_silence = true
			dialogue_stage = "recognition"
			return {
				"response": "Чё пялишься?",
				"continue": true,
			}

		"intro_deja_vu":
			_apply_state_change(0.0, 0.0, 0.0, 1.5)
			dialogue_stage = "smalltalk"
			return {
				"response": "Мы впервые разговариваем. Ты меня уже пугаешь.",
				"continue": true,
			}

		# ------------- RECOGNITION -------------
		"recognition_new":
			dialogue_stage = "smalltalk"
			return {
				"response": "Тогда понятно. Неплохое начало знакомства: сначала придумал, что мы знакомы.",
				"continue": true,
			}

		"recognition_face":
			_apply_state_change(0.0, 0.0, 0.5, 0.0)
			dialogue_stage = "smalltalk"
			return {
				"response": "Удобно. Так можно половину дома знать.",
				"continue": true,
			}

		"recognition_how_long":
			_apply_state_change(1.0, 0.0, 0.0, 0.0)
			dialogue_stage = "smalltalk"
			return {
				"response": "Не засекала. Достаточно, чтобы замёрзнуть и не уйти.",
				"continue": true,
			}

		"recognition_nervous":
			_apply_state_change(3.0, 1.0, 0.5, 0.0)
			dialogue_stage = "smalltalk"
			asked_nervous = true
			return {
				"response": "А ты всегда так быстро ставишь людям диагноз по лицу?",
				"continue": true,
			}

		"recognition_leave":
			return {
				"response": "Уже мешаешь. Поздно.",
				"continue": false,
			}

		# --------------- SMALLTALK ---------------
		"small_view":
			asked_view = true
			smalltalk_topics += 1
			_apply_state_change(-0.5, 0.0, -0.5, 0.0)
			return {
				"response": "Ага. Особенно если не смотреть вниз. Там романтики поменьше.",
				"continue": true,
			}

		"small_roof":
			asked_roof = true
			smalltalk_topics += 1
			_apply_state_change(0.8, 0.0, 0.0, 0.0)
			return {
				"response": "Иногда. Тут хотя бы никто не спрашивает, почему я молчу.",
				"continue": true,
			}

		"small_edge":
			asked_edge = true
			smalltalk_topics += 1
			_apply_state_change(4.0, 0.5, 0.0, 0.0)
			return {
				"response": "Потому что вверх я уже насмотрелась.",
				"continue": true,
			}

		"small_nervous":
			asked_nervous = true
			smalltalk_topics += 1
			_apply_state_change(3.5, 1.2, 0.8, 0.0)
			return {
				"response": "Я стою на крыше с незнакомым мужиком под утро. Конечно я образец спокойствия.",
				"continue": true,
			}

		"small_silence":
			smalltalk_topics += 1

			if opened_with_silence and anxiety < 3.0 and boredom < 2.0:
				if game_state != null and game_state.has_method("mark_rare_line"):
					game_state.call("mark_rare_line", "first_meeting_quiet")
				opened_with_silence = false
				return {
					"response": "Ты забавный. Обычно люди молчат только пока придумывают, что ещё спросить.",
					"continue": true,
				}

			_apply_state_change(-0.3, 0.0, -0.3, 0.0)
			return {
				"response": "Вот так даже неплохо.",
				"continue": true,
			}

		"small_stay":
			first_conversation_finished = true
			dialogue_stage = "pause"

			if anxiety >= 7.0:
				return {
					"response": "Сиди. Только давай без допроса, ладно?",
					"continue": false,
				}

			if boredom >= 3.0:
				return {
					"response": "Сиди. Можешь даже пару минут ничего не советовать.",
					"continue": false,
				}

			return {
				"response": "Сиди. Крыша не моя.",
				"continue": false,
			}

		"small_leave":
			first_conversation_finished = true
			dialogue_stage = "pause"
			return {
				"response": "М-м. Удачи не потеряться по дороге к двери.",
				"continue": false,
			}

		# ---------------- PAUSE ----------------
		"pause_nevermind":
			return {
				"response": "Очень продуктивно.",
				"continue": false,
			}

	return {
		"response": "",
		"continue": false,
	}


func _apply_state_change(
	anxiety_delta: float,
	anger_delta: float,
	boredom_delta: float,
	apathy_delta: float
) -> void:
	anxiety = clampf(anxiety + anxiety_delta, 0.0, 100.0)
	anger = clampf(anger + anger_delta, 0.0, 100.0)
	boredom = clampf(boredom + boredom_delta, 0.0, 100.0)
	apathy = clampf(apathy + apathy_delta, 0.0, 100.0)


func _prepare_visual() -> void:
	var texture: Texture2D = load(texture_path) as Texture2D
	if texture == null:
		push_warning("Не удалось загрузить текстуру девушки: %s" % texture_path)
		return
	_apply_texture_recursive(self, texture)


func _apply_texture_recursive(node: Node, texture: Texture2D) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
				var source_material: Material = mesh_instance.get_active_material(surface_index)
				var material: StandardMaterial3D = StandardMaterial3D.new()

				if source_material is BaseMaterial3D:
					var source_base: BaseMaterial3D = source_material as BaseMaterial3D
					material.cull_mode = source_base.cull_mode
					material.transparency = source_base.transparency

				material.albedo_texture = texture
				material.roughness = 0.82
				mesh_instance.set_surface_override_material(surface_index, material)

	for child: Node in node.get_children():
		_apply_texture_recursive(child, texture)


func _place_near_roof_edge() -> void:
	if _placed:
		return

	var root: Node = get_tree().current_scene
	if root == null:
		return

	var player: CharacterBody3D = root.get_node_or_null("player") as CharacterBody3D
	var building: Node = root.get_node_or_null("build_001")
	if player == null or building == null:
		push_warning("Не удалось автоматически поставить девушку: player/build_001 не найдены")
		return

	var roof_body: Node = building.find_child("RoofCollision", true, false)
	if roof_body == null:
		push_warning("RoofCollision не найден")
		return

	var roof_collision: CollisionShape3D = null
	for child: Node in roof_body.get_children():
		if child is CollisionShape3D:
			roof_collision = child as CollisionShape3D
			break

	if roof_collision == null or not (roof_collision.shape is ConcavePolygonShape3D):
		push_warning("Не удалось определить форму крыши для позиции девушки")
		return

	var concave: ConcavePolygonShape3D = roof_collision.shape as ConcavePolygonShape3D
	var faces: PackedVector3Array = concave.get_faces()
	if faces.is_empty():
		return

	var minimum: Vector3 = Vector3(INF, INF, INF)
	var maximum: Vector3 = Vector3(-INF, -INF, -INF)
	var maximum_y: float = -INF

	for local_point: Vector3 in faces:
		var world_point: Vector3 = roof_collision.global_transform * local_point
		minimum = minimum.min(world_point)
		maximum = maximum.max(world_point)
		maximum_y = maxf(maximum_y, world_point.y)

	var center: Vector3 = Vector3(
		(minimum.x + maximum.x) * 0.5,
		maximum_y,
		(minimum.z + maximum.z) * 0.5
	)

	behavior_player = player
	behavior_camera = get_viewport().get_camera_3d()
	roof_minimum = minimum
	roof_maximum = maximum
	roof_floor_y = maximum_y

	var player_pos: Vector3 = player.global_position
	var candidates: Array[Dictionary] = [
		{
			"edge": Vector3(minimum.x, maximum_y, clampf(player_pos.z, minimum.z, maximum.z)),
			"outward": Vector3(-1.0, 0.0, 0.0)
		},
		{
			"edge": Vector3(maximum.x, maximum_y, clampf(player_pos.z, minimum.z, maximum.z)),
			"outward": Vector3(1.0, 0.0, 0.0)
		},
		{
			"edge": Vector3(clampf(player_pos.x, minimum.x, maximum.x), maximum_y, minimum.z),
			"outward": Vector3(0.0, 0.0, -1.0)
		},
		{
			"edge": Vector3(clampf(player_pos.x, minimum.x, maximum.x), maximum_y, maximum.z),
			"outward": Vector3(0.0, 0.0, 1.0)
		},
	]

	var best: Dictionary = {}
	var best_score: float = INF

	for candidate: Dictionary in candidates:
		var edge_point: Vector3 = candidate["edge"] as Vector3
		var distance: float = Vector2(
			edge_point.x - player_pos.x,
			edge_point.z - player_pos.z
		).length()

		var score: float = 0.0
		if distance < minimum_spawn_distance:
			score += (minimum_spawn_distance - distance) * 10.0
		elif distance > maximum_spawn_distance:
			score += (distance - maximum_spawn_distance) * 2.0
		else:
			score += absf(distance - 6.5)

		if score < best_score:
			best_score = score
			best = candidate

	if best.is_empty():
		return

	var edge_point: Vector3 = best["edge"] as Vector3
	var outward: Vector3 = best["outward"] as Vector3
	var inward: Vector3 = (center - edge_point)
	inward.y = 0.0
	if inward.length() < 0.01:
		inward = -outward
	else:
		inward = inward.normalized()

	var target: Vector3 = edge_point + inward * edge_inset

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		target + Vector3(0.0, 4.0, 0.0),
		target - Vector3(0.0, 6.0, 0.0)
	)
	query.collide_with_areas = false
	query.exclude = [get_rid(), player.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)

	if not hit.is_empty():
		global_position = hit["position"] as Vector3
	else:
		global_position = Vector3(target.x, player.global_position.y, target.z)

	# Девушка смотрит наружу, вниз с края крыши.
	var look_target: Vector3 = global_position + outward * 4.0
	look_target.y = global_position.y
	look_at(look_target, Vector3.UP)
	edge_facing_yaw = rotation.y

	_placed = true
	behavior_ready = true
	_reset_reposition_timer()


func _reset_reposition_timer() -> void:
	if anxiety >= 6.0:
		time_until_reposition = randf_range(
			anxious_reposition_min_time,
			anxious_reposition_max_time
		)
	else:
		time_until_reposition = randf_range(
			normal_reposition_min_time,
			normal_reposition_max_time
		)


func _reposition_offscreen() -> bool:
	if behavior_player == null:
		return false

	var spots: Array[Dictionary] = _build_behavior_spots()
	if spots.is_empty():
		return false

	var best_index: int = -1
	var best_score: float = -INF

	for index: int in range(spots.size()):
		if index == current_spot_index:
			continue

		var spot: Dictionary = spots[index]
		if not bool(spot.get("valid", false)):
			continue

		var point: Vector3 = spot["position"] as Vector3
		var distance_from_current: float = Vector2(
			point.x - global_position.x,
			point.z - global_position.z
		).length()

		# Не прыгаем между почти одинаковыми точками.
		if distance_from_current < 2.2:
			continue

		var distance_from_player: float = Vector2(
			point.x - behavior_player.global_position.x,
			point.z - behavior_player.global_position.z
		).length()

		var score: float = randf_range(0.0, 2.0)

		# При скуке хочется уйти дальше от героя.
		score += distance_from_player * clampf(boredom / 8.0, 0.0, 1.5)

		# При тревоге приоритет получают точки у края.
		if anxiety >= 5.0 and bool(spot.get("edge", false)):
			score += 8.0

		# В спокойном состоянии не надо постоянно липнуть к краю.
		if anxiety < 3.0 and bool(spot.get("edge", false)):
			score -= 1.5

		if score > best_score:
			best_score = score
			best_index = index

	if best_index < 0:
		return false

	var chosen: Dictionary = spots[best_index]
	var target: Vector3 = chosen["position"] as Vector3
	global_position = target
	current_spot_index = best_index

	var facing: Vector3 = chosen.get("facing", Vector3.FORWARD) as Vector3
	if facing.length_squared() > 0.001:
		var look_target: Vector3 = global_position + facing
		look_target.y = global_position.y
		look_at(look_target, Vector3.UP)
		edge_facing_yaw = rotation.y

	return true


func _build_behavior_spots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []

	var width: float = roof_maximum.x - roof_minimum.x
	var depth: float = roof_maximum.z - roof_minimum.z
	if width <= 0.1 or depth <= 0.1:
		return result

	var cx: float = (roof_minimum.x + roof_maximum.x) * 0.5
	var cz: float = (roof_minimum.z + roof_maximum.z) * 0.5

	var inset: float = anxious_edge_inset if anxiety >= 5.0 else normal_edge_inset
	var center: Vector3 = Vector3(cx, roof_floor_y, cz)

	var raw: Array[Dictionary] = [
		{
			"position": Vector3(roof_minimum.x + inset, roof_floor_y, cz),
			"facing": Vector3(-1.0, 0.0, 0.0),
			"edge": true,
		},
		{
			"position": Vector3(roof_maximum.x - inset, roof_floor_y, cz),
			"facing": Vector3(1.0, 0.0, 0.0),
			"edge": true,
		},
		{
			"position": Vector3(cx, roof_floor_y, roof_minimum.z + inset),
			"facing": Vector3(0.0, 0.0, -1.0),
			"edge": true,
		},
		{
			"position": Vector3(cx, roof_floor_y, roof_maximum.z - inset),
			"facing": Vector3(0.0, 0.0, 1.0),
			"edge": true,
		},
		{
			"position": Vector3(
				roof_minimum.x + width * 0.24,
				roof_floor_y,
				roof_minimum.z + depth * 0.30
			),
			"facing": (center - Vector3(
				roof_minimum.x + width * 0.24,
				roof_floor_y,
				roof_minimum.z + depth * 0.30
			)).normalized(),
			"edge": false,
		},
		{
			"position": Vector3(
				roof_maximum.x - width * 0.22,
				roof_floor_y,
				roof_maximum.z - depth * 0.28
			),
			"facing": (center - Vector3(
				roof_maximum.x - width * 0.22,
				roof_floor_y,
				roof_maximum.z - depth * 0.28
			)).normalized(),
			"edge": false,
		},
	]

	for candidate: Dictionary in raw:
		var candidate_position: Vector3 = candidate["position"] as Vector3
		var grounded: Variant = _ground_roof_point(candidate_position)
		if grounded is Vector3:
			var grounded_position: Vector3 = grounded as Vector3
			candidate["position"] = grounded_position
			candidate["valid"] = true
		else:
			candidate["valid"] = false

		result.append(candidate)

	return result


func _ground_roof_point(candidate: Vector3) -> Variant:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		candidate + Vector3(0.0, 3.5, 0.0),
		candidate - Vector3(0.0, 4.0, 0.0)
	)
	query.collide_with_areas = false

	var exclude_list: Array[RID] = [get_rid()]
	if behavior_player != null:
		exclude_list.append(behavior_player.get_rid())
	query.exclude = exclude_list

	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return null

	var hit_position: Vector3 = hit["position"] as Vector3

	# Если луч попал на крышу оставшейся надстройки, а не на основной пол,
	# такую точку не используем.
	if absf(hit_position.y - roof_floor_y) > 0.35:
		return null

	return hit_position
