@abstract
@icon("../../icons/HitEffectHandler3D.svg")

## Handles a subset of hit effects for a [HurtArea3D].
##
## Concrete handlers implement [method _handle_hit] and sort the mixed effect
## list into their own typed arrays before processing.
class_name HitEffectHandler3D
extends Node

# ---[ Inspector Properties ]---

## Whether this handler processes received effects.
@export var enabled: bool = true

# ---[ Public Methods ]---


## Processes all effects applicable to this handler.
##
## Returns [code]true[/code] if any effect was processed. Disabled handlers
## ignore all effects.
func handle_hit(effects: Array[HitEffect3D], params: HitParams3D) -> bool:
	if not enabled:
		return false

	return _handle_hit(effects, params)

# ---[ Private Methods ]---


## Concrete implementation of [method handle_hit].
@abstract
func _handle_hit(_effects: Array[HitEffect3D], _params: HitParams3D) -> bool
