extends Control

@onready var knob: Control = $knob

@export var margin_left: float = 40.0
@export var margin_bottom: float = 40.0
@export var radius: float = 60.0

var touch_index: int = -1
var input_enabled: bool = true


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_update_position)
	_update_position()
	reset_knob()


func _input(event: InputEvent) -> void:
	if not input_enabled:
		return

	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch

		if touch_event.pressed and touch_index == -1:
			var local_position: Vector2 = touch_event.position - global_position

			if Rect2(Vector2.ZERO, size).has_point(local_position):
				touch_index = touch_event.index
				move_knob(touch_event.position)

		elif not touch_event.pressed and touch_event.index == touch_index:
			touch_index = -1
			reset_knob()
			release_actions()

	elif event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event as InputEventScreenDrag

		if drag_event.index == touch_index:
			move_knob(drag_event.position)


func move_knob(screen_position: Vector2) -> void:
	var local_position: Vector2 = screen_position - global_position
	var center: Vector2 = size / 2.0
	var offset: Vector2 = local_position - center

	if offset.length() > radius:
		offset = offset.normalized() * radius

	knob.position = center + offset - knob.size / 2.0
	apply_actions(offset / radius)


func reset_knob() -> void:
	knob.position = size / 2.0 - knob.size / 2.0


func apply_actions(direction: Vector2) -> void:
	set_action_strength("move_left", max(-direction.x, 0.0))
	set_action_strength("move_right", max(direction.x, 0.0))
	set_action_strength("move_forward", max(-direction.y, 0.0))
	set_action_strength("move_back", max(direction.y, 0.0))


func set_action_strength(action: StringName, strength: float) -> void:
	if strength > 0.05:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func release_actions() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")


func set_input_enabled(should_enable: bool) -> void:
	input_enabled = should_enable
	visible = should_enable
	set_process_input(should_enable)

	if not should_enable:
		touch_index = -1
		reset_knob()
		release_actions()


func _update_position() -> void:
	var screen_size: Vector2 = get_viewport_rect().size

	position = Vector2(
		margin_left,
		screen_size.y - size.y - margin_bottom
	)
