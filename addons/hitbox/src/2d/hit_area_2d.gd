@tool
@icon("../../icons/HitArea2D.svg")

## A physical representation of an object that can hit other objects.
class_name HitArea2D
extends Area2D

# ---[ Types ]---

## Determines how hit direction calculated.
enum HitDirectionMode {
	## Normalized velocity vector of the closest [CharacterBody2D] or [RigidBody2D].
	BODY_VELOCITY,
	## Direction from this [HitArea2D]'s position to the [HurtArea2D]'s position.
	HIT_AREA_TO_HURT_AREA,
}

# ---[ Signals ]---

## Emitted when an impact was processed successfully.
signal impact(impact_data: ImpactData2D)

# ---[ Inspector Properties ]---

## Effects passed to the hurt area on hit.
@export var effects: Array[HitEffect2D] = []:
	set(value):
		effects = value
		update_configuration_warnings()

## List of ignored hurt areas.
@export var black_list: Array[HurtArea2D] = []

## Determines how hit direction calculated.
@export var hit_direction_mode: HitDirectionMode = HitDirectionMode.BODY_VELOCITY:
	set(value):
		hit_direction_mode = value
		_update_direction_calculator()
	get:
		return hit_direction_mode

## Determines how proxy hurt areas are processed.
@export var proxy_process_mode: ProxyHurtAreaProcess.Mode

# ---[ Private Variables ]---

## Returns hit direction.
var _hit_direction_calculator: Callable

## Maps overlapping hurt areas to their effective proxy target.
var _overlap_targets: Dictionary[HurtArea2D, HurtArea2D] = { }

## Number of overlapping hurt areas per effective proxy target.
var _overlap_counts: Dictionary[HurtArea2D, int] = { }

# ---[ Node Methods ]---


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []

	for i: int in range(effects.size()):
		if not is_instance_valid(effects[i]):
			warnings.append("Hit effect at index %d is not a valid instance." % i)

	return warnings


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	_update_direction_calculator()


func _exit_tree() -> void:
	if area_entered.is_connected(_on_area_entered):
		area_entered.disconnect(_on_area_entered)
	if area_exited.is_connected(_on_area_exited):
		area_exited.disconnect(_on_area_exited)

	_overlap_targets.clear()
	_overlap_counts.clear()

# ---[ Private Methods ]---


## Based on [member hit_direction_mode] sets [member _hit_direction_calculator]
func _update_direction_calculator() -> void:
	match hit_direction_mode:
		HitDirectionMode.BODY_VELOCITY:
			_hit_direction_calculator = _calc_body_velocity
		HitDirectionMode.HIT_AREA_TO_HURT_AREA:
			_hit_direction_calculator = _calc_hit_area_to_hurt_area


## Called each time other area enters this [Area2D].
func _on_area_entered(area: Area2D) -> void:
	# Skip area if it's not HurtArea2D
	if not area is HurtArea2D:
		return

	var hurt_area: HurtArea2D = area as HurtArea2D

	# Skip area if it's in the black list.
	if black_list.has(hurt_area):
		return

	# Record effective_hurt_area as overlapped
	var effective_hurt_area: HurtArea2D = hurt_area
	if proxy_process_mode == ProxyHurtAreaProcess.Mode.RESPECT:
		effective_hurt_area = hurt_area.get_effective_hurt_area()

	_overlap_targets[hurt_area] = effective_hurt_area

	var overlap_count: int = _overlap_counts.get(effective_hurt_area, 0)
	_overlap_counts[effective_hurt_area] = overlap_count + 1
	if overlap_count > 0:
		return

	# Build impact data. Overlap has no contact point, so the hurt area's
	# position is used as the best available approximation.
	var impact_data: ImpactData2D = ImpactData2D.new()
	impact_data.direction = _hit_direction_calculator.call(effective_hurt_area)
	impact_data.position = effective_hurt_area.global_position

	var params: HitParams2D = HitParams2D.new()
	params.impact_data = impact_data
	params.source_effects = effects
	params.proxy_process_mode = proxy_process_mode

	if effective_hurt_area.receive_hit(params):
		impact.emit(impact_data)


## Called each time other area exits this [Area2D].
func _on_area_exited(area: Area2D) -> void:
	if not area is HurtArea2D:
		return

	var hurt_area: HurtArea2D = area as HurtArea2D
	if not _overlap_targets.has(hurt_area):
		return

	var effective_hurt_area: HurtArea2D = _overlap_targets[hurt_area]
	_overlap_targets.erase(hurt_area)

	var overlap_count: int = _overlap_counts.get(effective_hurt_area, 0) - 1
	if overlap_count > 0:
		_overlap_counts[effective_hurt_area] = overlap_count
	else:
		_overlap_counts.erase(effective_hurt_area)


## Returns normalized velocity of the closest [CharacterBody2D] or [RigidBody2D].
func _calc_body_velocity(_hurt_area: HurtArea2D) -> Vector2:
	var node: Node = get_parent()
	while node:
		if node is CharacterBody2D:
			if node.velocity.length_squared() > 0.001:
				return node.velocity.normalized()
			return -node.global_transform.y.normalized()
		if node is RigidBody2D:
			if node.linear_velocity.length_squared() > 0.001:
				return node.linear_velocity.normalized()
			return -node.global_transform.y.normalized()
		node = node.get_parent()
	return -global_transform.y.normalized()


## Returns the direction from this [HitArea2D] to the [HurtArea2D].
func _calc_hit_area_to_hurt_area(hurt_area: HurtArea2D) -> Vector2:
	return (hurt_area.global_position - global_position).normalized()
