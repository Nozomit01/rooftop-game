extends Area3D

@export var gaze_text: String = "саб 3 разраб дмитрий"
@export var forward_distance: float = 1.15
@export var side_offset: float = 0.55
@export var floor_offset: float = 0.05


func _ready() -> void:
    call_deferred("_place_by_spawn")


func get_gaze_text() -> String:
    return gaze_text


func _place_by_spawn() -> void:
    var player_node: CharacterBody3D = get_node_or_null("../player") as CharacterBody3D
    if player_node == null:
        return

    var forward: Vector3 = -player_node.global_transform.basis.z
    forward.y = 0.0
    forward = forward.normalized()

    var right: Vector3 = player_node.global_transform.basis.x
    right.y = 0.0
    right = right.normalized()

    var target: Vector3 = player_node.global_position + forward * forward_distance + right * side_offset
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

    var from: Vector3 = target + Vector3(0.0, 3.0, 0.0)
    var to: Vector3 = target - Vector3(0.0, 5.0, 0.0)
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
    query.collide_with_areas = false
    query.exclude = [player_node.get_rid()]
    var hit: Dictionary = space_state.intersect_ray(query)

    if not hit.is_empty():
        var floor_position: Vector3 = hit["position"]
        global_position = floor_position + Vector3(0.0, floor_offset, 0.0)
    else:
        global_position = Vector3(target.x, player_node.global_position.y + floor_offset, target.z)

    rotation = Vector3.ZERO
