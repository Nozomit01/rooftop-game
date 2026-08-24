extends Node3D

# В присланном FBX есть скелет Mixamo и одна анимация ходьбы.
# Здесь же принудительно назначается оригинальная PSX-текстура, потому что
# FBX хранит старый абсолютный путь с компьютера автора и Godot на Android
# иногда импортирует материал белым.

@export var walk_speed_threshold: float = 0.15
@export var character_texture_path: String = "res://models/player/MaleWja.jpg"

var animation_player: AnimationPlayer = null
var walk_animation: StringName = &""
var body: CharacterBody3D = null
var character_material: StandardMaterial3D = null


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	_apply_character_texture()
	animation_player = _find_animation_player(self)
	walk_animation = _find_walk_animation()

	if animation_player != null and walk_animation != &"":
		var animation: Animation = animation_player.get_animation(walk_animation)
		if animation != null:
			animation.loop_mode = Animation.LOOP_LINEAR

	_set_idle_pose()


func _process(_delta: float) -> void:
	if body == null or animation_player == null or walk_animation == &"":
		return

	var horizontal_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
	if body.is_on_floor() and horizontal_speed > walk_speed_threshold:
		if animation_player.current_animation != walk_animation or not animation_player.is_playing():
			animation_player.play(walk_animation, 0.12)
	else:
		_set_idle_pose()


func _apply_character_texture() -> void:
	var loaded_texture: Resource = load(character_texture_path)
	var texture: Texture2D = loaded_texture as Texture2D
	if texture == null:
		push_warning("Не удалось загрузить текстуру персонажа: %s" % character_texture_path)
		return

	character_material = StandardMaterial3D.new()
	character_material.albedo_texture = texture
	character_material.roughness = 0.9
	_apply_material_recursive(self)


func _apply_material_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		mesh_instance.material_override = character_material
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	for child in node.get_children():
		_apply_material_recursive(child)


func _set_idle_pose() -> void:
	if animation_player == null or walk_animation == &"":
		return

	if animation_player.current_animation != walk_animation:
		animation_player.play(walk_animation)
	animation_player.seek(0.0, true)
	animation_player.pause()


func _find_walk_animation() -> StringName:
	if animation_player == null:
		return &""

	var fallback: StringName = &""
	for animation_name in animation_player.get_animation_list():
		if animation_name == &"RESET":
			continue
		if fallback == &"":
			fallback = animation_name
		var lowered: String = str(animation_name).to_lower()
		if lowered.contains("walk") or lowered.contains("mixamo"):
			return animation_name

	return fallback


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer

	for child in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found

	return null
