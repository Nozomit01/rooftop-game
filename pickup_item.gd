extends StaticBody3D

@export var interaction_text: String = "Взять предмет"
@export var item_id: String = "item"
@export var item_name: String = "Предмет"
@export_multiline var item_description: String = "Описание предмета."
@export_range(1, 100, 1) var amount: int = 1
@export var usable: bool = false

var was_taken: bool = false


func get_interaction_text() -> String:
	return interaction_text


func interact(player: Node) -> void:
	if was_taken or not player.has_method("add_item"):
		return

	was_taken = true
	player.call("add_item", item_id, item_name, item_description, amount, usable)

	if player.has_method("show_message"):
		player.call("show_message", "Предмет «%s» убран в поясную сумку." % item_name)

	queue_free()
