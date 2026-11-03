## Follows hit scan, aligning -Y with the ray's velocity.
class_name BallisticRayFollower2D
extends Node2D

# ---[ Private Variables ]---

var _followed_ray_state: BallisticHitScanner2D.RayState

# ---[ Public Methods ]---


func follow_ray_state(ray_state: BallisticHitScanner2D.RayState) -> void:
	_follow_ray_state(ray_state)

# ---[ Node Methods ]---


func _exit_tree() -> void:
	# If exiting tree before we unfollow the ray - unfollow it.
	if is_instance_valid(_followed_ray_state):
		_unfollow_ray_state()

# ---[ Private Methods ]---


func _follow_ray_state(ray_state: BallisticHitScanner2D.RayState) -> void:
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


func _update_position(ray_state: BallisticHitScanner2D.RayState) -> void:
	global_position = ray_state.position

	var velocity: Vector2 = ray_state.velocity
	if velocity.length_squared() <= 0.0001:
		return

	global_rotation = velocity.angle() + PI / 2.0
