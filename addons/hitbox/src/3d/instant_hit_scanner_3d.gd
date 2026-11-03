@tool

## Casts rays in the physics step after [method shoot] is called.
## Each ray stops at its first physical collision.
class_name InstantHitScanner3D
extends HitScanner3D

# ---[ Types ]---


## Captures the ray segments of one shot at firing time.
class ShotState:
	extends RefCounted

	var origins: Array[Vector3] = []
	var directions: Array[Vector3] = []
	var travel_distance: float = 0.0
	var context: HitScanner3D.ShotContext = HitScanner3D.ShotContext.new()


# ---[ Private Variables ]---

## Shots waiting for their physics queries.
var _pending_shots: Array[ShotState] = []

# ---[ Public Methods ]---


## Queues a shot for the next physics tick.
## Muzzle transforms, spread, and range are captured when shooting.
func scan() -> void:
	if Engine.is_editor_hint():
		return

	var shot: ShotState = ShotState.new()
	shot.travel_distance = max_travel_distance

	for i in num_rays:
		shot.origins.append(global_position)
		shot.directions.append(_random_ray_direction_in_muzzle_cone())

	_pending_shots.append(shot)

# ---[ Node Methods ]---


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _pending_shots.is_empty():
		return

	# Move pending work to a local batch first. Shots submitted from hit
	# callbacks are processed on the following physics tick.
	var shots: Array[ShotState] = _pending_shots
	_pending_shots = []

	for shot: ShotState in shots:
		_process_shot(shot)

# ---[ Private Methods ]---


## Resolves all rays for one queued shot in the physics step.
func _process_shot(shot: ShotState) -> void:
	for i in shot.directions.size():
		var origin: Vector3 = shot.origins[i]
		var direction: Vector3 = shot.directions[i]
		var result: Dictionary = _cast_segment(origin, origin + direction * shot.travel_distance)

		_process_hit(result, direction, shot.context)
