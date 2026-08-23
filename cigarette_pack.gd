extends StaticBody3D

@export var interaction_text: String = "Взять пачку сигарет"
@export_range(1, 100, 1) var cigarette_amount: int = 20

var was_taken: bool = false


func get_interaction_text() -> String:
	return interaction_text


func interact(player: Node) -> void:
	if was_taken:
		return

	was_taken = true

	if player.has_method("add_cigarettes"):
		player.call("add_cigarettes", cigarette_amount)

	queue_free()
