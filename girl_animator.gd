extends Node

@export_category("Head Tracking")
@export var head_turn_speed: float = 4.5
@export_range(0.0, 75.0, 1.0) var max_head_yaw_degrees: float = 38.0
@export var head_yaw_sign: float = 1.0
@export var anxiety_head_reference: float = 8.0
@export var boredom_head_reference: float = 6.0
@export var apathy_head_reference: float = 12.0
@export var anger_head_reference: float = 6.0

var girl: Node3D = null
var skeleton: Skeleton3D = null

var head_bone: int = -1
var head_base_rotation: Quaternion = Quaternion.IDENTITY
var current_head_yaw: float = 0.0



func _ready() -> void:
	girl = get_parent() as Node3D
	if girl == null:
		return

	call_deferred("_setup_rig")


func _process(delta: float) -> void:
	if girl == null or skeleton == null or head_bone < 0:
		return

	var anxiety_value: float = float(girl.get("anxiety"))
	var boredom_value: float = float(girl.get("boredom"))
	var apathy_value: float = float(girl.get("apathy"))
	var anger_value: float = float(girl.get("anger"))

	var anxiety_factor: float = clampf(anxiety_value / maxf(anxiety_head_reference, 0.01), 0.0, 1.0)
	var boredom_factor: float = clampf(boredom_value / maxf(boredom_head_reference, 0.01), 0.0, 1.0)
	var apathy_factor: float = clampf(apathy_value / maxf(apathy_head_reference, 0.01), 0.0, 1.0)
	var anger_factor: float = clampf(anger_value / maxf(anger_head_reference, 0.01), 0.0, 1.0)

	var target_yaw: float = 0.0
	var is_talking: bool = bool(girl.get("is_in_dialogue"))
	var player_variant: Variant = girl.get("dialogue_player")

	if is_talking and player_variant is Node3D:
		var player_node: Node3D = player_variant as Node3D
		if is_instance_valid(player_node):
			var to_player_world: Vector3 = player_node.global_position - girl.global_position
			to_player_world.y = 0.0

			if to_player_world.length_squared() > 0.001:
				# Визуальный forward этой FBX-модели направлен по +Z.
				var local_dir: Vector3 = girl.global_transform.basis.inverse() * to_player_world.normalized()
				target_yaw = atan2(local_dir.x, local_dir.z) * head_yaw_sign

				# Тревога/злость делают взгляд резче. Скука и апатия, наоборот,
				# заставляют девушку хуже удерживать взгляд на герое.
				var tracking_strength: float = 1.0
				tracking_strength += anxiety_factor * 0.12
				tracking_strength += anger_factor * 0.10
				tracking_strength -= boredom_factor * 0.38
				tracking_strength -= apathy_factor * 0.85
				tracking_strength = clampf(tracking_strength, 0.05, 1.15)
				target_yaw *= tracking_strength

				var effective_yaw_degrees: float = max_head_yaw_degrees
				effective_yaw_degrees += anxiety_factor * 5.0
				effective_yaw_degrees -= boredom_factor * 8.0
				effective_yaw_degrees -= apathy_factor * 14.0
				effective_yaw_degrees = clampf(effective_yaw_degrees, 12.0, 46.0)

				var max_yaw: float = deg_to_rad(effective_yaw_degrees)
				target_yaw = clampf(target_yaw, -max_yaw, max_yaw)

	var effective_turn_speed: float = head_turn_speed
	effective_turn_speed *= 1.0 + anxiety_factor * 0.45 + anger_factor * 0.35
	effective_turn_speed *= 1.0 - boredom_factor * 0.22
	effective_turn_speed *= 1.0 - apathy_factor * 0.78
	effective_turn_speed = maxf(effective_turn_speed, 0.35)

	current_head_yaw = lerp_angle(
		current_head_yaw,
		target_yaw,
		clampf(delta * effective_turn_speed, 0.0, 1.0)
	)

	var yaw_rotation: Quaternion = Quaternion(Vector3.UP, current_head_yaw)
	skeleton.set_bone_pose_rotation(
		head_bone,
		head_base_rotation * yaw_rotation
	)


func _setup_rig() -> void:
	skeleton = _find_skeleton_recursive(girl)
	if skeleton == null:
		push_warning("GirlAnimator: Skeleton3D не найден.")
		return

	head_bone = skeleton.find_bone("head")
	if head_bone >= 0:
		head_base_rotation = skeleton.get_bone_pose_rotation(head_bone)
	else:
		push_warning("GirlAnimator: кость head не найдена.")

	# Один раз ставим руки в спокойную позу.
	# Цели больше НЕ двигаются, поэтому никакого махания руками быть не должно.
	_setup_static_arm(
		"upper_arm.L",
		"hand.L",
		"LeftHandIdleTarget"
	)
	_setup_static_arm(
		"upper_arm.R",
		"hand.R",
		"RightHandIdleTarget"
	)


func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D

	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton_recursive(child)
		if found != null:
			return found

	return null


func _setup_static_arm(
	root_bone_name: String,
	tip_bone_name: String,
	target_name: String
) -> void:
	if skeleton == null:
		return

	var root_index: int = skeleton.find_bone(root_bone_name)
	var tip_index: int = skeleton.find_bone(tip_bone_name)
	var hips_index: int = skeleton.find_bone("hips")

	if root_index < 0 or tip_index < 0 or hips_index < 0:
		push_warning(
			"GirlAnimator: не найдена цепочка руки %s -> %s"
			% [root_bone_name, tip_bone_name]
		)
		return

	var shoulder: Vector3 = skeleton.get_bone_global_pose(root_index).origin
	var hand: Vector3 = skeleton.get_bone_global_pose(tip_index).origin
	var hips: Vector3 = skeleton.get_bone_global_pose(hips_index).origin
	var arm_length: float = shoulder.distance_to(hand)

	# Направление от центра таза к конкретному плечу.
	# Так левая и правая руки автоматически оказываются со своей стороны.
	var side: Vector3 = shoulder - hips
	side.y = 0.0
	if side.length_squared() < 0.001:
		side = Vector3.LEFT if root_bone_name.ends_with(".L") else Vector3.RIGHT
	else:
		side = side.normalized()

	# Кисть возле соответствующего бедра.
	# Поза чуть согнута, поэтому IK не попадает в нестабильную
	# полностью выпрямленную вертикальную цепочку.
	var target_position: Vector3 = hips
	target_position += side * arm_length * 0.24
	target_position.y -= arm_length * 0.10
	target_position.z += arm_length * 0.08

	var target: Node3D = Node3D.new()
	target.name = target_name
	target.position = target_position
	skeleton.add_child(target)

	var ik: SkeletonIK3D = SkeletonIK3D.new()
	ik.name = "StaticIK_" + root_bone_name
	ik.root_bone = StringName(root_bone_name)
	ik.tip_bone = StringName(tip_bone_name)
	ik.override_tip_basis = false
	ik.influence = 1.0
	skeleton.add_child(ik)

	ik.target_node = ik.get_path_to(target)
	ik.start()

