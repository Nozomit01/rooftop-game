extends Node

signal progress_changed

const SAVE_VERSION: int = 1
const SAVE_PATH: String = "user://roof_save.json"
const TEMP_SAVE_PATH: String = "user://roof_save.tmp"
const NORMAL_ENDINGS: Array[String] = [
	"jump",
	"leave",
	"perfect",
	"absurd",
]
const TRACK_ORDER: Array[String] = [
	"wind_on_concrete",
	"six_fourteen",
	"lift_did_not_arrive",
	"untitled_service",
	"pigeon_administrator",
]

var first_launch_seen: bool = false
var endings_seen: Dictionary = {
	"jump": false,
	"leave": false,
	"perfect": false,
	"absurd": false,
	"true": false,
}
var world_flags: Dictionary = {}
var rare_lines_heard: Dictionary = {}
var rare_line_contexts: Dictionary = {}
var memories_unlocked: Dictionary = {}
var main_episodes_completed: Dictionary = {}
var backup_minigames_completed: Dictionary = {}
var secrets_found: Dictionary = {}
var tracks_unlocked: Dictionary = {
	"wind_on_concrete": true,
}
var run_count: int = 0
var save_warning_shown: bool = false


func _ready() -> void:
	_load_game()


func has_seen_ending(ending_id: String) -> bool:
	return bool(endings_seen.get(ending_id, false))


func mark_ending_seen(ending_id: String) -> void:
	if not endings_seen.has(ending_id):
		endings_seen[ending_id] = false
	if bool(endings_seen[ending_id]):
		return
	endings_seen[ending_id] = true
	if ending_id != "true":
		memories_unlocked["ending_%s" % ending_id] = true
	match ending_id:
		"jump":
			tracks_unlocked["six_fourteen"] = true
		"leave":
			tracks_unlocked["lift_did_not_arrive"] = true
		"absurd":
			tracks_unlocked["untitled_service"] = true
	if get_seen_ending_count() >= NORMAL_ENDINGS.size():
		world_flags["true_ending_available"] = true
		tracks_unlocked["untitled_service"] = true
	_save_and_signal()


func get_seen_ending_count() -> int:
	var count: int = 0
	for ending_id: String in NORMAL_ENDINGS:
		if bool(endings_seen.get(ending_id, false)):
			count += 1
	return count


func get_all_seen_ending_count() -> int:
	var count: int = get_seen_ending_count()
	if has_seen_ending("true"):
		count += 1
	return count


func get_sticker_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for ending_id: String in NORMAL_ENDINGS:
		if has_seen_ending(ending_id):
			result.append(ending_id)
	return result


func is_true_ending_available() -> bool:
	return bool(world_flags.get("true_ending_available", false)) or get_seen_ending_count() >= NORMAL_ENDINGS.size()


func is_post_true() -> bool:
	return bool(world_flags.get("post_true", false))


func is_secret_non_ending_available() -> bool:
	return (
		get_seen_ending_count() >= NORMAL_ENDINGS.size()
		and _count_true_values(secrets_found) >= 3
		and has_heard_rare_line("first_meeting_quiet")
	)


func has_seen_secret_non_ending() -> bool:
	return bool(world_flags.get("secret_non_ending_seen", false))


func mark_secret_non_ending_seen() -> void:
	world_flags["secret_non_ending_seen"] = true
	memories_unlocked["non_ending_six"] = true
	tracks_unlocked["pigeon_administrator"] = true
	_save_and_signal()


func mark_true_ending_seen() -> void:
	endings_seen["true"] = true
	world_flags["post_true"] = true
	memories_unlocked["truth"] = true
	_save_and_signal()


func set_first_launch_seen() -> void:
	if first_launch_seen:
		return
	first_launch_seen = true
	_save_and_signal()


func begin_new_run() -> void:
	run_count += 1
	_save_and_signal()


func set_world_flag(flag_name: String, value: Variant = true) -> void:
	world_flags[flag_name] = value
	_save_and_signal()


func get_world_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return world_flags.get(flag_name, default_value)


func mark_rare_line(line_id: String, context: String = "") -> void:
	var changed: bool = not bool(rare_lines_heard.get(line_id, false))
	rare_lines_heard[line_id] = true
	if not context.is_empty():
		rare_line_contexts[line_id] = context
	if changed:
		memories_unlocked["line_%s" % line_id] = true
		_save_and_signal()


func has_heard_rare_line(line_id: String) -> bool:
	return bool(rare_lines_heard.get(line_id, false))


func get_rare_line_count() -> int:
	return _count_true_values(rare_lines_heard)


func mark_main_episode_completed(episode_id: String) -> void:
	main_episodes_completed[episode_id] = true
	memories_unlocked["episode_%s" % episode_id] = true
	_save_and_signal()


func has_completed_main_episode(episode_id: String) -> bool:
	return bool(main_episodes_completed.get(episode_id, false))


func mark_backup_minigame_completed(minigame_id: String) -> void:
	backup_minigames_completed[minigame_id] = true
	memories_unlocked["backup_%s" % minigame_id] = true
	_save_and_signal()


func register_secret(secret_id: String) -> void:
	if bool(secrets_found.get(secret_id, false)):
		return
	secrets_found[secret_id] = true
	memories_unlocked["secret_%s" % secret_id] = true
	_save_and_signal()


func unlock_track(track_id: String) -> void:
	if bool(tracks_unlocked.get(track_id, false)):
		return
	tracks_unlocked[track_id] = true
	_save_and_signal()


func get_memory_summary() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("НАКЛЕЙКИ: %d / 4" % get_seen_ending_count())
	lines.append("РЕДКИЕ ФРАГМЕНТЫ: %d" % get_rare_line_count())
	lines.append("ВНУТРЕННИЕ ЭПИЗОДЫ: %d" % _count_true_values(main_episodes_completed))
	lines.append("ЗАПАСНЫЕ ИГРЫ: %d" % _count_true_values(backup_minigames_completed))
	lines.append("СЕКРЕТЫ: %d" % _count_true_values(secrets_found))
	lines.append("ТРЕКИ: %d" % _count_true_values(tracks_unlocked))
	if is_true_ending_available() and not has_seen_ending("true"):
		lines.append("\nНа корпусе больше нет свободного места для обычных наклеек.")
	if is_post_true():
		lines.append("\nЗапись без названия: крыша была пустой.")
	if has_seen_secret_non_ending():
		lines.append("\nНАКЛЕЙКА БЕЗ ПОДПИСИ: 1")
	return "\n".join(lines)


func get_memory_details() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for key: Variant in rare_lines_heard.keys():
		if not bool(rare_lines_heard[key]):
			continue
		var line_id: String = str(key)
		var context: String = str(rare_line_contexts.get(line_id, "Контекст ускользает, но интонация осталась."))
		lines.append("• %s" % context)
	if lines.is_empty():
		lines.append("• ??? — редкий фрагмент разговора пока не восстановлен.")
	if _count_true_values(secrets_found) > 0:
		lines.append("• Внутренний мир на миг сломался: настоящее лицо, слёзы, взгляд мимо.")
	if has_seen_secret_non_ending():
		lines.append("• Голубь в галстуке проверил плеер. Возможно, это тоже воспоминание.")
	return "\n".join(lines)


func get_memory_episode_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for key: Variant in main_episodes_completed.keys():
		if bool(main_episodes_completed[key]):
			result.append(str(key))
	for key: Variant in backup_minigames_completed.keys():
		if bool(backup_minigames_completed[key]):
			result.append(str(key))
	result.sort()
	return result


func get_unlocked_track_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for track_id: String in TRACK_ORDER:
		if bool(tracks_unlocked.get(track_id, false)):
			result.append(track_id)
	if result.is_empty():
		result.append("wind_on_concrete")
	return result


func save_game() -> bool:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"first_launch_seen": first_launch_seen,
		"endings_seen": endings_seen,
		"world_flags": world_flags,
		"rare_lines_heard": rare_lines_heard,
		"rare_line_contexts": rare_line_contexts,
		"memories_unlocked": memories_unlocked,
		"main_episodes_completed": main_episodes_completed,
		"backup_minigames_completed": backup_minigames_completed,
		"secrets_found": secrets_found,
		"tracks_unlocked": tracks_unlocked,
		"run_count": run_count,
	}

	var file: FileAccess = FileAccess.open(TEMP_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_show_save_warning_once("Не удалось открыть временный файл сохранения.")
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.flush()
	file.close()

	var absolute_temp: String = ProjectSettings.globalize_path(TEMP_SAVE_PATH)
	var absolute_save: String = ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(absolute_save)
	var rename_error: Error = DirAccess.rename_absolute(absolute_temp, absolute_save)
	if rename_error != OK:
		_show_save_warning_once("Не удалось завершить запись сохранения: %s" % error_string(rename_error))
		return false
	return true


func reset_all_progress() -> void:
	first_launch_seen = false
	endings_seen = {
		"jump": false,
		"leave": false,
		"perfect": false,
		"absurd": false,
		"true": false,
	}
	world_flags.clear()
	rare_lines_heard.clear()
	rare_line_contexts.clear()
	memories_unlocked.clear()
	main_episodes_completed.clear()
	backup_minigames_completed.clear()
	secrets_found.clear()
	tracks_unlocked = {"wind_on_concrete": true}
	run_count = 0
	save_game()
	progress_changed.emit()


func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_show_save_warning_once("Сохранение существует, но открыть его не удалось.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		_show_save_warning_once("Сохранение повреждено. Начат новый прогресс.")
		return

	var data: Dictionary = parsed as Dictionary
	first_launch_seen = bool(data.get("first_launch_seen", false))
	_merge_dictionary(endings_seen, data.get("endings_seen", {}))
	world_flags = _dictionary_from(data.get("world_flags", {}))
	rare_lines_heard = _dictionary_from(data.get("rare_lines_heard", {}))
	rare_line_contexts = _dictionary_from(data.get("rare_line_contexts", {}))
	memories_unlocked = _dictionary_from(data.get("memories_unlocked", {}))
	main_episodes_completed = _dictionary_from(data.get("main_episodes_completed", {}))
	backup_minigames_completed = _dictionary_from(data.get("backup_minigames_completed", {}))
	secrets_found = _dictionary_from(data.get("secrets_found", {}))
	_merge_dictionary(tracks_unlocked, data.get("tracks_unlocked", {}))
	run_count = maxi(0, int(data.get("run_count", 0)))
	if has_seen_ending("jump"):
		tracks_unlocked["six_fourteen"] = true
	if has_seen_ending("leave"):
		tracks_unlocked["lift_did_not_arrive"] = true
	if get_seen_ending_count() >= NORMAL_ENDINGS.size():
		world_flags["true_ending_available"] = true
		tracks_unlocked["untitled_service"] = true
	if has_seen_secret_non_ending():
		tracks_unlocked["pigeon_administrator"] = true


func _dictionary_from(value: Variant) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}


func _merge_dictionary(destination: Dictionary, value: Variant) -> void:
	if not (value is Dictionary):
		return
	var source: Dictionary = value as Dictionary
	for key: Variant in source.keys():
		destination[key] = source[key]


func _count_true_values(source: Dictionary) -> int:
	var count: int = 0
	for value: Variant in source.values():
		if bool(value):
			count += 1
	return count


func _save_and_signal() -> void:
	save_game()
	progress_changed.emit()


func _show_save_warning_once(message: String) -> void:
	if save_warning_shown:
		return
	save_warning_shown = true
	push_warning(message)
