@tool

## Instantiates [member impact_scene] at impact positions reported by any of the
## [member impact_sources] nodes.
class_name ImpactSpawner3D
extends Node

# ---[ Inspector Properties ]---

## Nodes whose [code]impact[/code] signal is listened to. Each must expose
## [code]impact(impact_data: ImpactData3D)[/code], such as [HitScanner3D] or
## [HurtArea3D].
@export var impact_sources: Array[Node] = []:
	set(value):
		impact_sources = value
		update_configuration_warnings()

## Scene instantiated at each impact position. Its root must extend [Node3D].
@export var impact_scene: PackedScene:
	set(value):
		impact_scene = value
		update_configuration_warnings()

## Orients instantiated objects so their -Z axis points along the impact normal.
@export var align_with_hit_normal: bool = false

# ---[ Node Methods ]---


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []

	if impact_sources.is_empty():
		warnings.append("At least one impact source must be set.")

	for i: int in range(impact_sources.size()):
		var source: Node = impact_sources[i]

		if not is_instance_valid(source):
			warnings.append("Impact source %s (%s) is not a valid instance." % [source, i])
		elif not source.has_signal(&"impact"):
			warnings.append("Node at %s can't be used as an impact source." % [source.get_path()])

	if not impact_scene:
		warnings.append("Impact Scene must be set.")

	return warnings


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	for impact_source: Node in impact_sources:
		if not is_instance_valid(impact_source) or not impact_source.has_signal(&"impact"):
			continue

		if not impact_source.impact.is_connected(_on_impact):
			impact_source.impact.connect(_on_impact)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return

	for impact_source: Node in impact_sources:
		if not is_instance_valid(impact_source) or not impact_source.has_signal(&"impact"):
			continue

		if impact_source.impact.is_connected(_on_impact):
			impact_source.impact.disconnect(_on_impact)

# ---[ Private Methods ]---


func _on_impact(impact_data: ImpactData3D) -> void:
	var instance: Node = impact_scene.instantiate()
	var impact: Node3D = instance as Node3D
	if impact == null:
		push_error("ImpactSpawner3D at %s: impact_scene root must extend Node3D." % [get_path()])
		instance.free()
		return

	get_tree().current_scene.add_child(impact)
	impact.global_position = impact_data.position

	if align_with_hit_normal and not impact_data.normal.is_zero_approx():
		impact.global_basis = Basis(Quaternion(Vector3.FORWARD, impact_data.normal))
