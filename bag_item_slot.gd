extends Area3D

@export var item_id: String = ""
@export var fallback_name: String = "Предмет"
@export var interaction_verb: String = "Использовать"
@export_range(1.0, 1.5, 0.01) var focus_scale_multiplier: float = 1.15

@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var is_available: bool = false
var base_scale: Vector3 = Vector3.ONE
var focus_tween: Tween = null


func _ready() -> void:
	base_scale = scale
	set_item_available(false)


func get_item_id() -> String:
	return item_id


func set_item_available(available: bool) -> void:
	is_available = available
	visible = available
	collision_shape.set_deferred("disabled", not available)

	if not available:
		set_focused(false)


func get_interaction_text() -> String:
	var player: Node = _find_player()
	var display_name: String = fallback_name
	var amount: int = 0

	if is_instance_valid(player):
		display_name = str(player.call("get_inventory_item_name", item_id))
		amount = int(player.call("get_inventory_item_amount", item_id))

	if amount > 1:
		return "%s: %s ×%d" % [interaction_verb, display_name, amount]

	return "%s: %s" % [interaction_verb, display_name]


func interact(player: Node) -> void:
	if is_available and player.has_method("use_bag_item"):
		player.call("use_bag_item", item_id)


func set_focused(focused: bool) -> void:
	if focus_tween != null and focus_tween.is_valid():
		focus_tween.kill()

	var target_scale: Vector3 = base_scale

	if focused and is_available:
		target_scale = base_scale * focus_scale_multiplier

	focus_tween = create_tween()
	focus_tween.set_trans(Tween.TRANS_QUAD)
	focus_tween.set_ease(Tween.EASE_OUT)
	focus_tween.tween_property(self, "scale", target_scale, 0.09)


func _find_player() -> Node:
	var node: Node = get_parent()

	while node != null:
		if node.has_method("get_inventory_item_amount"):
			return node

		node = node.get_parent()

	return null
