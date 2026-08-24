extends Node

enum RunMode {
	BOOT,
	ROOFTOP,
	INNER_WORLD,
	ENDING,
	AFTERMATH,
	HUB,
	TRUE_CINEMATIC,
	POST_TRUE,
}

const PrototypeUI = preload("res://prototype_ui.gd")
const PrototypeInteractable = preload("res://prototype_interactable.gd")
const PrototypeGaze = preload("res://prototype_gaze.gd")
const InnerWorld = preload("res://inner_world.gd")
const PrototypeAudio = preload("res://prototype_audio.gd")

const MAIN_EPISODES: Array[String] = [
	"mirror_walk",
	"pink_teeth",
	"assembly_line",
]
const TRACK_TITLES: Dictionary = {
	"wind_on_concrete": "Ветер по бетону",
	"six_fourteen": "06:14",
	"lift_did_not_arrive": "Лифт не приехал",
	"untitled_service": "Служебный трек без названия",
	"pigeon_administrator": "Администратор голубятни",
}

@export_category("Story timing")
@export var story_duration_seconds: float = 900.0
@export var final_grace_seconds: float = 38.0
@export var after_jump_seconds: float = 30.0
@export var idle_greeting_seconds: float = 8.0

@export_category("Prototype")
@export var random_prop_count: int = 6
@export var enable_first_launch_intro: bool = true

var root: Node3D
var player: CharacterBody3D
var camera: Camera3D
var girl: CharacterBody3D
var dialogue_ui: Control
var world_environment: WorldEnvironment
var sun_light: DirectionalLight3D
var game_state: Node
var ui: CanvasLayer
var audio: AudioStreamPlayer
var inner_world: CanvasLayer

var mode: int = RunMode.BOOT
var story_time: float = 0.0
var final_phase_started: bool = false
var final_grace_left: float = 0.0
var critical_choice_shown: bool = false
var critical_run_active: bool = false
var critical_run_time_left: float = 0.0
var ending_started: bool = false
var monologue_running: bool = false
var after_jump_left: float = 0.0
var hub_device_open: bool = false
var post_true_time: float = 0.0
var post_true_comment_index: int = 0
var credits_shown: bool = false

var cigarette_count: int = 5
var held_item: String = ""
var cigarette_lit: bool = false
var cigarette_time_left: float = 0.0
var device_held: bool = false
var track_index: int = 0
var track_playing: bool = false
var device_volume: int = 65
var secret_track_presses: int = 0

var door_interactable: Area3D
var bag_interactable: Area3D
var spark_interactable: Area3D
var left_hand_view_model: MeshInstance3D
var right_hand_view_model: MeshInstance3D
var device_view_model: MeshInstance3D
var cigarette_view_model: MeshInstance3D
var generated_props: Node3D
var absurd_leaks: Node3D
var hub_world: Node3D

var run_completed_episodes: Dictionary = {}
var run_function_branches: Dictionary = {}
var next_episode_index: int = 0
var dialogue_choice_count: int = 0
var ideal_choice_count: int = 0
var previous_mode_before_memory: int = RunMode.ROOFTOP
var active_episode_is_backup: bool = false

var idle_greeting_time: float = 0.0
var idle_greeting_triggered: bool = false
var girl_seen_once: bool = false
var girl_offscreen_time: float = 0.0
var step_glitch_armed: bool = false
var step_glitch_done: bool = false
var step_glitch_running: bool = false
var false_calm_pending: bool = false
var false_calm_time_left: float = 0.0

var night_top_color: Color = Color(0.035, 0.045, 0.10, 1.0)
var night_horizon_color: Color = Color(0.16, 0.12, 0.20, 1.0)
var dawn_top_color: Color = Color(0.23, 0.25, 0.38, 1.0)
var dawn_horizon_color: Color = Color(0.88, 0.39, 0.30, 1.0)
var sky_material: ProceduralSkyMaterial
var skybox_materials: Array[BaseMaterial3D] = []


func _ready() -> void:
	add_to_group("prototype_director")
	call_deferred("_bootstrap")


func _bootstrap() -> void:
	root = get_parent() as Node3D
	if root == null:
		push_error("PrototypeDirector должен быть дочерним узлом корня 3D-сцены.")
		return

	player = root.get_node_or_null("player") as CharacterBody3D
	girl = root.get_node_or_null("Girl") as CharacterBody3D
	world_environment = root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	sun_light = root.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	game_state = get_node_or_null("/root/GameState")
	if player == null or girl == null or game_state == null:
		push_error("PrototypeDirector: player, Girl или GameState не найдены.")
		return
	camera = player.get_node_or_null("Camera3D") as Camera3D
	dialogue_ui = root.get_node_or_null("Mobilecontrols/DialogueUI") as Control

	ui = PrototypeUI.new()
	ui.name = "PrototypeUI"
	root.add_child(ui)
	ui.bag_action.connect(_on_bag_action)
	ui.device_action.connect(_on_device_action)
	ui.hub_action.connect(_on_hub_action)
	ui.final_choice.connect(_on_final_choice)

	audio = PrototypeAudio.new()
	audio.name = "ProceduralAudio"
	root.add_child(audio)

	if dialogue_ui != null:
		if dialogue_ui.has_signal("choice_committed"):
			dialogue_ui.connect("choice_committed", _on_dialogue_choice_committed)
		if dialogue_ui.has_signal("dialogue_closed"):
			dialogue_ui.connect("dialogue_closed", _on_dialogue_closed)
	if girl.has_signal("state_changed"):
		girl.connect("state_changed", _on_girl_state_changed)
	if girl.has_signal("story_event"):
		girl.connect("story_event", _on_girl_story_event)

	_prepare_environment()
	await get_tree().physics_frame
	_create_prototype_world()

	if bool(game_state.call("is_post_true")):
		_start_post_true()
		return

	game_state.call("begin_new_run")
	if enable_first_launch_intro and not bool(game_state.get("first_launch_seen")):
		_set_player_locked(true)
		await ui.call("play_first_launch")
		game_state.call("set_first_launch_seen")
		_trigger_audio("door")

	mode = RunMode.ROOFTOP
	_set_player_locked(false)
	player.call("show_message", "Ночь. Крыша. Никакой задачи на экране.")


func _process(delta: float) -> void:
	if mode == RunMode.ROOFTOP:
		_process_rooftop(delta)
	elif mode == RunMode.AFTERMATH:
		_process_aftermath(delta)
	elif mode == RunMode.POST_TRUE:
		_process_post_true(delta)

	_process_cigarette(delta)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_F3 and dialogue_ui != null and dialogue_ui.has_method("toggle_dev_mode"):
		dialogue_ui.call("toggle_dev_mode")
	elif key_event.keycode == KEY_F5 and mode == RunMode.ROOFTOP:
		story_time = minf(story_duration_seconds, story_time + 60.0)
		player.call("show_message", "DEV: сюжетное время +60 секунд")
	elif key_event.keycode == KEY_F6 and mode == RunMode.ROOFTOP and girl.has_method("debug_raise_states"):
		girl.call("debug_raise_states")
		player.call("show_message", "DEV: параметры девушки повышены")


func handle_cancel() -> bool:
	if ui == null:
		return false
	if ui.has_method("is_choice_open") and bool(ui.call("is_choice_open")):
		return true
	if mode == RunMode.BOOT or mode == RunMode.ENDING or mode == RunMode.AFTERMATH or mode == RunMode.TRUE_CINEMATIC:
		return true
	if bool(ui.call("is_modal_open")):
		if mode == RunMode.HUB:
			_show_hub()
		else:
			ui.call("close_modal")
			_set_player_locked(mode != RunMode.ROOFTOP and mode != RunMode.POST_TRUE)
			ui.call("set_device_held", device_held)
			_update_view_model_visibility()
		return true
	if _can_open_device() and device_held:
		_open_device()
		return true
	return false


func get_contextual_interactable(active_camera: Camera3D) -> Node:
	if mode != RunMode.ROOFTOP and mode != RunMode.POST_TRUE:
		return null
	if bag_interactable == null or active_camera == null:
		return null
	if bool(ui.call("is_modal_open")):
		return null
	if active_camera.rotation.x > 0.40:
		return bag_interactable
	return null


func handle_world_action(action_id: String, _source: Node, _player_node: Node) -> void:
	match action_id:
		"leave_roof":
			if mode == RunMode.ROOFTOP:
				begin_ending("leave", "monologue" if final_phase_started else "ordinary")
		"open_bag":
			if mode == RunMode.ROOFTOP or mode == RunMode.POST_TRUE:
				_open_bag()
		"pink_spark":
			if mode == RunMode.ROOFTOP:
				_enter_available_inner_world()


func _process_rooftop(delta: float) -> void:
	story_time = minf(story_duration_seconds + 900.0, story_time + delta)
	_update_dawn()
	_process_idle_greeting(delta)
	_process_step_glitch(delta)
	_process_spark_availability()
	_process_critical_run(delta)

	if false_calm_pending:
		false_calm_time_left -= delta
		if false_calm_time_left <= 0.0:
			false_calm_pending = false
			_start_final_monologue()

	if not final_phase_started and story_time >= story_duration_seconds:
		_begin_final_phase()
	elif final_phase_started and not ending_started:
		final_grace_left -= delta
		if final_grace_left <= 0.0 and not false_calm_pending and not critical_run_active and not bool(ui.call("is_choice_open")):
			_start_final_monologue()

	var anxiety: float = float(girl.get("anxiety"))
	if anxiety >= 16.0 and not critical_choice_shown and not ending_started:
		_show_last_chance()


func _process_aftermath(delta: float) -> void:
	after_jump_left -= delta
	if camera != null and camera.rotation.x > 0.62:
		_finish_after_jump()
	elif after_jump_left <= 0.0:
		_finish_after_jump()


func _process_post_true(delta: float) -> void:
	post_true_time += delta
	var comment_times: PackedFloat32Array = PackedFloat32Array([8.0, 20.0, 36.0])
	var comments: PackedStringArray = PackedStringArray([
		"Странно. Здесь всегда кто-то должен был стоять.",
		"Я помню разговор, которого не было.",
		"Даже титры, наверное, решил придумать сам.",
	])
	if post_true_comment_index < comment_times.size() and post_true_time >= comment_times[post_true_comment_index]:
		player.call("show_message", comments[post_true_comment_index])
		post_true_comment_index += 1
	if post_true_time >= 48.0 and not credits_shown:
		credits_shown = true
		ui.call("show_post_true_credits")


func _process_cigarette(delta: float) -> void:
	if not cigarette_lit:
		return
	cigarette_time_left -= delta
	if cigarette_time_left <= 0.0:
		cigarette_lit = false
		held_item = ""
		_update_view_model_visibility()
		ui.call("show_subtitle", "Огонёк гаснет. Фильтр остаётся тёплым ещё секунду.", 2.6)


func _process_idle_greeting(delta: float) -> void:
	if idle_greeting_triggered or bool(girl.get("first_conversation_finished")):
		return
	if dialogue_ui != null and bool(dialogue_ui.call("is_active")):
		return
	var distance: float = player.global_position.distance_to(girl.global_position)
	if distance <= 4.3 and _camera_looks_at_girl():
		idle_greeting_time += delta
	else:
		idle_greeting_time = maxf(0.0, idle_greeting_time - delta * 0.5)
	if idle_greeting_time >= idle_greeting_seconds:
		idle_greeting_triggered = true
		if girl.has_method("open_with_silence"):
			girl.call("open_with_silence")
		if dialogue_ui != null and dialogue_ui.has_method("start_dialogue_with_line"):
			dialogue_ui.call("start_dialogue_with_line", girl, "Чё пялишься?")


func _process_step_glitch(delta: float) -> void:
	if step_glitch_done or step_glitch_running or not bool(girl.get("first_conversation_finished")):
		return
	var looking: bool = _camera_looks_at_girl()
	if looking:
		girl_seen_once = true
		if step_glitch_armed:
			_play_step_glitch()
	else:
		if girl_seen_once:
			girl_offscreen_time += delta
			if girl_offscreen_time >= 0.85:
				step_glitch_armed = true
		return
	if not step_glitch_armed:
		girl_offscreen_time = 0.0


func _play_step_glitch() -> void:
	step_glitch_running = true
	step_glitch_done = true
	var original_position: Vector3 = girl.global_position
	var outward: Vector3 = -girl.global_transform.basis.z
	outward.y = 0.0
	if outward.length_squared() < 0.01:
		outward = Vector3.FORWARD
	girl.global_position += outward.normalized() * 1.05 + Vector3(0.0, -0.25, 0.0)
	_trigger_audio("glitch")
	await ui.call("flash_glitch", 0.20)
	girl.global_position = original_position
	step_glitch_armed = false
	step_glitch_running = false


func _process_spark_availability() -> void:
	if spark_interactable != null or next_episode_index >= MAIN_EPISODES.size():
		return
	var topics_variant: Variant = girl.get("conversation_topics")
	var topics: int = int(topics_variant) if topics_variant != null else int(girl.get("smalltalk_topics"))
	var thresholds: PackedInt32Array = PackedInt32Array([2, 4, 6])
	if topics >= thresholds[next_episode_index]:
		_spawn_pink_spark()


func _begin_final_phase() -> void:
	if final_phase_started or ending_started:
		return
	final_phase_started = true
	final_grace_left = final_grace_seconds
	if girl.has_method("begin_final_phase"):
		girl.call("begin_final_phase")
	if next_episode_index < MAIN_EPISODES.size() and spark_interactable == null:
		_spawn_pink_spark()
	player.call("show_message", "Рассвет становится слишком похожим на уже виденный.")


func _show_last_chance() -> void:
	critical_choice_shown = true
	_set_player_locked(true)
	ui.call("show_final_choice", "Она делает шаг к краю.", [
		{"id": "critical_back", "text": "Отступить. Сказать: «Ладно. Я не буду давить»."},
		{"id": "critical_direct", "text": "Подбежать и приказать ей не прыгать."},
		{"id": "critical_silence", "text": "Ничего не говорить."},
	])


func _on_final_choice(choice_id: String) -> void:
	match choice_id:
		"critical_back":
			if girl.has_method("apply_external_state_change"):
				girl.call("apply_external_state_change", -6.0, -1.0, 0.0, 0.0)
			false_calm_pending = true
			false_calm_time_left = 22.0
			_set_player_locked(false)
			ui.call("show_subtitle", "Она отходит от края. На несколько минут становится почти спокойно.", 4.0)
		"critical_direct", "critical_silence":
			_set_player_locked(false)
			if choice_id == "critical_direct":
				critical_run_active = true
				critical_run_time_left = 5.0
				player.call("show_message", "Добеги до неё.")
			else:
				begin_ending("jump", "critical")
		"perfect_leave_together":
			_set_player_locked(false)
			if _can_trigger_absurd_ending():
				begin_ending("absurd")
			else:
				begin_ending("perfect", "together")
		"perfect_stay":
			_set_player_locked(false)
			begin_ending("perfect", "stay")


func _start_final_monologue() -> void:
	if ending_started or monologue_running:
		return
	monologue_running = true
	if dialogue_ui != null and bool(dialogue_ui.call("is_active")):
		dialogue_ui.call("end_dialogue")
	await ui.call("show_subtitle", "Я всё время думаю, что нормальные люди чувствуют какой-то момент, когда надо остановиться.", 4.8)
	if mode != RunMode.ROOFTOP:
		return
	await ui.call("show_subtitle", "А у меня всё уже случилось раньше. Осталось только догнать собственное решение.", 4.8)
	if mode != RunMode.ROOFTOP:
		return
	await ui.call("show_subtitle", "Может, это и есть детерминизм: не судьба, а усталость снова выбирать одно и то же.", 5.2)
	if mode != RunMode.ROOFTOP:
		return
	await ui.call("show_subtitle", "А хотя знаешь… навряд ли это сейчас важно.", 3.5)
	if mode == RunMode.ROOFTOP:
		begin_ending("jump", "monologue")


func _process_critical_run(delta: float) -> void:
	if not critical_run_active or ending_started:
		return
	critical_run_time_left -= delta
	if player.global_position.distance_to(girl.global_position) <= 1.55:
		critical_run_active = false
		var push_direction: Vector3 = player.global_position - girl.global_position
		push_direction.y = 0.0
		if push_direction.length_squared() < 0.01:
			push_direction = Vector3.BACK
		push_direction = push_direction.normalized()
		player.velocity = push_direction * 6.0 + Vector3.UP * 1.5
		_trigger_audio("impact")
		begin_ending("jump", "critical_push")
	elif critical_run_time_left <= 0.0:
		critical_run_active = false
		begin_ending("jump", "critical_missed")


func begin_ending(ending_id: String, variant: String = "") -> void:
	if mode != RunMode.ROOFTOP:
		return
	ending_started = true
	critical_run_active = false
	monologue_running = false
	_remove_spark()
	if dialogue_ui != null and bool(dialogue_ui.call("is_active")):
		dialogue_ui.call("end_dialogue")
	match ending_id:
		"jump":
			await _play_jump_ending(variant)
		"leave":
			await _play_leave_ending(variant)
		"perfect":
			await _play_perfect_ending(variant)
		"absurd":
			await _play_absurd_ending()


func _play_jump_ending(_variant: String) -> void:
	mode = RunMode.ENDING
	_set_player_locked(false)
	var start_position: Vector3 = girl.global_position
	var outward: Vector3 = -girl.global_transform.basis.z
	outward.y = 0.0
	if outward.length_squared() < 0.01:
		outward = Vector3.FORWARD
	girl.collision_layer = 0
	girl.collision_mask = 0
	var tween: Tween = create_tween()
	tween.tween_property(girl, "global_position", start_position + outward.normalized() * 2.6 + Vector3(0.0, -15.0, 0.0), 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.55).timeout
	_trigger_audio("impact")
	await tween.finished
	girl.hide()
	_create_cigarette_butt(start_position)
	mode = RunMode.AFTERMATH
	after_jump_left = after_jump_seconds
	player.call("show_message", "На бетоне тлеет недокуренная сигарета.")


func _finish_after_jump() -> void:
	if mode != RunMode.AFTERMATH:
		return
	mode = RunMode.ENDING
	_trigger_audio("glitch")
	await ui.call("flash_glitch", 0.38)
	_complete_ending("jump")


func _play_leave_ending(variant: String) -> void:
	mode = RunMode.ENDING
	_set_player_locked(true)
	_trigger_audio("door")
	await ui.call("show_subtitle", "Металлическая дверь закрывается за спиной.", 2.2)
	await get_tree().create_timer(0.9).timeout
	_trigger_audio("impact")
	await ui.call("show_subtitle", "Удар о бетон остаётся за кадром.", 2.8)
	if variant == "monologue":
		await ui.call("show_subtitle", "После удара кто-то очень тихо плачет. Источник звука не виден.", 3.6)
	_complete_ending("leave")


func _play_perfect_ending(variant: String) -> void:
	mode = RunMode.ENDING
	_set_player_locked(true)
	if girl.has_method("set_function_mode"):
		girl.call("set_function_mode", true)
	if variant == "together":
		await ui.call("show_subtitle", "Она кивает ровно тогда, когда должна. Вы уходите вместе.", 3.8)
		_trigger_audio("door")
		await get_tree().create_timer(1.0).timeout
		_trigger_audio("impact")
		await ui.call("show_subtitle", "Сзади что-то падает. Герой не оборачивается.", 3.4)
	else:
		await ui.call("show_subtitle", "Она перестаёт отвечать. Рассвет доходит до конца без развязки.", 4.2)
	_trigger_audio("glitch")
	await ui.call("flash_glitch", 0.36)
	_complete_ending("perfect")


func _play_absurd_ending() -> void:
	mode = RunMode.ENDING
	_set_player_locked(true)
	_spawn_absurd_leaks()
	await ui.call("show_subtitle", "Небо принимает цвет ошибки, которую никто не признаёт.", 3.5)
	await ui.call("show_subtitle", "Вы доходите до конца мира. За ним нет даже временной текстуры.", 3.9)
	_create_falling_girl_copies()
	for _index: int in range(3):
		_trigger_audio("impact")
		await get_tree().create_timer(0.72).timeout
	_trigger_audio("glitch")
	await ui.call("flash_glitch", 0.65)
	await ui.call("show_subtitle", "Падение повторяется на заднем плане. Потом ещё раз. Потом снова.", 4.0)
	_complete_ending("absurd")


func _complete_ending(ending_id: String) -> void:
	game_state.call("mark_ending_seen", ending_id)
	await ui.call("play_ending_transition")
	mode = RunMode.HUB
	_set_player_locked(true)
	_show_hub()


func _show_hub() -> void:
	mode = RunMode.HUB
	hub_device_open = false
	_prepare_hub_world()
	_set_player_locked(true, true)
	ui.call(
		"show_hub",
		game_state.call("get_memory_summary"),
		game_state.call("get_sticker_ids"),
		game_state.call("is_true_ending_available") and not game_state.call("has_seen_ending", "true")
	)


func _on_hub_action(action_id: String) -> void:
	match action_id:
		"device":
			hub_device_open = true
			_open_device()
		"next_run":
			_start_next_run()
		"true":
			_play_true_ending()


func _start_next_run() -> void:
	if mode != RunMode.HUB:
		return
	mode = RunMode.ENDING
	_set_player_locked(true)
	cigarette_lit = false
	held_item = ""
	_update_view_model_visibility()
	await ui.call("show_subtitle", "Сигарета падает на асфальт. Подошва тушит огонёк.", 1.7)
	_trigger_audio("impact")
	await ui.call("show_subtitle", "Шаги к дому. Металлическая дверь снова открывается наверху.", 2.1)
	_trigger_audio("door")
	await ui.call("play_ending_transition")
	get_tree().reload_current_scene()


func _play_true_ending() -> void:
	if not bool(game_state.call("is_true_ending_available")):
		return
	mode = RunMode.TRUE_CINEMATIC
	_set_player_locked(true)
	_trigger_audio("glitch")
	await ui.call("play_true_cinematic")
	_trigger_audio("impact")
	game_state.call("mark_true_ending_seen")
	get_tree().reload_current_scene()


func _start_post_true() -> void:
	mode = RunMode.POST_TRUE
	girl.hide()
	girl.process_mode = Node.PROCESS_MODE_DISABLED
	_remove_spark()
	_set_player_locked(false)
	_update_dawn(1.0)
	player.call("show_message", "Крыша пуста.")


func _open_bag() -> void:
	_set_player_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.call("show_bag", cigarette_count, held_item, cigarette_lit)


func _on_bag_action(action_id: String) -> void:
	match action_id:
		"cigarettes":
			if held_item == "cigarette":
				player.call("show_message", "Одна сигарета уже в руке.")
			elif cigarette_count <= 0:
				player.call("show_message", "Пачка пуста. Можно попросить у девушки.")
			else:
				cigarette_count -= 1
				held_item = "cigarette"
				cigarette_lit = false
				_update_view_model_visibility()
			ui.call("show_bag", cigarette_count, held_item, cigarette_lit)
		"lighter":
			if held_item != "cigarette":
				player.call("show_message", "Зажигать пока нечего.")
			elif cigarette_lit:
				player.call("show_message", "Она уже горит.")
			else:
				cigarette_lit = true
				cigarette_time_left = 42.0
				_trigger_audio("lighter")
				ui.call("show_subtitle", "Щелчок. На секунду пальцы становятся оранжевыми.", 2.4)
			ui.call("show_bag", cigarette_count, held_item, cigarette_lit)
		"device":
			device_held = true
			_update_view_model_visibility()
			ui.call("close_modal")
			_open_device()
		"close":
			ui.call("close_modal")
			_set_player_locked(false)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			ui.call("set_device_held", device_held)


func give_player_cigarette() -> void:
	cigarette_count += 1
	player.call("show_message", "Она протягивает сигарету фильтром вперёд.")


func player_has_cigarettes() -> bool:
	return cigarette_count > 0 or held_item == "cigarette"


func _open_device() -> void:
	if not _can_open_device():
		return
	var available_tracks: PackedStringArray = _available_track_ids()
	track_index = clampi(track_index, 0, available_tracks.size() - 1)
	var track_id: String = available_tracks[track_index]
	_set_player_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.call(
		"show_device",
		game_state.call("get_memory_summary"),
		game_state.call("get_memory_details"),
		game_state.call("get_sticker_ids"),
		str(TRACK_TITLES.get(track_id, track_id)),
		track_playing,
		device_volume,
		game_state.call("get_memory_episode_ids")
	)
	_hide_view_models()


func _can_open_device() -> bool:
	return mode == RunMode.ROOFTOP or mode == RunMode.HUB or mode == RunMode.POST_TRUE


func _available_track_ids() -> PackedStringArray:
	if game_state != null and game_state.has_method("get_unlocked_track_ids"):
		return game_state.call("get_unlocked_track_ids") as PackedStringArray
	return PackedStringArray(["wind_on_concrete"])


func _current_track_id() -> String:
	var available_tracks: PackedStringArray = _available_track_ids()
	track_index = clampi(track_index, 0, available_tracks.size() - 1)
	return available_tracks[track_index]


func _on_device_action(action_id: String) -> void:
	if action_id.begins_with("memory:"):
		var episode_id: String = action_id.trim_prefix("memory:")
		ui.call("close_modal")
		_start_inner_world(episode_id, true, episode_id.begins_with("backup_"))
		return

	var available_tracks: PackedStringArray = _available_track_ids()
	track_index = clampi(track_index, 0, available_tracks.size() - 1)
	match action_id:
		"zoom":
			_open_device()
		"play_pause":
			track_playing = not track_playing
			if _current_track_id() == "untitled_service" and bool(game_state.call("is_secret_non_ending_available")) and not bool(game_state.call("has_seen_secret_non_ending")):
				secret_track_presses += 1
				if secret_track_presses >= 6:
					_play_secret_non_ending()
					return
		"previous":
			track_index = posmod(track_index - 1, available_tracks.size())
		"next":
			track_index = posmod(track_index + 1, available_tracks.size())
		"volume_down":
			device_volume = maxi(0, device_volume - 10)
			audio.call("set_master_level", float(device_volume) / 100.0)
		"volume_up":
			device_volume = mini(100, device_volume + 10)
			audio.call("set_master_level", float(device_volume) / 100.0)
		"close":
			if mode == RunMode.HUB:
				_show_hub()
			else:
				ui.call("close_modal")
				_set_player_locked(false)
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				ui.call("set_device_held", device_held)
				_update_view_model_visibility()
			return

	if action_id != "zoom":
		_open_device()


func _play_secret_non_ending() -> void:
	var return_mode: int = mode
	mode = RunMode.ENDING
	ui.call("close_modal")
	_set_player_locked(true)
	device_view_model.hide()
	left_hand_view_model.hide()
	right_hand_view_model.hide()
	cigarette_view_model.hide()
	var pigeon: Node3D = _create_cube_pigeon()
	_trigger_audio("glitch")
	await ui.call("flash_glitch", 0.24)
	await ui.call("show_subtitle", "Из разъёма для наушников выезжает лифт размером с ноготь.", 3.2)
	await ui.call("show_subtitle", "Внутри — голубь в галстуке. Он молча проверяет твой плеер.", 3.4)
	await ui.call("show_subtitle", "Голубь клеит на корпус знак без подписи и уезжает обратно. Это ничего не объясняет.", 4.0)
	game_state.call("mark_secret_non_ending_seen")
	pigeon.queue_free()
	_update_view_model_visibility()
	if return_mode == RunMode.HUB:
		_show_hub()
	else:
		mode = return_mode
		_set_player_locked(false)
		ui.call("set_device_held", device_held)


func _enter_available_inner_world() -> void:
	var episode: String
	var backup: bool = false
	if final_phase_started and next_episode_index < MAIN_EPISODES.size() - 1:
		episode = "backup_%d" % randi_range(1, 3)
		backup = true
	else:
		episode = MAIN_EPISODES[mini(next_episode_index, MAIN_EPISODES.size() - 1)]
	_start_inner_world(episode, false, backup)


func _start_inner_world(episode_id: String, memory_replay: bool, backup: bool) -> void:
	if inner_world != null:
		return
	previous_mode_before_memory = mode
	active_episode_is_backup = backup
	mode = RunMode.INNER_WORLD
	_set_player_locked(true)
	if dialogue_ui != null and bool(dialogue_ui.call("is_active")):
		dialogue_ui.call("end_dialogue")
	inner_world = InnerWorld.new()
	inner_world.call("setup", episode_id, memory_replay, backup)
	root.add_child(inner_world)
	inner_world.completed.connect(_on_inner_world_completed)
	inner_world.exited.connect(_on_inner_world_exited)
	inner_world.secret_flash.connect(_on_inner_secret_flash)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_inner_world_completed(episode_id: String, branch_id: String, secrets: PackedStringArray, memory_replay: bool, backup: bool) -> void:
	inner_world = null
	for secret_id: String in secrets:
		game_state.call("register_secret", secret_id)

	if backup:
		game_state.call("mark_backup_minigame_completed", episode_id)
	else:
		game_state.call("mark_main_episode_completed", episode_id)

	if not memory_replay:
		if not backup:
			run_completed_episodes[episode_id] = true
			run_function_branches[episode_id] = branch_id == "function"
			next_episode_index = mini(MAIN_EPISODES.size(), next_episode_index + 1)
			if episode_id == MAIN_EPISODES[MAIN_EPISODES.size() - 1]:
				story_time += 600.0
		_remove_spark()
		if girl.has_method("on_inner_world_return"):
			girl.call("on_inner_world_return", branch_id)
		_refresh_function_degradation()

	mode = previous_mode_before_memory if memory_replay else RunMode.ROOFTOP
	_set_player_locked(mode != RunMode.ROOFTOP and mode != RunMode.POST_TRUE)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if memory_replay and previous_mode_before_memory == RunMode.HUB:
		_show_hub()
	else:
		ui.call("show_subtitle", "«Ну и долго ты будешь стоять как истукан?»", 3.0)


func _on_inner_world_exited(_episode_id: String, memory_replay: bool) -> void:
	inner_world = null
	mode = previous_mode_before_memory if memory_replay else RunMode.ROOFTOP
	_set_player_locked(mode != RunMode.ROOFTOP and mode != RunMode.POST_TRUE)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if memory_replay and previous_mode_before_memory == RunMode.HUB:
		_show_hub()
	else:
		ui.call("show_subtitle", "«О, вернулся. А я уже решила, что ты сломался.»", 3.0)


func _on_inner_secret_flash(_secret_id: String) -> void:
	if inner_world == null:
		return
	inner_world.hide()
	var tears: Node3D = _create_secret_tears()
	_trigger_audio("glitch")
	await ui.call("flash_glitch", 0.16)
	await get_tree().create_timer(0.72).timeout
	if tears != null and is_instance_valid(tears):
		tears.queue_free()
	if inner_world != null:
		inner_world.show()


func _on_dialogue_choice_committed(choice_id: String, result: Dictionary) -> void:
	dialogue_choice_count += 1
	if choice_id.contains("ideal") or choice_id.contains("protocol") or choice_id.contains("correct"):
		ideal_choice_count += 1
	_refresh_function_degradation()
	var event_id: String = str(result.get("event", ""))
	if not event_id.is_empty():
		_dispatch_delayed_story_event(event_id, result)


func _dispatch_delayed_story_event(event_id: String, data: Dictionary) -> void:
	var delay: float = maxf(0.0, float(data.get("event_delay", 0.0)))
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if mode == RunMode.ROOFTOP:
		_on_girl_story_event(event_id, data)


func _on_dialogue_closed(_target: Node) -> void:
	pass


func _on_girl_state_changed(state: Dictionary) -> void:
	var apathy: float = float(state.get("apathy", 0.0))
	if apathy >= 10.0:
		_update_dawn(-1.0, true)


func _on_girl_story_event(event_id: String, _data: Dictionary = {}) -> void:
	match event_id:
		"request_jump":
			begin_ending("jump", "dialogue")
		"request_leave":
			begin_ending("leave", "dialogue")
		"perfect_resolution":
			if float(girl.get("apathy")) >= 7.0 and ideal_choice_count >= 2:
				_set_player_locked(true)
				ui.call("show_final_choice", "Она ждёт следующую правильную команду.", [
					{"id": "perfect_leave_together", "text": "Пойти вниз вместе."},
					{"id": "perfect_stay", "text": "Остаться на крыше."},
				])
			else:
				ui.call("show_subtitle", "Одна правильная фраза не превращает человека в решённую задачу.", 3.2)
				_start_final_monologue()
		"human_final":
			_start_final_monologue()


func _on_girl_story_event_signal(event_id: String, data: Dictionary) -> void:
	_on_girl_story_event(event_id, data)


func _on_girl_state_changed_signal(state: Dictionary) -> void:
	_on_girl_state_changed(state)


func _camera_looks_at_girl() -> bool:
	if camera == null or girl == null or not girl.visible:
		return false
	var to_girl: Vector3 = girl.global_position + Vector3(0.0, 1.1, 0.0) - camera.global_position
	if to_girl.length_squared() < 0.01:
		return true
	return (-camera.global_transform.basis.z).normalized().dot(to_girl.normalized()) > 0.42


func _can_trigger_absurd_ending() -> bool:
	if run_completed_episodes.size() < MAIN_EPISODES.size():
		return false
	for episode_id: String in MAIN_EPISODES:
		if not bool(run_completed_episodes.get(episode_id, false)):
			return false
		if not bool(run_function_branches.get(episode_id, false)):
			return false
	return float(girl.get("apathy")) >= 8.0 and ideal_choice_count >= 2


func _prepare_environment() -> void:
	if world_environment == null or world_environment.environment == null:
		return
	var environment_copy: Environment = world_environment.environment.duplicate(true) as Environment
	world_environment.environment = environment_copy
	if environment_copy.sky != null:
		var sky_copy: Sky = environment_copy.sky.duplicate(true) as Sky
		environment_copy.sky = sky_copy
		if sky_copy.sky_material is ProceduralSkyMaterial:
			sky_material = (sky_copy.sky_material as ProceduralSkyMaterial).duplicate(true) as ProceduralSkyMaterial
			sky_copy.sky_material = sky_material
	call_deferred("_prepare_skybox_materials")
	_update_dawn(0.0)


func _prepare_skybox_materials() -> void:
	var skybox: Node = root.get_node_or_null("ChozoSkybox")
	if skybox == null:
		return
	skybox_materials.clear()
	_collect_skybox_materials(skybox)
	_update_dawn()


func _collect_skybox_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
				var source: Material = mesh_instance.get_active_material(surface_index)
				if source is BaseMaterial3D:
					var material: BaseMaterial3D = (source as BaseMaterial3D).duplicate() as BaseMaterial3D
					material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					material.cull_mode = BaseMaterial3D.CULL_DISABLED
					mesh_instance.set_surface_override_material(surface_index, material)
					skybox_materials.append(material)
	for child: Node in node.get_children():
		_collect_skybox_materials(child)


func _update_dawn(forced_progress: float = -1.0, function_tint: bool = false) -> void:
	var progress: float = clampf(story_time / maxf(story_duration_seconds, 1.0), 0.0, 1.0)
	if forced_progress >= 0.0:
		progress = forced_progress
	if sky_material != null:
		if absurd_leaks != null:
			var leak_factor: float = clampf(float(absurd_leaks.get_child_count()) / 18.0, 0.0, 1.0)
			var ordinary_top: Color = night_top_color.lerp(dawn_top_color, progress)
			var ordinary_horizon: Color = night_horizon_color.lerp(dawn_horizon_color, progress)
			sky_material.sky_top_color = ordinary_top.lerp(Color(0.24, 0.0, 0.08, 1.0), leak_factor)
			sky_material.sky_horizon_color = ordinary_horizon.lerp(Color(0.9, 0.06, 0.16, 1.0), leak_factor)
		elif function_tint:
			sky_material.sky_top_color = night_top_color.lerp(Color(0.12, 0.12, 0.13, 1.0), progress)
			sky_material.sky_horizon_color = night_horizon_color.lerp(Color(0.34, 0.28, 0.28, 1.0), progress)
		else:
			sky_material.sky_top_color = night_top_color.lerp(dawn_top_color, progress)
			sky_material.sky_horizon_color = night_horizon_color.lerp(dawn_horizon_color, progress)
	if sun_light != null:
		sun_light.light_energy = lerpf(0.38, 1.12, progress)
		sun_light.light_color = Color(0.54, 0.62, 0.9, 1.0).lerp(Color(1.0, 0.66, 0.48, 1.0), progress)
	var skybox_tint: Color = Color(0.10, 0.13, 0.23, 1.0).lerp(Color(0.86, 0.78, 0.72, 1.0), progress)
	if function_tint:
		skybox_tint = skybox_tint.lerp(Color(0.34, 0.34, 0.36, 1.0), 0.55)
	if absurd_leaks != null:
		var skybox_leak_factor: float = clampf(float(absurd_leaks.get_child_count()) / 18.0, 0.0, 1.0)
		skybox_tint = skybox_tint.lerp(Color(0.62, 0.05, 0.12, 1.0), skybox_leak_factor)
	for material: BaseMaterial3D in skybox_materials:
		material.albedo_color = skybox_tint


func _create_prototype_world() -> void:
	_create_door()
	_create_bag_and_view_models()
	_create_random_props()


func _create_door() -> void:
	var door_position: Vector3 = player.global_position + player.global_transform.basis.x.normalized() * 1.7
	var door_outward: Vector3 = -player.global_transform.basis.z.normalized()
	var room_bounds_result: Dictionary = _active_rooftop_room_bounds()
	if not room_bounds_result.is_empty():
		var room_bounds: AABB = room_bounds_result.get("bounds") as AABB
		var room_minimum: Vector3 = room_bounds.position
		var room_maximum: Vector3 = room_bounds.end
		var note: Node3D = root.get_node_or_null("DevNote") as Node3D
		var guide: Vector3 = note.global_position if note != null else player.global_position
		var wall_candidates: Array[Dictionary] = [
			{
				"position": Vector3(room_minimum.x, 0.0, clampf(guide.z, room_minimum.z + 0.8, room_maximum.z - 0.8)),
				"outward": Vector3.LEFT,
			},
			{
				"position": Vector3(room_maximum.x, 0.0, clampf(guide.z, room_minimum.z + 0.8, room_maximum.z - 0.8)),
				"outward": Vector3.RIGHT,
			},
			{
				"position": Vector3(clampf(guide.x, room_minimum.x + 0.8, room_maximum.x - 0.8), 0.0, room_minimum.z),
				"outward": Vector3.FORWARD,
			},
			{
				"position": Vector3(clampf(guide.x, room_minimum.x + 0.8, room_maximum.x - 0.8), 0.0, room_maximum.z),
				"outward": Vector3.BACK,
			},
		]
		var best_wall: Dictionary = wall_candidates[0]
		var best_distance: float = INF
		for candidate: Dictionary in wall_candidates:
			var candidate_position: Vector3 = candidate.get("position") as Vector3
			var distance: float = Vector2(
				candidate_position.x - player.global_position.x,
				candidate_position.z - player.global_position.z
			).length()
			if distance < best_distance:
				best_distance = distance
				best_wall = candidate
		door_outward = best_wall.get("outward") as Vector3
		door_position = (best_wall.get("position") as Vector3) + door_outward * 0.11
	var door_surface: Dictionary = _find_roof_surface(door_position.x, door_position.z)
	if not door_surface.is_empty():
		door_position.y = (door_surface.get("position") as Vector3).y
	door_position.y += 1.05
	door_interactable = _create_interactable_box(
		root,
		root.to_local(door_position),
		Vector3(1.25, 2.1, 0.18),
		Color(0.18, 0.045, 0.04, 1.0),
		"leave_roof",
		"Уйти с крыши"
	)
	door_interactable.name = "PrototypeExitDoor"
	door_interactable.look_at(door_position + door_outward, Vector3.UP)
	var frame_color: Color = Color(0.25, 0.25, 0.27, 1.0)
	for side: float in [-1.0, 1.0]:
		var frame_side: MeshInstance3D = _make_box_mesh(Vector3(0.13, 2.30, 0.24), frame_color)
		frame_side.position = Vector3(side * 0.69, 0.05, 0.02)
		door_interactable.add_child(frame_side)
	var frame_top: MeshInstance3D = _make_box_mesh(Vector3(1.51, 0.15, 0.24), frame_color)
	frame_top.position = Vector3(0.0, 1.16, 0.02)
	door_interactable.add_child(frame_top)
	var handle: MeshInstance3D = _make_box_mesh(Vector3(0.10, 0.10, 0.16), Color(0.58, 0.48, 0.28, 1.0))
	handle.position = Vector3(0.42, 0.0, -0.13)
	door_interactable.add_child(handle)


func _active_rooftop_room_bounds() -> Dictionary:
	var building: Node = root.get_node_or_null("build_001")
	if building == null:
		return {}
	var best_mesh: MeshInstance3D
	var best_area: float = -1.0
	for mesh_name: String in ["polySurface3489", "polySurface3490"]:
		var mesh_instance: MeshInstance3D = building.find_child(mesh_name, true, false) as MeshInstance3D
		if mesh_instance == null or not mesh_instance.visible or mesh_instance.mesh == null:
			continue
		var bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		var area: float = bounds.size.x * bounds.size.z
		if area > best_area:
			best_area = area
			best_mesh = mesh_instance
	if best_mesh == null:
		return {}
	return {"bounds": best_mesh.global_transform * best_mesh.get_aabb()}


func _create_bag_and_view_models() -> void:
	var skin_color: Color = Color(0.58, 0.39, 0.30, 1.0)
	left_hand_view_model = _make_box_mesh(Vector3(0.065, 0.085, 0.18), skin_color)
	left_hand_view_model.name = "LeftCubeHand"
	left_hand_view_model.position = Vector3(0.20, -0.43, -0.78)
	left_hand_view_model.rotation_degrees = Vector3(-18.0, 9.0, -7.0)
	camera.add_child(left_hand_view_model)
	left_hand_view_model.hide()
	right_hand_view_model = _make_box_mesh(Vector3(0.065, 0.085, 0.18), skin_color)
	right_hand_view_model.name = "RightCubeHand"
	right_hand_view_model.position = Vector3(0.42, -0.42, -0.76)
	right_hand_view_model.rotation_degrees = Vector3(-18.0, -9.0, 7.0)
	camera.add_child(right_hand_view_model)
	right_hand_view_model.hide()

	bag_interactable = _create_interactable_box(
		camera,
		Vector3(0.57, -0.57, -0.86),
		Vector3(0.32, 0.22, 0.12),
		Color(0.12, 0.09, 0.075, 1.0),
		"open_bag",
		"Открыть сумку"
	)
	bag_interactable.name = "ShoulderBag"
	bag_interactable.collision_layer = 0
	bag_interactable.monitorable = false
	bag_interactable.rotation_degrees = Vector3(-8.0, -12.0, 4.0)

	device_view_model = _make_box_mesh(Vector3(0.16, 0.25, 0.045), Color(0.035, 0.055, 0.055, 1.0))
	device_view_model.name = "PlayerViewModel"
	device_view_model.position = Vector3(0.32, -0.34, -0.80)
	device_view_model.rotation_degrees = Vector3(-18.0, -12.0, 2.0)
	camera.add_child(device_view_model)
	device_view_model.hide()

	cigarette_view_model = _make_box_mesh(Vector3(0.018, 0.018, 0.20), Color(0.82, 0.78, 0.67, 1.0))
	cigarette_view_model.name = "CigaretteViewModel"
	cigarette_view_model.position = Vector3(0.41, -0.38, -0.79)
	cigarette_view_model.rotation_degrees = Vector3(78.0, 4.0, -16.0)
	camera.add_child(cigarette_view_model)
	cigarette_view_model.hide()
	_update_view_model_visibility()


func _update_view_model_visibility() -> void:
	if device_view_model == null or cigarette_view_model == null:
		return
	var showing_device: bool = device_held and mode != RunMode.HUB
	var showing_cigarette: bool = held_item == "cigarette" and not showing_device
	device_view_model.visible = showing_device
	cigarette_view_model.visible = showing_cigarette
	if left_hand_view_model != null:
		left_hand_view_model.visible = showing_device
	if right_hand_view_model != null:
		right_hand_view_model.visible = showing_device or showing_cigarette


func _hide_view_models() -> void:
	for view_model: MeshInstance3D in [left_hand_view_model, right_hand_view_model, device_view_model, cigarette_view_model]:
		if view_model != null:
			view_model.hide()


func _create_random_props() -> void:
	generated_props = Node3D.new()
	generated_props.name = "RandomRooftopProps"
	root.add_child(generated_props)
	var offsets: Array[Vector2] = [
		Vector2(-5.5, -3.8), Vector2(5.6, -4.2), Vector2(-6.8, 3.4),
		Vector2(7.1, 2.8), Vector2(-3.4, 6.1), Vector2(4.2, 6.5),
		Vector2(-8.0, -0.8), Vector2(8.3, -0.4), Vector2(1.8, -6.8),
	]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(game_state.get("run_count")) * 7919 + 37
	offsets.shuffle()
	var placed_count: int = 0
	for offset: Vector2 in offsets:
		if placed_count >= random_prop_count:
			break
		var position: Vector3 = player.global_position + Vector3(offset.x, 0.0, offset.y)
		var surface: Dictionary = _find_roof_surface(position.x, position.z)
		if surface.is_empty():
			continue
		position.y = (surface.get("position") as Vector3).y + 0.015
		_create_rooftop_prop(position, placed_count, rng)
		placed_count += 1


func _create_rooftop_prop(surface_position: Vector3, index: int, rng: RandomNumberGenerator) -> void:
	var scale_factor: float = rng.randf_range(0.88, 1.12)
	var body: StaticBody3D
	match index % 4:
		0:
			var vent_size: Vector3 = Vector3(0.66, 0.34, 0.54) * scale_factor
			body = _create_static_box(
				generated_props,
				generated_props.to_local(surface_position + Vector3.UP * vent_size.y * 0.5),
				vent_size,
				Color(0.24, 0.29, 0.28, 1.0),
				"Vent_%02d" % index
			)
			var vent_cap: MeshInstance3D = _make_box_mesh(Vector3(0.52, 0.08, 0.42) * scale_factor, Color(0.35, 0.39, 0.37, 1.0))
			vent_cap.position.y = vent_size.y * 0.5 + 0.04 * scale_factor
			body.add_child(vent_cap)
			for slat_index: int in range(3):
				var slat: MeshInstance3D = _make_box_mesh(Vector3(0.42, 0.035, 0.035) * scale_factor, Color(0.10, 0.13, 0.13, 1.0))
				slat.position = Vector3(0.0, -0.07 + float(slat_index) * 0.09, -vent_size.z * 0.52)
				body.add_child(slat)
		1:
			var crate_size: Vector3 = Vector3(0.58, 0.48, 0.58) * scale_factor
			body = _create_static_box(
				generated_props,
				generated_props.to_local(surface_position + Vector3.UP * crate_size.y * 0.5),
				crate_size,
				Color(0.34, 0.23, 0.14, 1.0),
				"Crate_%02d" % index
			)
			for side: float in [-1.0, 1.0]:
				var band: MeshInstance3D = _make_box_mesh(Vector3(0.07, crate_size.y + 0.025, crate_size.z + 0.025), Color(0.16, 0.11, 0.08, 1.0))
				band.position.x = side * crate_size.x * 0.30
				body.add_child(band)
		2:
			var duct_size: Vector3 = Vector3(0.78, 0.24, 0.43) * scale_factor
			body = _create_static_box(
				generated_props,
				generated_props.to_local(surface_position + Vector3.UP * duct_size.y * 0.5),
				duct_size,
				Color(0.29, 0.31, 0.33, 1.0),
				"Duct_%02d" % index
			)
			var neck: MeshInstance3D = _make_box_mesh(Vector3(0.25, 0.24, 0.25) * scale_factor, Color(0.38, 0.40, 0.41, 1.0))
			neck.position = Vector3(duct_size.x * 0.22, duct_size.y * 0.5 + 0.12 * scale_factor, 0.0)
			body.add_child(neck)
		3:
			var antenna_base: Vector3 = Vector3(0.42, 0.18, 0.42) * scale_factor
			body = _create_static_box(
				generated_props,
				generated_props.to_local(surface_position + Vector3.UP * antenna_base.y * 0.5),
				antenna_base,
				Color(0.25, 0.23, 0.22, 1.0),
				"Antenna_%02d" % index
			)
			var pole: MeshInstance3D = _make_box_mesh(Vector3(0.045, 0.92, 0.045) * scale_factor, Color(0.39, 0.39, 0.40, 1.0))
			pole.position.y = antenna_base.y * 0.5 + 0.46 * scale_factor
			body.add_child(pole)
			var crossbar: MeshInstance3D = _make_box_mesh(Vector3(0.48, 0.045, 0.045) * scale_factor, Color(0.39, 0.39, 0.40, 1.0))
			crossbar.position.y = antenna_base.y * 0.5 + 0.78 * scale_factor
			body.add_child(crossbar)


func _find_roof_surface(world_x: float, world_z: float) -> Dictionary:
	var ray_from: Vector3 = Vector3(world_x, player.global_position.y + 8.0, world_z)
	var ray_to: Vector3 = Vector3(world_x, player.global_position.y - 8.0, world_z)
	var excluded: Array[RID] = [player.get_rid(), girl.get_rid()]
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1, excluded)
	query.collide_with_areas = false
	var hit: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var normal: Vector3 = hit.get("normal", Vector3.ZERO) as Vector3
	var position: Vector3 = hit.get("position", Vector3.ZERO) as Vector3
	var reference_y: float = float(girl.get("roof_floor_y"))
	var maximum_height_difference: float = 0.55 if reference_y > 0.0 else 4.0
	if reference_y <= 0.0:
		reference_y = player.global_position.y
	if normal.y < 0.60 or absf(position.y - reference_y) > maximum_height_difference:
		return {}
	return hit


func _prepare_hub_world() -> void:
	if hub_world == null:
		hub_world = Node3D.new()
		hub_world.name = "CubeStreetHub"
		hub_world.position = Vector3(260.0, 0.0, 260.0)
		root.add_child(hub_world)
		_create_static_box(hub_world, Vector3(0.0, -0.25, 0.0), Vector3(30.0, 0.5, 22.0), Color(0.055, 0.06, 0.07, 1.0), "Street")
		_create_static_box(hub_world, Vector3(0.0, 5.0, -6.0), Vector3(19.0, 10.0, 0.8), Color(0.11, 0.105, 0.12, 1.0), "HouseFacade")
		_create_static_box(hub_world, Vector3(0.0, 0.16, -4.4), Vector3(22.0, 0.32, 2.4), Color(0.24, 0.23, 0.22, 1.0), "Pavement")
		var hub_door: MeshInstance3D = _make_box_mesh(Vector3(1.35, 2.4, 0.12), Color(0.16, 0.035, 0.035, 1.0))
		hub_door.position = Vector3(0.0, 1.35, -5.54)
		hub_world.add_child(hub_door)
		for row: int in range(2):
			for column: int in range(5):
				var lit: bool = (row + column) % 3 == 0
				var window_color: Color = Color(0.70, 0.42, 0.20, 1.0) if lit else Color(0.035, 0.06, 0.09, 1.0)
				var window: MeshInstance3D = _make_box_mesh(Vector3(1.45, 1.15, 0.10), window_color)
				window.position = Vector3(-6.6 + float(column) * 3.3, 3.6 + float(row) * 2.5, -5.55)
				if lit:
					var window_material: StandardMaterial3D = window.material_override as StandardMaterial3D
					window_material.emission_enabled = true
					window_material.emission = window_color
					window_material.emission_energy_multiplier = 1.15
				hub_world.add_child(window)
		var lamp_post: MeshInstance3D = _make_box_mesh(Vector3(0.14, 4.4, 0.14), Color(0.10, 0.11, 0.12, 1.0))
		lamp_post.position = Vector3(5.4, 2.2, 2.0)
		hub_world.add_child(lamp_post)
		var lamp: MeshInstance3D = _make_box_mesh(Vector3(0.55, 0.28, 0.55), Color(0.95, 0.58, 0.30, 1.0))
		lamp.position = Vector3(5.4, 4.35, 2.0)
		var lamp_material: StandardMaterial3D = lamp.material_override as StandardMaterial3D
		lamp_material.emission_enabled = true
		lamp_material.emission = Color(0.95, 0.48, 0.20, 1.0)
		lamp_material.emission_energy_multiplier = 2.2
		hub_world.add_child(lamp)

	girl.hide()
	player.global_position = hub_world.global_position + Vector3(0.0, 0.04, 5.5)
	player.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	held_item = "cigarette"
	cigarette_lit = true
	cigarette_time_left = 999.0
	_update_view_model_visibility()
	_update_dawn(1.0)


func _spawn_pink_spark() -> void:
	if spark_interactable != null:
		return
	spark_interactable = _create_interactable_box(
		girl,
		Vector3(0.0, 1.78, 0.0),
		Vector3(0.18, 0.18, 0.18),
		Color(1.0, 0.05, 0.72, 1.0),
		"pink_spark",
		"Коснуться розовой искры"
	)
	spark_interactable.name = "PinkSpark"
	var material: StandardMaterial3D = (spark_interactable.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission = Color(1.0, 0.02, 0.62, 1.0)
	material.emission_energy_multiplier = 4.0
	var tween: Tween = spark_interactable.create_tween().set_loops()
	tween.tween_property(spark_interactable, "position:y", 1.92, 0.65).set_trans(Tween.TRANS_SINE)
	tween.tween_property(spark_interactable, "position:y", 1.72, 0.65).set_trans(Tween.TRANS_SINE)


func _remove_spark() -> void:
	if spark_interactable != null and is_instance_valid(spark_interactable):
		spark_interactable.queue_free()
	spark_interactable = null


func _create_cigarette_butt(world_position: Vector3) -> void:
	var butt: Area3D = PrototypeGaze.new()
	butt.name = "SmoulderingCigarette"
	butt.call("configure", "Тлеющая недокуренная сигарета")
	root.add_child(butt)
	butt.global_position = world_position + Vector3(0.0, 0.03, 0.0)
	var mesh: MeshInstance3D = _make_box_mesh(Vector3(0.035, 0.035, 0.34), Color(0.82, 0.72, 0.58, 1.0))
	butt.add_child(mesh)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.18, 0.10, 0.42)
	collision.shape = shape
	butt.add_child(collision)


func _refresh_function_degradation() -> void:
	var function_count: int = 0
	for value: Variant in run_function_branches.values():
		if bool(value):
			function_count += 1
	if function_count >= 2 and ideal_choice_count >= 2 and float(girl.get("apathy")) >= 5.0:
		_spawn_absurd_leaks(6 if function_count == 2 else 12)


func _spawn_absurd_leaks(target_count: int = 18) -> void:
	if absurd_leaks == null:
		absurd_leaks = Node3D.new()
		absurd_leaks.name = "Leaking2DGeometry"
		root.add_child(absurd_leaks)
	var start_index: int = absurd_leaks.get_child_count()
	for index: int in range(start_index, target_count):
		var size: Vector3 = Vector3(randf_range(0.15, 0.8), randf_range(0.15, 1.5), 0.08)
		var mesh: MeshInstance3D = _make_box_mesh(size, Color(1.0, randf_range(0.0, 0.45), randf_range(0.45, 0.95), 1.0))
		mesh.position = girl.global_position + Vector3(randf_range(-7.0, 7.0), randf_range(0.3, 5.0), randf_range(-5.0, 5.0))
		absurd_leaks.add_child(mesh)
	_update_dawn()


func _create_falling_girl_copies() -> void:
	if absurd_leaks == null:
		return
	for index: int in range(2):
		var copy_root: Node3D = Node3D.new()
		copy_root.position = girl.global_position + Vector3(-2.0 - float(index) * 1.4, 1.0, -1.5)
		absurd_leaks.add_child(copy_root)
		var body: MeshInstance3D = _make_box_mesh(Vector3(0.42, 1.15, 0.28), Color(0.08, 0.01, 0.06, 1.0))
		copy_root.add_child(body)
		var start_position: Vector3 = copy_root.position
		var tween: Tween = copy_root.create_tween().set_loops()
		tween.tween_property(copy_root, "position", Vector3(start_position.x, -12.0, start_position.z), 1.2 + float(index) * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(copy_root.set.bind("position", start_position))


func _create_cube_pigeon() -> Node3D:
	var pigeon: Node3D = Node3D.new()
	pigeon.name = "DefinitelyNotForeshadowing"
	camera.add_child(pigeon)
	pigeon.position = Vector3(0.0, -0.05, -1.45)
	pigeon.add_child(_make_box_mesh(Vector3(0.34, 0.30, 0.46), Color(0.32, 0.38, 0.44, 1.0)))
	var head: MeshInstance3D = _make_box_mesh(Vector3(0.24, 0.23, 0.25), Color(0.39, 0.45, 0.51, 1.0))
	head.position = Vector3(0.0, 0.24, -0.16)
	pigeon.add_child(head)
	var left_wing: MeshInstance3D = _make_box_mesh(Vector3(0.20, 0.08, 0.36), Color(0.23, 0.28, 0.34, 1.0))
	left_wing.position = Vector3(-0.24, 0.0, 0.02)
	pigeon.add_child(left_wing)
	var right_wing: MeshInstance3D = _make_box_mesh(Vector3(0.20, 0.08, 0.36), Color(0.23, 0.28, 0.34, 1.0))
	right_wing.position = Vector3(0.24, 0.0, 0.02)
	pigeon.add_child(right_wing)
	var beak: MeshInstance3D = _make_box_mesh(Vector3(0.10, 0.07, 0.12), Color(0.86, 0.58, 0.16, 1.0))
	beak.position = Vector3(0.0, 0.23, -0.32)
	pigeon.add_child(beak)
	var tie: MeshInstance3D = _make_box_mesh(Vector3(0.07, 0.22, 0.04), Color(0.42, 0.02, 0.05, 1.0))
	tie.position = Vector3(0.0, 0.03, -0.245)
	pigeon.add_child(tie)
	return pigeon


func _create_secret_tears() -> Node3D:
	var tears: Node3D = Node3D.new()
	tears.name = "UnlabelledTears"
	girl.add_child(tears)
	tears.position = Vector3(0.0, 1.34, 0.24)
	for side: float in [-1.0, 1.0]:
		var tear: MeshInstance3D = _make_box_mesh(Vector3(0.025, 0.16, 0.018), Color(0.45, 0.76, 1.0, 1.0))
		tear.position = Vector3(side * 0.075, -0.06, 0.0)
		var material: StandardMaterial3D = tear.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color(0.28, 0.62, 1.0, 1.0)
		material.emission_energy_multiplier = 2.4
		tears.add_child(tear)
	return tears


func _create_interactable_box(parent: Node, local_position: Vector3, size: Vector3, color: Color, action_id: String, prompt: String) -> Area3D:
	var area: Area3D = PrototypeInteractable.new()
	area.call("configure", action_id, prompt, self)
	parent.add_child(area)
	area.position = local_position
	var mesh: MeshInstance3D = _make_box_mesh(size, color)
	area.add_child(mesh)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	area.add_child(collision)
	return area


func _create_static_box(parent: Node, local_position: Vector3, size: Vector3, color: Color, node_name: String) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	parent.add_child(body)
	body.position = local_position
	body.add_child(_make_box_mesh(size, color))
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body


func _make_box_mesh(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	mesh_instance.material_override = material
	return mesh_instance


func _set_player_locked(locked: bool, allow_look: bool = false) -> void:
	if player != null and player.has_method("set_external_control_locked"):
		player.call("set_external_control_locked", locked, allow_look)
	if locked:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not bool(ui.call("is_modal_open")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _trigger_audio(kind: String) -> void:
	if audio != null and audio.has_method("trigger"):
		audio.call("trigger", kind)
