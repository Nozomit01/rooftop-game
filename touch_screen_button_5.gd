extends TouchScreenButton

@export var margin_right: float = 60.0
@export var margin_bottom: float = 60.0
@export var button_radius: float = 70.0


func _ready() -> void:
	get_viewport().size_changed.connect(_update_position)
	_update_position()


func _update_position() -> void:
	var screen_size: Vector2 = get_viewport_rect().size

	position = Vector2(
		screen_size.x - margin_right - button_radius,
		screen_size.y - margin_bottom - button_radius
	)
