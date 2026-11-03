@tool
@icon("../../icons/HurtArea2D.svg")

## Physical representation of an object that can receive hits.
##
## Combines source and local [HitEffect2D]s, then delegates them to the
## configured [HitEffectHandler2D]s. Hit areas and scanners delegate hits here.
class_name HurtArea2D
extends Area2D

# ---[ Constants ]---

## Collision layer number for the [HurtArea2D]s.
const COLLISION_LAYER_NUMBER = 9

## Collision layer for the [HurtArea2D]s.
const COLLISION_LAYER = 1 << (COLLISION_LAYER_NUMBER - 1)

# ---[ Signals ]---

## Emitted after hit effects were successfully processed against this hurt area.
signal impact(impact_data: ImpactData2D)

# ---[ Inspector Properties ]---

## Effects applied to hits on this specific hurt area.
##
## Effects from the hit source are processed first, followed by these effects.
@export var effects: Array[HitEffect2D] = []:
	set(value):
		effects = value
		update_configuration_warnings()

## Handlers that process hit effects received by this area.
@export var hit_effect_handlers: Array[HitEffectHandler2D] = []:
	set(value):
		hit_effect_handlers = value
		update_configuration_warnings()

## Hurt area that processes hits received by this area.
##
## When set, hits are redirected to the effective hurt area and this area's
## [member effects] are ignored.
@export var proxy_hurt_area: HurtArea2D:
	set(value):
		proxy_hurt_area = value
		update_configuration_warnings()

# ---[ Node Methods ]---


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []

	for i: int in range(effects.size()):
		if not is_instance_valid(effects[i]):
			warnings.append("Hit effect at index %d is not a valid instance." % i)

	if hit_effect_handlers.is_empty():
		warnings.append("At least one hit effect handler must be set.")

	for i: int in range(hit_effect_handlers.size()):
		if not is_instance_valid(hit_effect_handlers[i]):
			warnings.append("Hit effect handler at index %d is not a valid instance." % i)

	if proxy_hurt_area == self:
		warnings.append("Proxy hurt area cannot reference this hurt area.")
	elif proxy_hurt_area != null and not is_instance_valid(proxy_hurt_area):
		warnings.append("Proxy hurt area is not a valid instance.")
	elif proxy_hurt_area and _has_proxy_cycle():
		warnings.append("Proxy hurt area forms a cycle.")

	return warnings

# ---[ Public Methods ]---


## Returns the final hurt area in the proxy chain, or this area when no proxy is
## set. Returns [code]null[/code] if the chain contains an invalid area or a
## cycle.
func get_effective_hurt_area() -> HurtArea2D:
	var visited: Array[HurtArea2D] = []
	var current: HurtArea2D = self

	while true:
		if not is_instance_valid(current):
			push_error("%s: invalid hurt area in proxy chain." % [get_path()])
			return null

		if current in visited:
			push_error("%s: proxy hurt area cycle detected." % [get_path()])
			return null

		visited.append(current)
		var next: HurtArea2D = current.proxy_hurt_area

		if next == null:
			return current

		if not is_instance_valid(next):
			push_error("%s: proxy hurt area is invalid." % [get_path()])
			return null

		current = next

	return current


## Processes a hit against this area.
func receive_hit(params: HitParams2D) -> bool:
	var effective_hurt_area: HurtArea2D = self
	if params.proxy_process_mode == ProxyHurtAreaProcess.Mode.RESPECT:
		effective_hurt_area = get_effective_hurt_area()

		if not is_instance_valid(effective_hurt_area):
			return false

		if effective_hurt_area != self:
			return effective_hurt_area.receive_hit(params)

	var all_effects: Array[HitEffect2D] = []
	all_effects.append_array(params.source_effects)
	all_effects.append_array(effects)

	var did_process: bool = false
	for handler: HitEffectHandler2D in hit_effect_handlers:
		if not is_instance_valid(handler):
			continue

		if handler.handle_hit(all_effects, params):
			did_process = true

	if not did_process:
		return false

	impact.emit(params.impact_data)
	return true

# ---[ Private Methods ]---


## Returns [code]true[/code] if the proxy chain contains a cycle.
func _has_proxy_cycle() -> bool:
	var visited: Array[HurtArea2D] = []
	var current: HurtArea2D = self

	while is_instance_valid(current):
		if current in visited:
			return true

		visited.append(current)
		current = current.proxy_hurt_area

	return false
