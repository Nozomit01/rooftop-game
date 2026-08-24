extends SceneTree

var failures: PackedStringArray = PackedStringArray()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var state_script: Script = load("res://game_state.gd") as Script
	var state: Node = root.get_node_or_null("GameState")
	if state == null:
		state = state_script.new()
		state.name = "GameState"
		root.add_child(state)
		await process_frame
	state.call("reset_all_progress")
	state.set("first_launch_seen", true)
	state.call("save_game")

	var packed_scene: PackedScene = load("res://rooftop.tscn") as PackedScene
	var scene: Node = packed_scene.instantiate()
	root.add_child(scene)
	current_scene = scene
	for _index: int in range(12):
		await process_frame

	var director: Node = scene.get_node_or_null("PrototypeDirector")
	_check(director != null, "PrototypeDirector не создан")
	if director == null:
		_finish()
		return

	var player: Node = scene.get_node_or_null("player")
	var girl: Node = scene.get_node_or_null("Girl")
	var prototype_ui: Node = scene.get_node_or_null("PrototypeUI")
	_check(player != null, "player не найден")
	_check(girl != null, "Girl не найдена")
	_check(prototype_ui != null, "PrototypeUI не создан")

	director.call("_open_bag")
	await process_frame
	_check(bool(prototype_ui.call("is_modal_open")), "сумка не открыла модальный интерфейс")
	director.call("_on_bag_action", "cigarettes")
	director.call("_on_bag_action", "lighter")
	_check(bool(director.get("cigarette_lit")), "сигарета не зажглась")
	director.call("_on_bag_action", "close")

	director.call("_spawn_pink_spark")
	_check(director.get("spark_interactable") != null, "розовая искра не создана")
	director.call("_start_inner_world", "mirror_walk", false, false)
	for _index: int in range(4):
		await process_frame
	var inner: Node = director.get("inner_world") as Node
	_check(inner != null, "2D-эпизод не запустился")
	if inner != null:
		inner.call("_finish_level", "function")
		for _index: int in range(4):
			await process_frame
	_check(bool((director.get("run_completed_episodes") as Dictionary).get("mirror_walk", false)), "завершённый эпизод не записан в текущий заход")

	director.call("_start_inner_world", "backup_1", false, true)
	for _index: int in range(4):
		await process_frame
	inner = director.get("inner_world") as Node
	_check(inner != null, "запасная мини-игра не запустилась")
	if inner != null:
		inner.call("_finish_level", "human")
		for _index: int in range(4):
			await process_frame
	_check(bool((state.get("backup_minigames_completed") as Dictionary).get("backup_1", false)), "запасная мини-игра не сохранилась")

	var initial_state: Dictionary = girl.call("get_dialogue_debug_state") as Dictionary
	girl.call("select_dialogue_choice", "intro_alone", player)
	var changed_state: Dictionary = girl.call("get_dialogue_debug_state") as Dictionary
	_check(float(changed_state.get("anxiety", 0.0)) > float(initial_state.get("anxiety", 0.0)), "выбор диалога не изменил тревогу")

	state.call("mark_ending_seen", "jump")
	state.call("mark_ending_seen", "leave")
	state.call("mark_ending_seen", "perfect")
	state.call("mark_ending_seen", "absurd")
	_check(bool(state.call("is_true_ending_available")), "True Ending не открылся после четырёх наклеек")
	state.call("mark_rare_line", "first_meeting_quiet", "smoke test")
	state.call("register_secret", "secret_one")
	state.call("register_secret", "secret_two")
	state.call("register_secret", "secret_three")
	_check(bool(state.call("is_secret_non_ending_available")), "секретный не-финал не разблокировался")
	var tracks: PackedStringArray = state.call("get_unlocked_track_ids") as PackedStringArray
	_check(tracks.has("untitled_service"), "служебный трек не открылся после обычных финалов")
	_check(str(state.call("get_memory_details")).contains("smoke test"), "контекст редкой реплики не появился в воспоминаниях")
	state.call("mark_secret_non_ending_seen")
	tracks = state.call("get_unlocked_track_ids") as PackedStringArray
	_check(tracks.has("pigeon_administrator"), "секретный трек не сохранился")
	director.call("_show_hub")
	await process_frame
	_check(int(director.get("mode")) == 5, "хаб не активировался")
	_check(director.get("hub_world") != null, "кубический уличный хаб не создан")
	director.call("_on_hub_action", "device")
	await process_frame
	_check(bool(prototype_ui.call("is_modal_open")), "плеер не открылся из хаба")
	director.call("_show_hub")

	state.call("mark_true_ending_seen")
	_check(bool(state.call("is_post_true")), "пост-True-состояние не сохранилось")
	var reloaded_state: Node = state_script.new()
	reloaded_state.call("_load_game")
	_check(bool(reloaded_state.call("has_seen_ending", "true")), "сохранение не загрузило True Ending")
	_check(int(reloaded_state.get("run_count")) >= 1, "сохранение не загрузило счётчик заходов")
	reloaded_state.free()

	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("PROTOTYPE_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error("PROTOTYPE_SMOKE_FAIL: %s" % failure)
	quit(1)
