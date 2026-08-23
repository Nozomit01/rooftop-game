extends StaticBody3D

@export var interaction_text: String = "Осмотреть"
@export var object_title: String = "Предмет"
@export_multiline var description_text: String = "Описание предмета."


func get_interaction_text() -> String:
	return interaction_text


func interact(player: Node) -> void:
	if player.has_method("open_text_window"):
		player.call("open_text_window", object_title, description_text)
