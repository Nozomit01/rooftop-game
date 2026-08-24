extends Control

signal choice_committed(choice_id: String, result: Dictionary)
signal dialogue_closed(target: Node)

@export var choice_width: float = 360.0
@export var choice_offset: Vector2 = Vector2(70.0, -70.0)
@export var minimum_response_time: float = 2.8
@export var maximum_response_time: float = 7.0
@export var max_dialogue_distance: float = 4.5
@export var silence_choice_timeout: float = 14.0

@export_category("Developer")
@export var dev_mode_enabled: bool = false

var player: CharacterBody3D = null
var current_target: Node3D = null
var dialogue_active: bool = false
var response_token: int = 0
var response_active: bool = false
var close_after_response: bool = false

var choice_box: VBoxContainer
var choice_buttons: Array[Button] = []
var speech_panel: PanelContainer
var speech_label: Label
var dev_toggle_button: Button
var dev_state_panel: PanelContainer
var dev_state_label: Label
var silence_time_left: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	hide()


func setup(player_node: CharacterBody3D) -> void:
	player = player_node


func _build_ui() -> void:
	choice_box = VBoxContainer.new()
	choice_box.name = "ChoiceBox"
	choice_box.custom_minimum_size = Vector2(choice_width, 0.0)
	choice_box.add_theme_constant_override("separation", 8)
	choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(choice_box)

	dev_toggle_button = Button.new()
	dev_toggle_button.name = "DevToggle"
	dev_toggle_button.text = "DEV: ON" if dev_mode_enabled else "DEV: OFF"
	dev_toggle_button.position = Vector2(18.0, 18.0)
	dev_toggle_button.custom_minimum_size = Vector2(122.0, 46.0)
	dev_toggle_button.add_theme_font_size_override("font_size", 18)
	dev_toggle_button.mouse_filter = Control.MOUSE_FILTER_STOP
	dev_toggle_button.pressed.connect(_toggle_dev_mode)
	add_child(dev_toggle_button)

	dev_state_panel = PanelContainer.new()
	dev_state_panel.name = "DevStatePanel"
	dev_state_panel.position = Vector2(18.0, 72.0)
	dev_state_panel.custom_minimum_size = Vector2(330.0, 50.0)
	dev_state_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var dev_panel_style: StyleBoxFlat = StyleBoxFlat.new()
	dev_panel_style.bg_color = Color(0.01, 0.01, 0.015, 0.72)
	dev_panel_style.corner_radius_top_left = 6
	dev_panel_style.corner_radius_top_right = 6
	dev_panel_style.corner_radius_bottom_left = 6
	dev_panel_style.corner_radius_bottom_right = 6
	dev_panel_style.content_margin_left = 12.0
	dev_panel_style.content_margin_right = 12.0
	dev_panel_style.content_margin_top = 8.0
	dev_panel_style.content_margin_bottom = 8.0
	dev_state_panel.add_theme_stylebox_override("panel", dev_panel_style)
	add_child(dev_state_panel)

	dev_state_label = Label.new()
	dev_state_label.name = "DevState"
	dev_state_label.add_theme_font_size_override("font_size", 17)
	dev_state_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0, 1.0))
	dev_state_panel.add_child(dev_state_label)

	_update_dev_visibility()
	_update_dev_state()

	speech_panel = PanelContainer.new()
	speech_panel.name = "SpeechPanel"
	speech_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	speech_panel.anchor_left = 0.08
	speech_panel.anchor_right = 0.92
	speech_panel.anchor_top = 1.0
	speech_panel.anchor_bottom = 1.0
	speech_panel.offset_top = -132.0
	speech_panel.offset_bottom = -22.0
	speech_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.02, 0.02, 0.025, 0.58)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.corner_radius_bottom_right = 8
	speech_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(speech_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 15)
	margin.add_theme_constant_override("margin_bottom", 15)
	speech_panel.add_child(margin)

	speech_label = Label.new()
	speech_label.name = "Speech"
	speech_label.add_theme_font_size_override("font_size", 24)
	speech_label.add_theme_color_override("font_color", Color.WHITE)
	speech_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	speech_label.add_theme_constant_override("outline_size", 4)
	speech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	margin.add_child(speech_label)

	speech_panel.hide()


func start_dialogue(target: Node3D) -> void:
	if target == null:
		return

	current_target = target
	dialogue_active = true
	response_active = false
	close_after_response = false
	response_token += 1
	show()
	speech_panel.hide()

	if current_target.has_method("on_dialogue_started"):
		current_target.call("on_dialogue_started", player)

	_show_available_choices()


func start_dialogue_with_line(target: Node3D, line: String) -> void:
	if target == null:
		return
	current_target = target
	dialogue_active = true
	response_active = false
	close_after_response = false
	response_token += 1
	show()
	if current_target.has_method("on_dialogue_started"):
		current_target.call("on_dialogue_started", player)
	_clear_choices()
	_show_response(line, true)


func end_dialogue() -> void:
	response_token += 1

	var previous_target: Node3D = current_target
	if previous_target != null and previous_target.has_method("on_dialogue_ended"):
		previous_target.call("on_dialogue_ended")

	dialogue_active = false
	response_active = false
	close_after_response = false
	current_target = null
	_clear_choices()
	speech_panel.hide()
	hide()
	dialogue_closed.emit(previous_target)


func is_active() -> bool:
	return dialogue_active


func is_point_over_choices(screen_position: Vector2) -> bool:
	if not dialogue_active:
		return false

	if dev_toggle_button != null and dev_toggle_button.visible:
		if dev_toggle_button.get_global_rect().has_point(screen_position):
			return true

	for button: Button in choice_buttons:
		if button.visible and button.get_global_rect().has_point(screen_position):
			return true
	return false


func choose_by_number(number: int) -> void:
	var index: int = number - 1
	if index < 0 or index >= choice_buttons.size():
		return
	if choice_buttons[index].visible and not choice_buttons[index].disabled:
		_on_choice_pressed(index)


func _process(delta: float) -> void:
	if not dialogue_active or player == null:
		return
	if current_target == null or not is_instance_valid(current_target):
		end_dialogue()
		return

	if not response_active and choice_box.visible:
		silence_time_left -= delta
		if silence_time_left <= 0.0:
			_trigger_silence_choice()
			return

	var distance_to_target: float = player.global_position.distance_to(current_target.global_position)
	if distance_to_target > max_dialogue_distance:
		# Если девушка уже говорит, её субтитр не обрываем.
		# Просто завершаем разговор после окончания текущей реплики.
		if response_active:
			close_after_response = true
			choice_box.hide()
			return

		end_dialogue()
		return

	var camera: Camera3D = player.get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		return

	var anchor_world: Vector3 = current_target.global_position + Vector3(0.0, 1.18, 0.0)

	# Если девушка позади камеры или вообще вне поля зрения,
	# ответы не должны прилипать к краю экрана.
	if camera.is_position_behind(anchor_world) or not camera.is_position_in_frustum(anchor_world):
		choice_box.hide()
		return

	choice_box.show()

	var screen_point: Vector2 = camera.unproject_position(anchor_world) + choice_offset
	var viewport_size: Vector2 = get_viewport_rect().size
	var box_size: Vector2 = choice_box.size

	if box_size.x < choice_width:
		box_size.x = choice_width

	screen_point.x = clampf(screen_point.x, 12.0, maxf(12.0, viewport_size.x - box_size.x - 12.0))
	screen_point.y = clampf(screen_point.y, 12.0, maxf(12.0, viewport_size.y - box_size.y - 12.0))
	choice_box.position = screen_point


func _show_available_choices() -> void:
	_clear_choices()

	if current_target == null or not current_target.has_method("get_available_dialogue_choices"):
		end_dialogue()
		return

	var raw_choices: Variant = current_target.call("get_available_dialogue_choices", player)
	if not (raw_choices is Array):
		end_dialogue()
		return

	var choices: Array = raw_choices as Array
	if choices.is_empty():
		end_dialogue()
		return

	for i: int in range(choices.size()):
		var choice_variant: Variant = choices[i]
		if not (choice_variant is Dictionary):
			continue

		var choice: Dictionary = choice_variant as Dictionary
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(choice_width, 52.0)

		var choice_text: String = str(choice.get("text", "..."))
		if dev_mode_enabled and current_target.has_method("get_dialogue_choice_debug_effect"):
			var effect_variant: Variant = current_target.call(
				"get_dialogue_choice_debug_effect",
				str(choice.get("id", ""))
			)
			if effect_variant is Dictionary:
				choice_text += _format_dev_effect(effect_variant as Dictionary)

		button.text = _choice_display_text(i, choice_text)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 20)

		var normal_style: StyleBoxFlat = StyleBoxFlat.new()
		normal_style.bg_color = Color(0.02, 0.02, 0.025, 0.62)
		normal_style.corner_radius_top_left = 7
		normal_style.corner_radius_top_right = 7
		normal_style.corner_radius_bottom_left = 7
		normal_style.corner_radius_bottom_right = 7
		normal_style.content_margin_left = 16.0
		normal_style.content_margin_right = 16.0

		var hover_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
		hover_style.bg_color = Color(0.12, 0.12, 0.14, 0.82)

		var pressed_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
		pressed_style.bg_color = Color(0.2, 0.2, 0.23, 0.9)

		button.add_theme_stylebox_override("normal", normal_style)
		button.add_theme_stylebox_override("hover", hover_style)
		button.add_theme_stylebox_override("pressed", pressed_style)
		button.add_theme_stylebox_override("focus", hover_style)

		var captured_index: int = choice_buttons.size()
		button.pressed.connect(_on_choice_pressed.bind(captured_index))
		choice_box.add_child(button)
		choice_buttons.append(button)

	choice_box.show()
	silence_time_left = silence_choice_timeout
	_update_dev_state()


func _choice_display_text(index: int, text: String) -> String:
	if OS.has_feature("mobile"):
		return text
	return "[%d]  %s" % [index + 1, text]


func _toggle_dev_mode() -> void:
	dev_mode_enabled = not dev_mode_enabled
	dev_toggle_button.text = "DEV: ON" if dev_mode_enabled else "DEV: OFF"
	_update_dev_visibility()

	if dialogue_active and current_target != null and not response_active:
		_show_available_choices()


func toggle_dev_mode() -> void:
	_toggle_dev_mode()


func _update_dev_visibility() -> void:
	if dev_state_panel != null:
		dev_state_panel.visible = dev_mode_enabled


func _update_dev_state() -> void:
	if not dev_mode_enabled or dev_state_label == null:
		return

	if current_target == null or not current_target.has_method("get_dialogue_debug_state"):
		dev_state_label.text = "DEV | параметры недоступны"
		return

	var state_variant: Variant = current_target.call("get_dialogue_debug_state")
	if not (state_variant is Dictionary):
		dev_state_label.text = "DEV | параметры недоступны"
		return

	var state: Dictionary = state_variant as Dictionary
	dev_state_label.text = (
		"DEV | тревога %.1f   злость %.1f   скука %.1f   апатия %.1f"
		% [
			float(state.get("anxiety", 0.0)),
			float(state.get("anger", 0.0)),
			float(state.get("boredom", 0.0)),
			float(state.get("apathy", 0.0)),
		]
	)


func _format_dev_effect(effect: Dictionary) -> String:
	if effect.is_empty():
		return "   [DEV: без изменений]"

	var parts: Array[String] = []
	_append_dev_delta(parts, "тревога", effect.get("anxiety", 0.0))
	_append_dev_delta(parts, "злость", effect.get("anger", 0.0))
	_append_dev_delta(parts, "скука", effect.get("boredom", 0.0))
	_append_dev_delta(parts, "апатия", effect.get("apathy", 0.0))

	var note: String = str(effect.get("note", ""))
	if not note.is_empty():
		parts.append(note)

	if parts.is_empty():
		return "   [DEV: без изменений]"

	return "   [DEV: %s]" % " | ".join(parts)


func _append_dev_delta(parts: Array[String], label: String, value_variant: Variant) -> void:
	var value: float = float(value_variant)
	if absf(value) < 0.001:
		return

	var sign_text: String = "+" if value > 0.0 else ""
	parts.append("%s %s%.1f" % [label, sign_text, value])


func _clear_choices() -> void:
	for button: Button in choice_buttons:
		if is_instance_valid(button):
			button.queue_free()
	choice_buttons.clear()


func _on_choice_pressed(index: int) -> void:
	if current_target == null:
		return
	if index < 0 or index >= choice_buttons.size():
		return
	if not current_target.has_method("select_dialogue_choice"):
		end_dialogue()
		return

	# Получаем свежий список: число ответов может зависеть от мира и параметров.
	var raw_choices: Variant = current_target.call("get_available_dialogue_choices", player)
	if not (raw_choices is Array):
		end_dialogue()
		return

	var choices: Array = raw_choices as Array
	if index >= choices.size() or not (choices[index] is Dictionary):
		_show_available_choices()
		return

	var choice: Dictionary = choices[index] as Dictionary
	var choice_id: String = str(choice.get("id", ""))

	_clear_choices()

	var result_variant: Variant = current_target.call("select_dialogue_choice", choice_id, player)
	if not (result_variant is Dictionary):
		end_dialogue()
		return

	var result: Dictionary = result_variant as Dictionary
	choice_committed.emit(choice_id, result)
	_update_dev_state()

	var response: String = str(result.get("response", ""))
	var should_continue: bool = bool(result.get("continue", false))

	if response.is_empty():
		if should_continue:
			_show_available_choices()
		else:
			end_dialogue()
		return

	_show_response(response, should_continue)


func _show_response(text: String, should_continue: bool) -> void:
	response_token += 1
	var token: int = response_token

	response_active = true
	close_after_response = false
	speech_label.text = text
	speech_panel.show()

	var duration: float = clampf(
		minimum_response_time + float(text.length()) * 0.035,
		minimum_response_time,
		maximum_response_time
	)

	await get_tree().create_timer(duration).timeout

	if token != response_token or not dialogue_active:
		return

	response_active = false
	speech_panel.hide()

	# Игрок успел отойти далеко, пока девушка говорила.
	# Фраза была показана полностью, теперь разговор можно закрыть.
	if close_after_response:
		end_dialogue()
		return

	if should_continue and current_target != null:
		var distance_to_target: float = player.global_position.distance_to(current_target.global_position)
		if distance_to_target <= max_dialogue_distance:
			_show_available_choices()
		else:
			end_dialogue()
	else:
		end_dialogue()


func _trigger_silence_choice() -> void:
	if current_target == null or response_active:
		return
	var raw_choices: Variant = current_target.call("get_available_dialogue_choices", player)
	if not (raw_choices is Array):
		return
	var choices: Array = raw_choices as Array
	for index: int in range(choices.size()):
		if not (choices[index] is Dictionary):
			continue
		var choice: Dictionary = choices[index] as Dictionary
		var choice_id: String = str(choice.get("id", ""))
		if choice_id.contains("silence"):
			_on_choice_pressed(index)
			return
	# В ветке без явного варианта молчания пауза просто завершает разговор.
	end_dialogue()
