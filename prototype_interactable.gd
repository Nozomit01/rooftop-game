extends Area3D

var action_id: String = ""
var prompt_text: String = "Взаимодействовать"
var director: Node = null
var enabled: bool = true


func configure(
	new_action_id: String,
	new_prompt_text: String,
	director_node: Node
) -> void:
	action_id = new_action_id
	prompt_text = new_prompt_text
	director = director_node


func get_interaction_text() -> String:
	return prompt_text


func interact(player: Node) -> void:
	if not enabled or director == null:
		return
	if director.has_method("handle_world_action"):
		director.call("handle_world_action", action_id, self, player)


func set_enabled(value: bool) -> void:
	enabled = value
	monitorable = value
	monitoring = value
	for child: Node in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not value


func set_focused(is_focused: bool) -> void:
	for child: Node in get_children():
		if child is MeshInstance3D:
			var mesh_instance: MeshInstance3D = child as MeshInstance3D
			if mesh_instance.material_override is StandardMaterial3D:
				var material: StandardMaterial3D = mesh_instance.material_override as StandardMaterial3D
				material.emission_enabled = is_focused
				material.emission = material.albedo_color * 0.5
				material.emission_energy_multiplier = 1.6 if is_focused else 0.0
