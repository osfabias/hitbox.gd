## Follows hit scan, aligning -Z with the ray's velocity.
class_name BallisticRayFollower3D
extends Node3D

# ---[ Private Variables ]---

var _followed_ray_state: BallisticHitScanner3D.RayState

# ---[ Public Methods ]---


func follow_ray_state(ray_state: BallisticHitScanner3D.RayState) -> void:
	_follow_ray_state(ray_state)

# ---[ Node Methods ]---


func _exit_tree() -> void:
	# If exiting tree before we unfollow the ray - unfollow it.
	if is_instance_valid(_followed_ray_state):
		_unfollow_ray_state()

# ---[ Private Methods ]---


func _follow_ray_state(ray_state: BallisticHitScanner3D.RayState) -> void:
	if is_instance_valid(_followed_ray_state):
		return

	_followed_ray_state = ray_state
	_followed_ray_state.advanced.connect(_update_position)
	_followed_ray_state.terminated.connect(_unfollow_ray_state)

	_update_position(_followed_ray_state)


func _unfollow_ray_state() -> void:
	_followed_ray_state.advanced.disconnect(_update_position)
	_followed_ray_state.terminated.disconnect(_unfollow_ray_state)

	_followed_ray_state = null

	queue_free()


func _update_position(ray_state: BallisticHitScanner3D.RayState) -> void:
	global_position = ray_state.position

	var velocity: Vector3 = ray_state.velocity
	if velocity.length_squared() <= 0.0001:
		return

	var direction: Vector3 = velocity.normalized()
	var up: Vector3 = Vector3.UP
	if absf(direction.dot(up)) > 0.999:
		up = Vector3.RIGHT
	look_at(global_position + direction, up)
