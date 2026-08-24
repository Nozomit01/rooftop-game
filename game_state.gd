extends Node

var endings_seen: Dictionary = {
	"jump": false,
	"leave": false,
	"perfect": false,
	"absurd": false,
	"true": false,
}

var world_flags: Dictionary = {}
var rare_lines_heard: Dictionary = {}


func has_seen_ending(ending_id: String) -> bool:
	return bool(endings_seen.get(ending_id, false))


func mark_ending_seen(ending_id: String) -> void:
	endings_seen[ending_id] = true


func get_seen_ending_count() -> int:
	var count: int = 0
	for value: Variant in endings_seen.values():
		if bool(value):
			count += 1
	return count


func set_world_flag(flag_name: String, value: Variant = true) -> void:
	world_flags[flag_name] = value


func get_world_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return world_flags.get(flag_name, default_value)


func mark_rare_line(line_id: String) -> void:
	rare_lines_heard[line_id] = true


func has_heard_rare_line(line_id: String) -> bool:
	return bool(rare_lines_heard.get(line_id, false))


func get_rare_line_count() -> int:
	var count: int = 0
	for value: Variant in rare_lines_heard.values():
		if bool(value):
			count += 1
	return count
