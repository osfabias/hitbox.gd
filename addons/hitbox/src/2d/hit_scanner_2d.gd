@abstract
@tool
@icon("../../icons/HitScanner2D.svg")

## Shared raycast configuration, hit processing, and spread visualization.
## Extend this class to implement a ray travel model.
class_name HitScanner2D
extends Node2D

# ---[ Types ]---

enum HitEffectsTargetMode {
	## Apply effects to every eligible ray hit.
	ALL_HURT_AREAS,
	## Apply effects to only the first successfully processed hurt area per shot.
	FIRST_HURT_AREA,
}


## Per-shot bookkeeping shared by scanner subclasses.
class ShotContext:
	extends RefCounted

	## Whether a hurt area was successfully processed during this shot.
	var processed_a_hurt_area: bool = false

	## Effective hurt areas already processed during this shot.
	var processed_hurt_areas: Array[HurtArea2D] = []


## Editor-only wireframe visualization of the spread cone.
class SpreadConePreview:
	extends Node2D

	var points: PackedVector2Array = []

	func _draw() -> void:
		if points.size() < 2:
			return

		draw_polyline(points, Color.ORANGE, -1.0, true)


# ---[ Signals ]---

## Emitted whenever the ray hit anything, whether or not the collider is an
## eligible [HurtArea2D].
signal impact(impact_data: ImpactData2D)

# ---[ Inspector Properties ]---

## Physical collision layers checked by the raycast.
@export_flags_2d_physics var collision_mask: int = 1

## Effects applied to eligible hurt areas.
@export var effects: Array[HitEffect2D] = []:
	set(value):
		effects = value
		update_configuration_warnings()

## These hurt areas are transparent to raycasts.
@export var black_list: Array[HurtArea2D] = []

@export_range(0.1, 1000.0, 0.1, "suffix:px") var max_travel_distance: float = 20.0

## Cone half-angle, in radians (shown in degrees in the Inspector).
@export_range(0.0, 180.0, 0.001, "radians_as_degrees") var spread_angle: float = deg_to_rad(5.0)

@export_range(1, 16, 1, "suffix:rays") var num_rays: int = 1

## Determines how hit effects applied.
@export var hit_effect_application_mode: HitEffectsTargetMode = HitEffectsTargetMode.ALL_HURT_AREAS

## Determines how proxy hurt areas are processed.
@export var proxy_process_mode: ProxyHurtAreaProcess.Mode

# ---[ Private Variables ]---

var _debug_preview: SpreadConePreview

# ---[ Public Methods ]---


## Implemented by concrete scanner subclasses.
@abstract
func scan() -> void

# ---[ Node Methods ]---


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []

	for i: int in range(effects.size()):
		if not is_instance_valid(effects[i]):
			warnings.append("Hit effect at index %d is not a valid instance." % i)

	return warnings


func _ready() -> void:
	if not Engine.is_editor_hint():
		return

	_debug_preview = SpreadConePreview.new()
	_debug_preview.name = "SpreadConePreview"
	add_child(_debug_preview)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or not is_instance_valid(_debug_preview):
		return

	var selected_nodes: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	if self in selected_nodes:
		_debug_preview.points = _build_spread_cone_points()
	else:
		_debug_preview.points = []

	_debug_preview.queue_redraw()

# ---[ Private Methods ]---


## Casts a segment, ending at the actual collision point.
## Blacklisted hurt areas are excluded from the physics query entirely.
func _cast_segment(from: Vector2, to: Vector2) -> Dictionary:
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		from,
		to,
		collision_mask,
	)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var exclusions: Array[RID] = []
	for hurt_area: HurtArea2D in black_list:
		if is_instance_valid(hurt_area):
			exclusions.append(hurt_area.get_rid())
	query.exclude = exclusions

	var result: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	return result


## Emits [signal impact] for any collider.
##
## Effects are applied to eligible hurt areas unless their effective hurt area
## was already processed during this shot, or the shot already processed a hurt
## area in [constant HitEffectsTargetMode.FIRST_HURT_AREA] mode. The impact
## signal is emitted for every collision regardless.
## Returns [code]true[/code] only if at least one hit effect processed the hit.
func _process_hit(result: Dictionary, direction: Vector2, context: ShotContext) -> bool:
	if result.is_empty():
		return false

	var impact_data: ImpactData2D = ImpactData2D.new()
	impact_data.direction = direction.normalized()
	impact_data.position = result.get("position", Vector2.ZERO)
	impact_data.normal = result.get("normal", Vector2.UP)

	var did_process: bool = false
	var collider: Object = result.get("collider")
	if not collider is HurtArea2D:
		return false

	var hurt_area: HurtArea2D = collider as HurtArea2D

	if not is_instance_valid(hurt_area) or (hurt_area in black_list):
		return false

	# Collision filtering and hurt-area targeting are independent masks.
	var should_process: bool = (
		hit_effect_application_mode != HitEffectsTargetMode.FIRST_HURT_AREA
		or not context.processed_a_hurt_area
	)

	# Get effective hurt area if proxies are respected
	if should_process and proxy_process_mode == ProxyHurtAreaProcess.Mode.RESPECT:
		var effective_hurt_area: HurtArea2D = hurt_area.get_effective_hurt_area()

		if not is_instance_valid(effective_hurt_area):
			should_process = false
		elif context.processed_hurt_areas.has(effective_hurt_area):
			should_process = false
		else:
			context.processed_hurt_areas.append(effective_hurt_area)
			hurt_area = effective_hurt_area

	if should_process:
		var params: HitParams2D = HitParams2D.new()
		params.impact_data = impact_data
		params.source_effects = effects
		params.proxy_process_mode = proxy_process_mode

		did_process = hurt_area.receive_hit(params)
		if did_process:
			context.processed_a_hurt_area = true

	impact.emit(impact_data)
	return did_process


## Picks a direction uniformly over the spread cone.
func _random_ray_direction_in_muzzle_cone() -> Vector2:
	var forward: Vector2 = (-global_transform.y).normalized()
	if forward.is_zero_approx():
		forward = Vector2.UP

	var cone_angle: float = clampf(spread_angle, 0.0, PI)
	return forward.rotated(randf_range(-cone_angle, cone_angle)).normalized()


## Builds local-space points for the editor-only spread cone outline.
func _build_spread_cone_points() -> PackedVector2Array:
	const SEGMENTS: int = 24
	var height: float = maxf(0.0, max_travel_distance)
	var angle: float = clampf(spread_angle, 0.0, PI)
	var points: PackedVector2Array = [Vector2.ZERO]

	points.append(Vector2.UP.rotated(-angle) * height)
	for i: int in range(1, SEGMENTS + 1):
		var a: float = lerpf(-angle, angle, float(i) / float(SEGMENTS))
		points.append(Vector2.UP.rotated(a) * height)
	points.append(Vector2.ZERO)

	return points
