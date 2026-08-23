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

@export_category("Bag Camera")
@export var bag_mouse_sensitivity: float = 0.0018
@export var bag_touch_sensitivity: float = 0.0035
@export var bag_yaw_limit_degrees: float = 24.0
@export var bag_pitch_up_limit_degrees: float = 12.0
@export var bag_pitch_down_limit_degrees: float = 20.0

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var bag_camera: Camera3D = $BagCamera3D
@onready var bag_interaction_ray: RayCast3D = $BagCamera3D/BagInteractionRay

@onready var jump_button: TouchScreenButton = $"../Mobilecontrols/JumpButton"
@onready var interact_button: TouchScreenButton = $"../Mobilecontrols/InteractButton"
@onready var bag_close_button: TouchScreenButton = $"../Mobilecontrols/BagCloseButton"
@onready var joystick: Control = $"../Mobilecontrols/UI/joystick"
@onready var crosshair: Label = $"../Mobilecontrols/UI/Crosshair"
@onready var interaction_label: Label = $"../Mobilecontrols/UI/InteractionLabel"
@onready var message_label: Label = $"../Mobilecontrols/UI/MessageLabel"

@onready var text_window: PanelContainer = $"../Mobilecontrols/UI/TextWindow"
@onready var text_title_label: Label = $"../Mobilecontrols/UI/TextWindow/Margin/VBox/Title"
@onready var text_body_label: Label = $"../Mobilecontrols/UI/TextWindow/Margin/VBox/Body"
@onready var text_continue_button: Button = $"../Mobilecontrols/UI/TextWindow/Margin/VBox/ContinueButton"

# Палец, который сейчас вращает камеру.
var look_touch_index: int = -1

# Не даёт Android одновременно обрабатывать касание как движение мыши.
var active_touches: Dictionary = {}

# Объект, на который сейчас смотрит игрок.
var current_interactable: Node = null

# Содержимое поясной сумки. Каждый предмет хранится по уникальному id.
var inventory: Dictionary = {}

# Открытая физическая сумка. Экранного окна инвентаря больше нет.
var opened_bag: Node = null

var interface_mode: int = InterfaceMode.NONE
var text_pages: PackedStringArray = PackedStringArray()
var text_page_index: int = 0

var message_tween: Tween = null

# Исходный угол отдельной камеры сумки. При каждом открытии возвращаем его.
var bag_camera_rest_rotation: Vector3 = Vector3.ZERO


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Камеры находятся внутри/рядом с коллизиями игрока, поэтому исключаем своё тело.
	interaction_ray.add_exception(self)
	bag_interaction_ray.add_exception(self)

	bag_camera_rest_rotation = bag_camera.rotation
	camera.make_current()

	interaction_label.hide()
	message_label.hide()
	interact_button.hide()
	bag_close_button.hide()
	text_window.hide()

	text_continue_button.pressed.connect(_advance_text)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey

		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			if interface_mode != InterfaceMode.NONE:
				close_current_interface()
			elif is_instance_valid(opened_bag):
				close_waist_bag()
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return

	# Записка остаётся обычным окном и блокирует игровой ввод.
	# Физическая сумка камеру не блокирует: предмет выбирается взглядом.
	if interface_mode != InterfaceMode.NONE:
		if event is InputEventScreenTouch:
			var blocked_touch_event: InputEventScreenTouch = event as InputEventScreenTouch

			if not blocked_touch_event.pressed:
				_release_look_touch(blocked_touch_event.index)
		return

	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		_handle_screen_touch(touch_event)

	elif event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event as InputEventScreenDrag
		_handle_screen_drag(drag_event)

	elif event is InputEventMouseMotion:
		var mouse_motion_event: InputEventMouseMotion = event as InputEventMouseMotion

		if active_touches.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if is_instance_valid(opened_bag):
				_rotate_bag_camera(mouse_motion_event.relative, bag_mouse_sensitivity)
			else:
				_rotate_camera(mouse_motion_event.relative, mouse_sensitivity)

	elif event is InputEventMouseButton:
		var mouse_button_event: InputEventMouseButton = event as InputEventMouseButton

		if mouse_button_event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		active_touches[event.index] = true

		var screen_width: float = get_viewport().get_visible_rect().size.x
		var is_on_right_half: bool = event.position.x > screen_width / 2.0

		# Кнопка прыжка и кнопка взаимодействия не должны вращать камеру.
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
		if is_instance_valid(opened_bag):
			_rotate_bag_camera(event.relative, bag_touch_sensitivity)
		else:
			_rotate_camera(event.relative, touch_sensitivity)


func _rotate_camera(relative_motion: Vector2, sensitivity: float) -> void:
	rotate_y(-relative_motion.x * sensitivity)
	camera.rotate_x(-relative_motion.y * sensitivity)
	camera.rotation.x = clamp(
		camera.rotation.x,
		deg_to_rad(-80.0),
		deg_to_rad(80.0)
	)




func _rotate_bag_camera(relative_motion: Vector2, sensitivity: float) -> void:
	# В режиме сумки вращается только BagCamera3D.
	# Игрок и обычная Camera3D остаются полностью неподвижны.
	var next_yaw: float = bag_camera.rotation.y - relative_motion.x * sensitivity
	var next_pitch: float = bag_camera.rotation.x - relative_motion.y * sensitivity

	var yaw_limit: float = deg_to_rad(bag_yaw_limit_degrees)
	var pitch_up_limit: float = deg_to_rad(bag_pitch_up_limit_degrees)
	var pitch_down_limit: float = deg_to_rad(bag_pitch_down_limit_degrees)

	bag_camera.rotation.y = clamp(
		next_yaw,
		bag_camera_rest_rotation.y - yaw_limit,
		bag_camera_rest_rotation.y + yaw_limit
	)

	bag_camera.rotation.x = clamp(
		next_pitch,
		bag_camera_rest_rotation.x - pitch_down_limit,
		bag_camera_rest_rotation.x + pitch_up_limit
	)


func _touch_is_over_action_button(screen_position: Vector2) -> bool:
	if jump_button.visible and _button_contains_point(jump_button, screen_position):
		return true

	if interact_button.visible and _button_contains_point(interact_button, screen_position):
		return true

	if bag_close_button.visible and _button_contains_point(bag_close_button, screen_position):
		return true

	return false


func _button_contains_point(button: TouchScreenButton, screen_position: Vector2) -> bool:
	if button == null or button.shape == null:
		return false

	var local_position: Vector2 = (
		button.get_global_transform_with_canvas().affine_inverse()
		* screen_position
	)

	if button.shape is RectangleShape2D:
		var rectangle: RectangleShape2D = button.shape as RectangleShape2D
		var area: Rect2 = Rect2(-rectangle.size / 2.0, rectangle.size)
		return area.has_point(local_position)

	return false


func _physics_process(delta: float) -> void:
	if opened_bag != null and not is_instance_valid(opened_bag):
		opened_bag = null
		_set_bag_controls_open(false)

	if interface_mode != InterfaceMode.NONE:
		_process_locked_movement(delta)

		if Input.is_action_just_pressed("interact"):
			_advance_text()

		return

	# При открытой сумке ходьба заблокирована.
	# Отдельная BagCamera3D и её луч продолжают работать.
	if is_instance_valid(opened_bag):
		_process_locked_movement(delta)
		_update_interaction_target()

		if Input.is_action_just_pressed("close_bag"):
			close_waist_bag()
			return

		if Input.is_action_just_pressed("interact"):
			_interact_with_current_target()

		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_direction: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)

	var move_direction: Vector3 = (
		transform.basis
		* Vector3(input_direction.x, 0.0, input_direction.y)
	).normalized()

	var target_velocity: Vector3 = move_direction * speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

	move_and_slide()

	_update_interaction_target()

	if Input.is_action_just_pressed("interact"):
		_interact_with_current_target()


func _process_locked_movement(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
	move_and_slide()


func _update_interaction_target() -> void:
	var new_interactable: Node = null
	var active_ray: RayCast3D = _get_active_interaction_ray()

	if active_ray != null and active_ray.is_colliding():
		new_interactable = _find_interactable(active_ray.get_collider())

	_set_current_interactable(new_interactable)

	if is_instance_valid(current_interactable):
		var prompt: String = str(current_interactable.call("get_interaction_text"))

		if OS.has_feature("mobile"):
			interaction_label.text = prompt
		else:
			interaction_label.text = "[E] " + prompt

		interaction_label.show()
		interact_button.show()
	else:
		interaction_label.hide()
		interact_button.hide()


func _get_active_interaction_ray() -> RayCast3D:
	if is_instance_valid(opened_bag):
		return bag_interaction_ray

	return interaction_ray


func _set_current_interactable(new_interactable: Node) -> void:
	if current_interactable == new_interactable:
		return

	if is_instance_valid(current_interactable) and current_interactable.has_method("set_focused"):
		current_interactable.call("set_focused", false)

	current_interactable = new_interactable

	if is_instance_valid(current_interactable) and current_interactable.has_method("set_focused"):
		current_interactable.call("set_focused", true)


func _clear_interaction_prompt() -> void:
	_set_current_interactable(null)
	interaction_label.hide()
	interact_button.hide()


func _find_interactable(collider: Object) -> Node:
	if not (collider is Node):
		return null

	var node: Node = collider as Node

	# Луч может попасть не в корень объекта, а в его дочернюю коллизию.
	while node != null:
		if node.has_method("get_interaction_text") and node.has_method("interact"):
			return node

		node = node.get_parent()

	return null


func _interact_with_current_target() -> void:
	if not is_instance_valid(current_interactable):
		return

	var target: Node = current_interactable
	_clear_interaction_prompt()
	target.call("interact", self)


# =========================
# ФИЗИЧЕСКАЯ ПОЯСНАЯ СУМКА
# =========================

func add_item(
	item_id: String,
	display_name: String,
	description: String,
	amount: int = 1,
	usable: bool = false
) -> int:
	if inventory.has(item_id):
		var existing_item: Dictionary = inventory[item_id]
		existing_item["amount"] = int(existing_item.get("amount", 0)) + amount
		inventory[item_id] = existing_item
	else:
		inventory[item_id] = {
			"name": display_name,
			"description": description,
			"amount": amount,
			"usable": usable,
		}

	_refresh_opened_bag()

	var item_data: Dictionary = inventory[item_id]
	return int(item_data.get("amount", 0))


func add_cigarettes(amount: int) -> void:
	var total: int = add_item(
		"cigarettes",
		"Сигареты",
		"Красная пачка дешёвых сигарет. Пахнет табаком и сырой крышей.",
		amount,
		true
	)

	show_message(
		"Пачка убрана в поясную сумку. Сигарет: %d\nПосмотри вниз, чтобы открыть сумку." % total
	)


func toggle_waist_bag(bag: Node) -> void:
	if interface_mode != InterfaceMode.NONE:
		return

	if is_instance_valid(opened_bag):
		if opened_bag == bag:
			close_waist_bag()
			return

		close_waist_bag()

	opened_bag = bag

	if opened_bag.has_method("set_open"):
		opened_bag.call("set_open", true, inventory)

	_set_bag_controls_open(true)


func close_waist_bag() -> void:
	if not is_instance_valid(opened_bag):
		opened_bag = null
		_set_bag_controls_open(false)
		return

	var bag_to_close: Node = opened_bag
	opened_bag = null

	if bag_to_close.has_method("set_open"):
		bag_to_close.call("set_open", false, inventory)

	_clear_interaction_prompt()
	_set_bag_controls_open(false)


func _set_bag_controls_open(is_open: bool) -> void:
	jump_button.visible = not is_open
	bag_close_button.visible = is_open
	crosshair.show()

	if joystick.has_method("set_input_enabled"):
		joystick.call("set_input_enabled", not is_open)
	else:
		joystick.visible = not is_open

	# Не переносим активный палец/свайп между двумя режимами камеры.
	look_touch_index = -1
	active_touches.clear()

	if is_open:
		# BagInteractionRay должен видеть предметы внутри сумки,
		# но не должен упираться в коллизию самой сумки.
		bag_interaction_ray.clear_exceptions()
		bag_interaction_ray.add_exception(self)

		if opened_bag is CollisionObject3D:
			bag_interaction_ray.add_exception(opened_bag as CollisionObject3D)

		bag_camera.rotation = bag_camera_rest_rotation
		bag_camera.make_current()

		Input.action_release("jump")
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_release("move_forward")
		Input.action_release("move_back")
	else:
		_clear_interaction_prompt()
		bag_interaction_ray.clear_exceptions()
		bag_interaction_ray.add_exception(self)
		bag_camera.rotation = bag_camera_rest_rotation
		camera.make_current()


func _refresh_opened_bag() -> void:
	if is_instance_valid(opened_bag) and opened_bag.has_method("refresh_contents"):
		opened_bag.call("refresh_contents", inventory)


func get_inventory_item_amount(item_id: String) -> int:
	if not inventory.has(item_id):
		return 0

	var item_data: Dictionary = inventory[item_id]
	return int(item_data.get("amount", 0))


func get_inventory_item_name(item_id: String) -> String:
	if not inventory.has(item_id):
		return item_id

	var item_data: Dictionary = inventory[item_id]
	return str(item_data.get("name", item_id))


func use_bag_item(item_id: String) -> void:
	if not inventory.has(item_id):
		return

	match item_id:
		"cigarettes":
			_use_cigarette()
		_:
			var item_data: Dictionary = inventory[item_id]
			show_message(
				"%s\n%s" % [
					str(item_data.get("name", item_id)),
					str(item_data.get("description", "")),
				]
			)


func _use_cigarette() -> void:
	if not inventory.has("lighter"):
		show_message("Нечем прикурить. Нужна зажигалка.")
		return

	var item_data: Dictionary = inventory["cigarettes"]
	var amount: int = int(item_data.get("amount", 0))

	if amount <= 0:
		return

	amount -= 1

	if amount == 0:
		inventory.erase("cigarettes")
	else:
		item_data["amount"] = amount
		inventory["cigarettes"] = item_data

	show_message("Ты выкурил сигарету. Осталось: %d" % amount)
	_refresh_opened_bag()


# =========================
# ОСМОТР ПРЕДМЕТОВ
# =========================

func open_text_window(title: String, text: String) -> void:
	if interface_mode != InterfaceMode.NONE or is_instance_valid(opened_bag):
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

	if text_page_index >= text_pages.size() - 1:
		text_continue_button.text = "Закрыть"
	else:
		text_continue_button.text = "Далее"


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
