@tool

## Spawns [BallisticRayFollower3D] instances when a [BallisticHitScanner3D] casts rays.
class_name BallisticRayFollowerSpawner3D
extends Node

# ---[ Inspector Properties ]---

## The ballistic hit scanner to listen to.
@export var ballistic_hit_scanner: BallisticHitScanner3D:
	set(value):
		ballistic_hit_scanner = value
		update_configuration_warnings()

## Scene to instantiate as a child of each follower.
@export var follower_child_scene: PackedScene:
	set(value):
		follower_child_scene = value
		update_configuration_warnings()

# ---[ Node Methods ]---


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []

	if not ballistic_hit_scanner:
		warnings.append("Ballistic Hit Scanner must be set.")

	if not follower_child_scene:
		warnings.append("Follower Child Scene must be set.")

	return warnings


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	ballistic_hit_scanner.ray_casted.connect(_on_ray_casted)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return

	ballistic_hit_scanner.ray_casted.disconnect(_on_ray_casted)

# ---[ Private Methods ]---


func _on_ray_casted(ray_state: BallisticHitScanner3D.RayState) -> void:
	var follower: BallisticRayFollower3D = BallisticRayFollower3D.new()

	get_tree().current_scene.add_child(follower)

	if follower_child_scene != null:
		var child: Node = follower_child_scene.instantiate()
		if child != null:
			follower.add_child(child)

	follower.follow_ray_state(ray_state)
