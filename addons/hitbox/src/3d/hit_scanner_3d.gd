@abstract
@tool
@icon("../../icons/HitScanner3D.svg")

## Shared raycast configuration, hit processing, and spread visualization.
## Extend this class to implement a ray travel model.
class_name HitScanner3D
extends Node3D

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
	var processed_hurt_areas: Array[HurtArea3D] = []


# ---[ Signals ]---

## Emitted whenever the ray hit anything, whether or not the collider is an
## eligible [HurtArea3D].
signal impact(impact_data: ImpactData3D)

# ---[ Inspector Properties ]---

## Physical collision layers checked by the raycast.
@export_flags_3d_physics var collision_mask: int = 1

## Effects applied to eligible hurt areas.
@export var effects: Array[HitEffect3D] = []:
	set(value):
		effects = value
		update_configuration_warnings()

## These hurt areas are transparent to raycasts.
@export var black_list: Array[HurtArea3D] = []

@export_range(0.1, 1000.0, 0.1, "suffix:m") var max_travel_distance: float = 20.0

## Cone half-angle, in radians (shown in degrees in the Inspector).
@export_range(0.0, 180.0, 0.001, "radians_as_degrees") var spread_angle: float = deg_to_rad(5.0)

@export_range(1, 16, 1, "suffix:rays") var num_rays: int = 1

## Determines how hit effects applied.
@export var hit_effect_application_mode: HitEffectsTargetMode = HitEffectsTargetMode.ALL_HURT_AREAS

## Determines how proxy hurt areas are processed.
@export var proxy_process_mode: ProxyHurtAreaProcess.Mode

# ---[ Private Variables ]---

var _debug_mesh_instance: MeshInstance3D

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

	_debug_mesh_instance = MeshInstance3D.new()
	_debug_mesh_instance.name = "SpreadConePreview"
	_debug_mesh_instance.mesh = ImmediateMesh.new()

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	_debug_mesh_instance.material_override = material
	add_child(_debug_mesh_instance)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or not is_instance_valid(_debug_mesh_instance):
		return

	var selected_nodes: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	var mesh: ImmediateMesh = _debug_mesh_instance.mesh as ImmediateMesh
	mesh.clear_surfaces()

	if self in selected_nodes:
		_draw_spread_cone(mesh)

# ---[ Private Methods ]---


## Casts a segment, ending at the actual collision point.
## Blacklisted hurt areas are excluded from the physics query entirely.
func _cast_segment(from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from,
		to,
		collision_mask,
	)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var exclusions: Array[RID] = []
	for hurt_area: HurtArea3D in black_list:
		if is_instance_valid(hurt_area):
			exclusions.append(hurt_area.get_rid())
	query.exclude = exclusions

	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return result


## Emits [signal impact] for any collider.
##
## Effects are applied to eligible hurt areas unless their effective hurt area
## was already processed during this shot, or the shot already processed a hurt
## area in [constant HitEffectsTargetMode.FIRST_HURT_AREA] mode. The impact
## signal is emitted for every collision regardless.
## Returns [code]true[/code] only if at least one hit effect processed the hit.
func _process_hit(result: Dictionary, direction: Vector3, context: ShotContext) -> bool:
	if result.is_empty():
		return false

	var impact_data: ImpactData3D = ImpactData3D.new()
	impact_data.direction = direction.normalized()
	impact_data.position = result.get("position", Vector3.ZERO)
	impact_data.normal = result.get("normal", Vector3.UP)

	var did_process: bool = false
	var collider: Object = result.get("collider")
	if not collider is HurtArea3D:
		return false

	var hurt_area: HurtArea3D = collider as HurtArea3D

	if not is_instance_valid(hurt_area) or (hurt_area in black_list):
		return false

	# Collision filtering and hurt-area targeting are independent masks.
	var should_process: bool = (
		hit_effect_application_mode != HitEffectsTargetMode.FIRST_HURT_AREA
		or not context.processed_a_hurt_area
	)

	# Get effective hurt area if proxies are respected
	if should_process and proxy_process_mode == ProxyHurtAreaProcess.Mode.RESPECT:
		var effective_hurt_area: HurtArea3D = hurt_area.get_effective_hurt_area()

		if not is_instance_valid(effective_hurt_area):
			should_process = false
		elif context.processed_hurt_areas.has(effective_hurt_area):
			should_process = false
		else:
			context.processed_hurt_areas.append(effective_hurt_area)
			hurt_area = effective_hurt_area

	if should_process:
		var params: HitParams3D = HitParams3D.new()
		params.impact_data = impact_data
		params.source_effects = effects
		params.proxy_process_mode = proxy_process_mode

		did_process = hurt_area.receive_hit(params)
		if did_process:
			context.processed_a_hurt_area = true

	impact.emit(impact_data)
	return did_process


## Picks directions uniformly over the solid angle of the spread cone.
func _random_ray_direction_in_muzzle_cone() -> Vector3:
	var forward: Vector3 = (-global_basis.z).normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD

	var helper: Vector3 = Vector3.RIGHT
	if absf(forward.dot(helper)) > 0.9:
		helper = Vector3.UP

	var u: Vector3 = forward.cross(helper).normalized()
	var v: Vector3 = forward.cross(u).normalized()
	var cone_angle: float = clampf(spread_angle, 0.0, PI / 2.0 - 0.001)
	var cos_theta: float = lerpf(cos(cone_angle), 1.0, randf())
	var sin_theta: float = sqrt(maxf(0.0, 1.0 - cos_theta * cos_theta))
	var phi: float = randf_range(0.0, TAU)

	return (forward * cos_theta + (u * cos(phi) + v * sin(phi)) * sin_theta).normalized()


## Editor-only wireframe visualization of the spread cone.
func _draw_spread_cone(mesh: ImmediateMesh) -> void:
	const SEGMENTS: int = 24
	const SIDE_STEP: int = 2
	var height: float = maxf(0.0, max_travel_distance)
	var angle: float = clampf(spread_angle, 0.0, PI / 2.0 - 0.001)
	var radius: float = tan(angle) * height
	var base_center: Vector3 = Vector3(0.0, 0.0, -height)
	var ring: Array[Vector3] = []

	for i: int in SEGMENTS:
		var a: float = TAU * float(i) / float(SEGMENTS)
		ring.append(base_center + Vector3(cos(a) * radius, sin(a) * radius, 0.0))

	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_set_color(Color.ORANGE)
	for i in SEGMENTS:
		mesh.surface_add_vertex(ring[i])
		mesh.surface_add_vertex(ring[(i + 1) % SEGMENTS])

	for i in range(0, SEGMENTS, SIDE_STEP):
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(ring[i])
	mesh.surface_end()
