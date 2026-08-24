extends CharacterBody3D

enum InterfaceMode {
	NONE,
	TEXT,
}

@export_category("Movement")
@export var speed: float = 5.0
@export var acceleration: float = 30.0
@export var jump_velocity: float = 4.5

@export_category("Camera")
@export var mouse_sensitivity: float = 0.002
@export var touch_sensitivity: float = 0.004

@export_category("Camera Bob")
@export var bob_frequency: float = 8.5
@export var bob_vertical_amplitude: float = 0.035
@export var bob_horizontal_amplitude: float = 0.018
@export var bob_return_speed: float = 12.0

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var jump_button: TouchScreenButton = $"../Mobilecontrols/JumpButton"
@onready var interact_button: TouchScreenButton = $"../Mobilecontrols/InteractButton"
@onready var joystick: Control = $"../Mobilecontrols/UI/joystick"
@onready var crosshair: Label = $"../Mobilecontrols/Crosshair"
@onready var interaction_label: Label = $"../Mobilecontrols/UI/InteractionLabel"
@onready var message_label: Label = $"../Mobilecontrols/UI/MessageLabel"
@onready var text_window: PanelContainer = $"../Mobilecontrols/UI/TextWindow"
@onready var text_title_label: Label = $"../Mobilecontrols/UI/TextWindow/Margin/VBox/Title"
@onready var text_body_label: Label = $"../Mobilecontrols/UI/TextWindow/Margin/VBox/Body"
@onready var text_continue_button: Button = $"../Mobilecontrols/UI/TextWindow/Margin/VBox/ContinueButton"
@onready var dialogue_ui: Control = $"../Mobilecontrols/DialogueUI"

var look_touch_index: int = -1
var active_touches: Dictionary = {}
var current_interactable: Node = null
var current_gaze_target: Node = null
var interface_mode: int = InterfaceMode.NONE
var text_pages: PackedStringArray = PackedStringArray()
var text_page_index: int = 0
var message_tween: Tween = null
var camera_base_position: Vector3 = Vector3.ZERO
var bob_time: float = 0.0
var external_control_locked: bool = false
var external_look_allowed: bool = false
var locked_mouse_look: bool = false


func _ready() -> void:
	safe_margin = 0.04
	floor_snap_length = 0.18
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	interaction_ray.add_exception(self)
	interaction_label.hide()
	message_label.hide()
	interact_button.hide()
	text_window.hide()
	text_continue_button.pressed.connect(_advance_text)
	camera_base_position = camera.position
	if dialogue_ui.has_method("setup"):
		dialogue_ui.call("setup", self)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey

		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_ESCAPE:
				var director: Node = get_node_or_null("../PrototypeDirector")
				if director != null and director.has_method("handle_cancel"):
					if bool(director.call("handle_cancel")):
						return

			if dialogue_ui.has_method("is_active") and bool(dialogue_ui.call("is_active")):
				if key_event.keycode >= KEY_1 and key_event.keycode <= KEY_9:
					var choice_number: int = int(key_event.keycode - KEY_0)
					dialogue_ui.call("choose_by_number", choice_number)
					return

			if key_event.keycode == KEY_ESCAPE:
				if dialogue_ui.has_method("is_active") and bool(dialogue_ui.call("is_active")):
					dialogue_ui.call("end_dialogue")
				elif interface_mode != InterfaceMode.NONE:
					close_current_interface()
				else:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				return

	if external_control_locked:
		if external_look_allowed:
			if event is InputEventMouseButton:
				var locked_mouse_button: InputEventMouseButton = event as InputEventMouseButton
				if locked_mouse_button.button_index == MOUSE_BUTTON_RIGHT:
					locked_mouse_look = locked_mouse_button.pressed
			elif event is InputEventMouseMotion and locked_mouse_look:
				var locked_mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
				_rotate_camera(locked_mouse_motion.relative, mouse_sensitivity)
			elif event is InputEventScreenTouch:
				var look_touch: InputEventScreenTouch = event as InputEventScreenTouch
				if look_touch.position.y < get_viewport().get_visible_rect().size.y * 0.58:
					_handle_screen_touch(look_touch)
			elif event is InputEventScreenDrag:
				_handle_screen_drag(event as InputEventScreenDrag)
		if event is InputEventScreenTouch:
			var locked_touch: InputEventScreenTouch = event as InputEventScreenTouch
			if not locked_touch.pressed:
				_release_look_touch(locked_touch.index)
		return

	if interface_mode != InterfaceMode.NONE:
		if event is InputEventScreenTouch:
			var blocked_touch: InputEventScreenTouch = event as InputEventScreenTouch
			if not blocked_touch.pressed:
				_release_look_touch(blocked_touch.index)
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		if active_touches.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_rotate_camera(mouse_motion.relative, mouse_sensitivity)
	elif event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if dialogue_ui.has_method("is_point_over_choices") and bool(dialogue_ui.call("is_point_over_choices", event.position)):
			return
		active_touches[event.index] = true
		var screen_width: float = get_viewport().get_visible_rect().size.x
		var is_on_right_half: bool = event.position.x > screen_width / 2.0
		if is_on_right_half and not _touch_is_over_action_button(event.position):
			if look_touch_index == -1:
				look_touch_index = event.index
	else:
		_release_look_touch(event.index)


func _release_look_touch(touch_index: int) -> void:
	active_touches.erase(touch_index)
	if touch_index == look_touch_index:
		look_touch_index = -1


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index == look_touch_index:
		_rotate_camera(event.relative, touch_sensitivity)


func _rotate_camera(relative_motion: Vector2, sensitivity: float) -> void:
	rotate_y(-relative_motion.x * sensitivity)
	camera.rotate_x(-relative_motion.y * sensitivity)
	camera.rotation.x = clampf(camera.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))


func _touch_is_over_action_button(screen_position: Vector2) -> bool:
	if jump_button.visible and _button_contains_point(jump_button, screen_position):
		return true
	if interact_button.visible and _button_contains_point(interact_button, screen_position):
		return true
	return false


func _button_contains_point(button: TouchScreenButton, screen_position: Vector2) -> bool:
	if button == null or button.shape == null:
		return false
	var local_position: Vector2 = button.get_global_transform_with_canvas().affine_inverse() * screen_position
	if button.shape is RectangleShape2D:
		var rectangle: RectangleShape2D = button.shape as RectangleShape2D
		return Rect2(-rectangle.size / 2.0, rectangle.size).has_point(local_position)
	return false


func _physics_process(delta: float) -> void:
	if external_control_locked:
		_process_locked_movement(delta)
		_clear_interaction_prompt()
		return

	if interface_mode != InterfaceMode.NONE:
		_process_locked_movement(delta)
		if Input.is_action_just_pressed("interact"):
			_advance_text()
		return

	if not is_on_floor():
		velocity += get_gravity() * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_direction: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_direction: Vector3 = (transform.basis * Vector3(input_direction.x, 0.0, input_direction.y)).normalized()
	var target_velocity: Vector3 = move_direction * speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()
	_update_camera_bob(delta, input_direction.length())

	var dialogue_is_active: bool = false
	if dialogue_ui.has_method("is_active"):
		dialogue_is_active = bool(dialogue_ui.call("is_active"))

	if dialogue_is_active:
		_clear_interaction_prompt()
	else:
		_update_interaction_target()
		if Input.is_action_just_pressed("interact"):
			_interact_with_current_target()


func _process_locked_movement(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
	move_and_slide()
	_update_camera_bob(delta, 0.0)


func _update_camera_bob(delta: float, input_strength: float) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var target_position: Vector3 = camera_base_position

	if is_on_floor() and horizontal_speed > 0.1 and input_strength > 0.05:
		var speed_ratio: float = clampf(horizontal_speed / maxf(speed, 0.01), 0.45, 1.35)
		bob_time += delta * bob_frequency * speed_ratio
		target_position.x += cos(bob_time * 0.5) * bob_horizontal_amplitude
		target_position.y += sin(bob_time) * bob_vertical_amplitude
	else:
		bob_time = fmod(bob_time, TAU)

	camera.position = camera.position.lerp(target_position, clampf(delta * bob_return_speed, 0.0, 1.0))


func _update_interaction_target() -> void:
	var new_interactable: Node = null
	var new_gaze_target: Node = null

	if interaction_ray.is_colliding():
		var collider: Object = interaction_ray.get_collider()
		new_gaze_target = _find_gaze_target(collider)
		if new_gaze_target == null:
			new_interactable = _find_interactable(collider)

	if new_interactable == null and new_gaze_target == null:
		var director: Node = get_node_or_null("../PrototypeDirector")
		if director != null and director.has_method("get_contextual_interactable"):
			new_interactable = director.call("get_contextual_interactable", camera) as Node

	current_gaze_target = new_gaze_target
	_set_current_interactable(new_interactable)

	if is_instance_valid(current_gaze_target):
		interaction_label.text = str(current_gaze_target.call("get_gaze_text"))
		interaction_label.show()
		interact_button.hide()
		return

	if is_instance_valid(current_interactable):
		var prompt: String = str(current_interactable.call("get_interaction_text"))
		interaction_label.text = prompt if OS.has_feature("mobile") else "[E] " + prompt
		interaction_label.show()
		interact_button.show()
	else:
		interaction_label.hide()
		interact_button.hide()


func _set_current_interactable(new_interactable: Node) -> void:
	if current_interactable == new_interactable:
		return
	if is_instance_valid(current_interactable) and current_interactable.has_method("set_focused"):
		current_interactable.call("set_focused", false)
	current_interactable = new_interactable
	if is_instance_valid(current_interactable) and current_interactable.has_method("set_focused"):
		current_interactable.call("set_focused", true)


func _clear_interaction_prompt() -> void:
	current_gaze_target = null
	_set_current_interactable(null)
	interaction_label.hide()
	interact_button.hide()


func _find_interactable(collider: Object) -> Node:
	if not (collider is Node):
		return null
	var node: Node = collider as Node
	while node != null:
		if node.has_method("get_interaction_text") and node.has_method("interact"):
			return node
		node = node.get_parent()
	return null


func _find_gaze_target(collider: Object) -> Node:
	if not (collider is Node):
		return null
	var node: Node = collider as Node
	while node != null:
		if node.has_method("get_gaze_text"):
			return node
		node = node.get_parent()
	return null


func _interact_with_current_target() -> void:
	if not is_instance_valid(current_interactable):
		return
	var target: Node = current_interactable
	_clear_interaction_prompt()
	target.call("interact", self)



func start_world_dialogue(target: Node3D) -> void:
	if target == null:
		return
	if interface_mode != InterfaceMode.NONE:
		return
	if external_control_locked:
		return
	if dialogue_ui.has_method("start_dialogue"):
		dialogue_ui.call("start_dialogue", target)


func open_text_window(title: String, text: String) -> void:
	if interface_mode != InterfaceMode.NONE:
		return
	text_pages = text.split("\n---\n", false)
	if text_pages.is_empty():
		text_pages.append("")
	text_page_index = 0
	text_title_label.text = title
	interface_mode = InterfaceMode.TEXT
	_show_current_text_page()
	text_window.show()
	_set_gameplay_controls_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_current_text_page() -> void:
	text_body_label.text = text_pages[text_page_index]
	text_continue_button.text = "Закрыть" if text_page_index >= text_pages.size() - 1 else "Далее"


func _advance_text() -> void:
	if interface_mode != InterfaceMode.TEXT:
		return
	if text_page_index < text_pages.size() - 1:
		text_page_index += 1
		_show_current_text_page()
	else:
		close_current_interface()


func close_current_interface() -> void:
	if interface_mode == InterfaceMode.NONE:
		return
	text_window.hide()
	interface_mode = InterfaceMode.NONE
	text_pages = PackedStringArray()
	_set_gameplay_controls_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _set_gameplay_controls_visible(should_show: bool) -> void:
	should_show = should_show and not external_control_locked
	jump_button.visible = should_show
	crosshair.visible = should_show
	if joystick.has_method("set_input_enabled"):
		joystick.call("set_input_enabled", should_show)
	else:
		joystick.visible = should_show
	if not should_show:
		look_touch_index = -1
		active_touches.clear()
		_clear_interaction_prompt()
		Input.action_release("jump")
		Input.action_release("interact")


func set_external_control_locked(locked: bool, allow_look: bool = false) -> void:
	external_control_locked = locked
	external_look_allowed = locked and allow_look
	if locked:
		look_touch_index = -1
		active_touches.clear()
		locked_mouse_look = false
		velocity.x = 0.0
		velocity.z = 0.0
		_clear_interaction_prompt()
		Input.action_release("jump")
		Input.action_release("interact")
	else:
		external_look_allowed = false
	_set_gameplay_controls_visible(not locked and interface_mode == InterfaceMode.NONE)


func show_message(message: String) -> void:
	if message_tween != null and message_tween.is_valid():
		message_tween.kill()
	message_label.text = message
	message_label.modulate.a = 1.0
	message_label.show()
	message_tween = create_tween()
	message_tween.tween_interval(3.2)
	message_tween.tween_property(message_label, "modulate:a", 0.0, 0.35)
	message_tween.tween_callback(message_label.hide)
