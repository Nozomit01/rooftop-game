extends Node

@export var render_scale: float = 0.5
@export var use_vertex_lighting: bool = true


func _ready() -> void:
	var viewport: Viewport = get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	viewport.scaling_3d_scale = render_scale
	call_deferred("_apply_scene_style")


func _apply_scene_style() -> void:
	var scene: Node = get_tree().current_scene
	if scene != null:
		_apply_node(scene)


func _apply_node(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
				var material: Material = mesh_instance.get_active_material(surface_index)
				if material is BaseMaterial3D:
					var styled: BaseMaterial3D = (material as BaseMaterial3D).duplicate() as BaseMaterial3D
					styled.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					if use_vertex_lighting:
						styled.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
					mesh_instance.set_surface_override_material(surface_index, styled)

	if node is DirectionalLight3D:
		var sun: DirectionalLight3D = node as DirectionalLight3D
		sun.light_angular_distance = 0.0

	for child: Node in node.get_children():
		_apply_node(child)
