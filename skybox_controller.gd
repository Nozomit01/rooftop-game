extends Node3D

@export var brightness: float = 1.25
@export var follow_camera: bool = true

var camera: Camera3D = null

func _ready() -> void:
	camera = get_viewport().get_camera_3d()
	call_deferred("_prepare_materials")


func _process(_delta: float) -> void:
	if follow_camera:
		if camera == null or not is_instance_valid(camera):
			camera = get_viewport().get_camera_3d()
		if camera != null:
			global_position = camera.global_position


func _prepare_materials() -> void:
	_apply_recursive(self)


func _apply_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh_instance.mesh != null:
			for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
				var material: Material = mesh_instance.get_active_material(surface_index)
				if material is BaseMaterial3D:
					var sky_material: BaseMaterial3D = (material as BaseMaterial3D).duplicate() as BaseMaterial3D
					sky_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					sky_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					sky_material.cull_mode = BaseMaterial3D.CULL_DISABLED
					sky_material.albedo_color = Color(brightness, brightness, brightness, 1.0)
					mesh_instance.set_surface_override_material(surface_index, sky_material)

	for child in node.get_children():
		_apply_recursive(child)
