extends CanvasLayer

signal completed(episode_id: String, branch_id: String, secrets: PackedStringArray, memory_replay: bool, backup: bool)
signal exited(episode_id: String, memory_replay: bool)
signal secret_flash(secret_id: String)

const PLAYER_SIZE: Vector2 = Vector2(30.0, 42.0)
const MOVE_SPEED: float = 260.0
const JUMP_SPEED: float = 510.0
const GRAVITY: float = 1450.0

var episode_id: String = "mirror_walk"
var is_memory_replay: bool = false
var is_backup: bool = false
var world_root: Control
var background: ColorRect
var title_label: Label
var hint_label: Label
var player_visual: ColorRect
var goal_visual: ColorRect
var secret_visual: ColorRect
var platform_nodes: Array[ColorRect] = []
var platforms: Array[Rect2] = []
var player_position: Vector2 = Vector2.ZERO
var player_velocity: Vector2 = Vector2.ZERO
var spawn_position: Vector2 = Vector2.ZERO
var goal_rect: Rect2 = Rect2()
var secret_rect: Rect2 = Rect2()
var grounded: bool = false
var move_left_pressed: bool = false
var move_right_pressed: bool = false
var jump_requested: bool = false
var level_active: bool = false
var local_secrets: PackedStringArray = PackedStringArray()
var branch_panel: PanelContainer


func setup(new_episode_id: String, memory_replay: bool = false, backup: bool = false) -> void:
	episode_id = new_episode_id
	is_memory_replay = memory_replay
	is_backup = backup


func _ready() -> void:
	layer = 70
	_build_interface()
	call_deferred("_start_level")


func _build_interface() -> void:
	world_root = Control.new()
	world_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(world_root)

	background = ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_root.add_child(background)

	title_label = Label.new()
	title_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title_label.position = Vector2(-360.0, 24.0)
	title_label.size = Vector2(720.0, 62.0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.08, 1.0))
	title_label.add_theme_constant_override("outline_size", 7)
	world_root.add_child(title_label)

	hint_label = Label.new()
	hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.position = Vector2(-390.0, -58.0)
	hint_label.size = Vector2(780.0, 38.0)
	hint_label.text = "A/D или кнопки — идти · Space — прыгнуть · Esc — вернуться на крышу"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 17)
	world_root.add_child(hint_label)

	player_visual = ColorRect.new()
	player_visual.size = PLAYER_SIZE
	player_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_root.add_child(player_visual)

	goal_visual = ColorRect.new()
	goal_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_root.add_child(goal_visual)

	secret_visual = ColorRect.new()
	secret_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_root.add_child(secret_visual)

	_build_mobile_controls()


func _build_mobile_controls() -> void:
	var left_button: Button = Button.new()
	left_button.text = "◀"
	left_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left_button.position = Vector2(28.0, -145.0)
	left_button.size = Vector2(104.0, 104.0)
	left_button.add_theme_font_size_override("font_size", 34)
	left_button.button_down.connect(_set_left.bind(true))
	left_button.button_up.connect(_set_left.bind(false))
	world_root.add_child(left_button)

	var right_button: Button = Button.new()
	right_button.text = "▶"
	right_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	right_button.position = Vector2(145.0, -145.0)
	right_button.size = Vector2(104.0, 104.0)
	right_button.add_theme_font_size_override("font_size", 34)
	right_button.button_down.connect(_set_right.bind(true))
	right_button.button_up.connect(_set_right.bind(false))
	world_root.add_child(right_button)

	var jump_button: Button = Button.new()
	jump_button.text = "↑"
	jump_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_button.position = Vector2(-145.0, -145.0)
	jump_button.size = Vector2(112.0, 112.0)
	jump_button.add_theme_font_size_override("font_size", 42)
	jump_button.pressed.connect(_request_jump)
	world_root.add_child(jump_button)

	var exit_button: Button = Button.new()
	exit_button.text = "×"
	exit_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	exit_button.position = Vector2(-84.0, 20.0)
	exit_button.size = Vector2(58.0, 58.0)
	exit_button.add_theme_font_size_override("font_size", 25)
	exit_button.pressed.connect(_exit_level)
	world_root.add_child(exit_button)


func _start_level() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x < 640.0 or viewport_size.y < 360.0:
		viewport_size = Vector2(1280.0, 720.0)
	_configure_palette()
	_build_layout(viewport_size)
	player_position = spawn_position
	player_velocity = Vector2.ZERO
	_update_visual_positions()
	level_active = true


func _configure_palette() -> void:
	match episode_id:
		"mirror_walk":
			background.color = Color(0.98, 0.68, 0.83, 1.0)
			player_visual.color = Color(0.15, 0.03, 0.16, 1.0)
			title_label.text = "КОРИДОР БЕЗ ОТРАЖЕНИЯ"
		"pink_teeth":
			background.color = Color(0.84, 0.35, 0.72, 1.0)
			player_visual.color = Color(1.0, 0.92, 0.98, 1.0)
			title_label.text = "РОЗОВЫЕ ЗУБЫ ГОРОДА"
		"assembly_line":
			background.color = Color(0.96, 0.89, 0.72, 1.0)
			player_visual.color = Color(0.45, 0.03, 0.2, 1.0)
			title_label.text = "КОНВЕЙЕР ПРАВИЛЬНЫХ ДЕТАЛЕЙ"
		_:
			background.color = Color(0.24, 0.05, 0.35, 1.0)
			player_visual.color = Color(0.96, 0.75, 0.18, 1.0)
			title_label.text = "ЗАПАСНАЯ ИГРА: %s" % episode_id.replace("_", " ").to_upper()
	goal_visual.color = Color(0.1, 0.95, 0.75, 1.0)
	secret_visual.color = Color(1.0, 0.08, 0.72, 1.0)


func _build_layout(viewport_size: Vector2) -> void:
	for node: ColorRect in platform_nodes:
		node.queue_free()
	platform_nodes.clear()
	platforms.clear()

	var width: float = viewport_size.x
	var height: float = viewport_size.y
	var ground_y: float = height - 86.0
	spawn_position = Vector2(54.0, ground_y - PLAYER_SIZE.y)
	_add_platform(Rect2(0.0, ground_y, width * 0.30, 30.0))

	match episode_id:
		"mirror_walk":
			_add_platform(Rect2(width * 0.26, ground_y - 82.0, width * 0.16, 24.0))
			_add_platform(Rect2(width * 0.46, ground_y - 155.0, width * 0.15, 24.0))
			_add_platform(Rect2(width * 0.66, ground_y - 98.0, width * 0.15, 24.0))
			_add_platform(Rect2(width * 0.84, ground_y - 190.0, width * 0.16, 24.0))
			secret_rect = Rect2(width * 0.50, ground_y - 205.0, 22.0, 22.0)
			goal_rect = Rect2(width * 0.92, ground_y - 242.0, 46.0, 52.0)
		"pink_teeth":
			_add_platform(Rect2(width * 0.24, ground_y - 128.0, width * 0.12, 26.0))
			_add_platform(Rect2(width * 0.40, ground_y - 42.0, width * 0.13, 26.0))
			_add_platform(Rect2(width * 0.57, ground_y - 174.0, width * 0.12, 26.0))
			_add_platform(Rect2(width * 0.73, ground_y - 72.0, width * 0.11, 26.0))
			_add_platform(Rect2(width * 0.88, ground_y - 145.0, width * 0.12, 26.0))
			secret_rect = Rect2(width * 0.61, ground_y - 224.0, 22.0, 22.0)
			goal_rect = Rect2(width * 0.93, ground_y - 197.0, 46.0, 52.0)
		"assembly_line":
			_add_platform(Rect2(width * 0.22, ground_y - 70.0, width * 0.13, 24.0))
			_add_platform(Rect2(width * 0.38, ground_y - 140.0, width * 0.12, 24.0))
			_add_platform(Rect2(width * 0.54, ground_y - 210.0, width * 0.12, 24.0))
			_add_platform(Rect2(width * 0.69, ground_y - 140.0, width * 0.12, 24.0))
			_add_platform(Rect2(width * 0.84, ground_y - 70.0, width * 0.16, 24.0))
			secret_rect = Rect2(width * 0.57, ground_y - 260.0, 22.0, 22.0)
			goal_rect = Rect2(width * 0.93, ground_y - 122.0, 46.0, 52.0)
		_:
			_add_platform(Rect2(width * 0.25, ground_y - 90.0, width * 0.18, 24.0))
			_add_platform(Rect2(width * 0.48, ground_y - 185.0, width * 0.16, 24.0))
			_add_platform(Rect2(width * 0.70, ground_y - 105.0, width * 0.15, 24.0))
			_add_platform(Rect2(width * 0.88, ground_y - 165.0, width * 0.12, 24.0))
			secret_rect = Rect2(width * 0.52, ground_y - 235.0, 22.0, 22.0)
			goal_rect = Rect2(width * 0.93, ground_y - 217.0, 46.0, 52.0)

	secret_visual.position = secret_rect.position
	secret_visual.size = secret_rect.size
	secret_visual.show()
	goal_visual.position = goal_rect.position
	goal_visual.size = goal_rect.size


func _add_platform(rect: Rect2) -> void:
	platforms.append(rect)
	var visual: ColorRect = ColorRect.new()
	visual.position = rect.position
	visual.size = rect.size
	visual.color = Color(0.18, 0.025, 0.2, 0.92)
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_root.add_child(visual)
	world_root.move_child(visual, 1)
	platform_nodes.append(visual)


func _process(delta: float) -> void:
	if not level_active:
		return

	var keyboard_axis: float = Input.get_axis("move_left", "move_right")
	var touch_axis: float = float(move_right_pressed) - float(move_left_pressed)
	var axis: float = touch_axis if absf(touch_axis) > 0.01 else keyboard_axis
	player_velocity.x = axis * MOVE_SPEED

	if (Input.is_action_just_pressed("jump") or jump_requested) and grounded:
		player_velocity.y = -JUMP_SPEED
		grounded = false
	jump_requested = false
	player_velocity.y += GRAVITY * delta

	player_position.x += player_velocity.x * delta
	player_position.x = clampf(player_position.x, 0.0, maxf(0.0, world_root.size.x - PLAYER_SIZE.x))

	var previous_bottom: float = player_position.y + PLAYER_SIZE.y
	player_position.y += player_velocity.y * delta
	grounded = false
	if player_velocity.y >= 0.0:
		for platform: Rect2 in platforms:
			var horizontal_overlap: bool = (
				player_position.x + PLAYER_SIZE.x > platform.position.x + 3.0
				and player_position.x < platform.end.x - 3.0
			)
			var new_bottom: float = player_position.y + PLAYER_SIZE.y
			if horizontal_overlap and previous_bottom <= platform.position.y + 8.0 and new_bottom >= platform.position.y:
				player_position.y = platform.position.y - PLAYER_SIZE.y
				player_velocity.y = 0.0
				grounded = true
				break

	if player_position.y > world_root.size.y + 90.0:
		_reset_player()

	var player_rect: Rect2 = Rect2(player_position, PLAYER_SIZE)
	if secret_visual.visible and player_rect.intersects(secret_rect):
		var secret_id: String = "%s_hidden_tear" % episode_id
		if not local_secrets.has(secret_id):
			local_secrets.append(secret_id)
		secret_visual.hide()
		secret_flash.emit(secret_id)

	if player_rect.intersects(goal_rect):
		_reach_goal()

	_update_visual_positions()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			_exit_level()


func _reach_goal() -> void:
	if not level_active:
		return
	level_active = false
	branch_panel = PanelContainer.new()
	branch_panel.anchor_left = 0.18
	branch_panel.anchor_top = 0.22
	branch_panel.anchor_right = 0.82
	branch_panel.anchor_bottom = 0.78
	branch_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	world_root.add_child(branch_panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	branch_panel.add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	var label: Label = Label.new()
	label.text = "Перед выходом мир требует объяснить, что именно ты здесь исправил."
	label.add_theme_font_size_override("font_size", 23)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	var human_button: Button = Button.new()
	human_button.text = "Ничего. Я просто дошёл до конца."
	human_button.custom_minimum_size = Vector2(0.0, 58.0)
	human_button.pressed.connect(_finish_level.bind("human"))
	box.add_child(human_button)
	var function_button: Button = Button.new()
	function_button.text = "Я нашёл правильный маршрут и удалил лишние детали."
	function_button.custom_minimum_size = Vector2(0.0, 58.0)
	function_button.pressed.connect(_finish_level.bind("function"))
	box.add_child(function_button)


func _finish_level(branch_id: String) -> void:
	completed.emit(episode_id, branch_id, local_secrets, is_memory_replay, is_backup)
	queue_free()


func _exit_level() -> void:
	if not is_inside_tree():
		return
	exited.emit(episode_id, is_memory_replay)
	queue_free()


func _reset_player() -> void:
	player_position = spawn_position
	player_velocity = Vector2.ZERO


func _update_visual_positions() -> void:
	player_visual.position = player_position


func _set_left(value: bool) -> void:
	move_left_pressed = value


func _set_right(value: bool) -> void:
	move_right_pressed = value


func _request_jump() -> void:
	jump_requested = true
