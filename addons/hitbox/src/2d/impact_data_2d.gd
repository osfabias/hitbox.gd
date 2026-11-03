## Impact geometry carried by impact signals.
##
## [b]Note[/b]: properties must be set directly after construction.
class_name ImpactData2D
extends RefCounted

# ---[ Public Variables ]---

## World-space position of the impact.
var position: Vector2

## Impact direction.
var direction: Vector2

## World-space surface normal at the impact position.
var normal: Vector2
