extends Area3D

@export var closed_interaction_text: String = "Открыть поясную сумку"
@export var opened_interaction_text: String = "Закрыть поясную сумку"
@export_range(45.0, 120.0, 1.0) var open_angle_degrees: float = 82.0

@onready var flap_hinge: Node3D = $FlapHinge
@onready var contents_root: Node3D = $Contents

var is_open: bool = false
var closed_hinge_rotation: Vector3 = Vector3.ZERO
var animation_tween: Tween = null


func _ready() -> void:
	closed_hinge_rotation = flap_hinge.rotation
	contents_root.hide()

	for slot in contents_root.get_children():
		if slot.has_method("set_item_available"):
			slot.call("set_item_available", false)


func get_interaction_text() -> String:
	if is_open:
		return opened_interaction_text

	return closed_interaction_text


func interact(player: Node) -> void:
	if player.has_method("toggle_waist_bag"):
		player.call("toggle_waist_bag", self)


func set_open(should_open: bool, inventory: Dictionary) -> void:
	var state_changed: bool = is_open != should_open
	is_open = should_open

	contents_root.visible = is_open
	refresh_contents(inventory)

	if state_changed:
		_animate_flap()


func refresh_contents(inventory: Dictionary) -> void:
	for slot in contents_root.get_children():
		if not slot.has_method("get_item_id") or not slot.has_method("set_item_available"):
			continue

		var item_id: String = str(slot.call("get_item_id"))
		var amount: int = 0

		if inventory.has(item_id):
			var item_data: Dictionary = inventory[item_id]
			amount = int(item_data.get("amount", 0))

		slot.call("set_item_available", is_open and amount > 0)


func _animate_flap() -> void:
	if animation_tween != null and animation_tween.is_valid():
		animation_tween.kill()

	var target_rotation: Vector3 = closed_hinge_rotation
	if is_open:
		# Поворачиваем крышку вокруг заднего края, как настоящую петлю.
		target_rotation.x -= deg_to_rad(open_angle_degrees)

	animation_tween = create_tween()
	animation_tween.set_trans(Tween.TRANS_QUAD)
	animation_tween.set_ease(Tween.EASE_OUT)
	animation_tween.tween_property(flap_hinge, "rotation", target_rotation, 0.28)
