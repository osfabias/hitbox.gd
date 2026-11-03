## Impact geometry carried by impact signals.
##
## [b]Note[/b]: properties must be set directly after construction.
class_name ImpactData3D
extends RefCounted

# ---[ Public Variables ]---

## World-space position of the impact.
var position: Vector3

## Impact direction.
var direction: Vector3

## World-space surface normal at the impact position.
var normal: Vector3
