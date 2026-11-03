@tool

## Simulates rays with velocity and gravity on physics ticks.
## Each ray stops at its first physical collision.
class_name BallisticHitScanner2D
extends HitScanner2D

# ---[ Types ]---


class ShotState:
	extends RefCounted
	var context: HitScanner2D.ShotContext = HitScanner2D.ShotContext.new()


class RayState:
	extends RefCounted

	signal advanced(ray_state: RayState)

	signal terminated()

	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var travel_distance_left: float = 0.0
	var shot: ShotState

# ---[ Signals ]---

signal ray_casted(ray_state: RayState)

# ---[ Inspector Properties ]---

## Initial travel speed in pixels per second.
@export_range(0.1, 999.0, 0.1, "suffix:px/s") var travel_speed: float = 20.0

## Speed drop rate.
@export_range(0.0, 1.0, 0.0001) var air_drag: float = 0.0001

## Acceleration in world units per second squared.
@export var gravity: Vector2 = Vector2.ZERO

# ---[ Private Variables ]---

var _active_ray_states: Array[RayState] = []

# ---[ Public Methods ]---


## Spawns rays. Rays advance during subsequent physics ticks.
func scan() -> void:
	if Engine.is_editor_hint():
		return

	var shot: ShotState = ShotState.new()
	for i in num_rays:
		var ray: RayState = RayState.new()
		ray.position = global_position
		ray.velocity = _random_ray_direction_in_muzzle_cone() * travel_speed
		ray.travel_distance_left = max_travel_distance
		ray.shot = shot
		_active_ray_states.append(ray)

		ray_casted.emit(ray)

# ---[ Node Methods ]---


func _exit_tree() -> void:
	# Followers hold references to ray states, so without an explicit
	# termination they would never be freed when the scanner goes away.
	for ray: RayState in _active_ray_states:
		ray.terminated.emit()
	_active_ray_states.clear()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	# Reverse iteration makes in-place removals safe.
	for i in range(_active_ray_states.size() - 1, -1, -1):
		var ray: RayState = _active_ray_states[i]
		if _advance_ray(ray, delta):
			ray.terminated.emit()
			_active_ray_states.remove_at(i)

# ---[ Private Methods ]---


## Returns true when a ray has terminated or exhausted its range.
func _advance_ray(ray: RayState, delta: float) -> bool:
	if ray.travel_distance_left <= 0.0:
		return true

	var displacement: Vector2 = ray.velocity * delta + 0.5 * gravity * delta * delta
	var step_length: float = displacement.length()
	# A ray that can no longer move is spent - terminate it so followers
	# and their trails are freed instead of lingering forever.
	if step_length <= 0.000001:
		return true

	var direction: Vector2 = displacement / step_length
	var allowed_length: float = minf(step_length, ray.travel_distance_left)
	var to: Vector2 = ray.position + direction * allowed_length
	var result: Dictionary = _cast_segment(ray.position, to)
	var end_position: Vector2 = result.get("position", to)
	var travelled: float = ray.position.distance_to(end_position)

	ray.position = end_position
	ray.travel_distance_left = maxf(0.0, ray.travel_distance_left - travelled)

	# Collision terminates the ray, whether or not it hit a HurtArea2D.
	if not result.is_empty():
		_process_hit(result, direction, ray.shot.context)
		# Let followers snap to the final position before terminating.
		ray.advanced.emit(ray)
		return true

	ray.velocity += gravity * delta
	ray.velocity = ray.velocity.lerp(Vector2.ZERO, air_drag * delta)

	ray.advanced.emit(ray)

	return ray.travel_distance_left <= 0.0
