extends GutTest

const HURT_AREA_LAYER := 1 << 8


class StubHitEffectHandler2D:
	extends HitEffectHandler2D

	var handled_effects: Array[HitEffect2D] = []
	var handle_count: int = 0

	func _handle_hit(effects: Array[HitEffect2D], _params: HitParams2D) -> bool:
		handled_effects.assign(effects)
		handle_count += 1
		return true


func test_instant_scanner_hits_hurt_area() -> void:
	var handler := _make_handler()
	var hurt_area := _make_hurt_area(Vector2(0.0, -5.0), handler)
	var scanner := _make_scanner()
	await wait_physics_frames(2)

	watch_signals(scanner)
	watch_signals(hurt_area)

	scanner.scan()
	await wait_physics_frames(2)

	assert_signal_emitted(scanner, "impact")
	assert_signal_emitted(hurt_area, "impact")
	assert_eq(handler.handle_count, 1)


func test_instant_scanner_respects_collision_mask() -> void:
	var handler := _make_handler()
	_make_hurt_area(Vector2(0.0, -5.0), handler)
	var scanner := _make_scanner()
	scanner.collision_mask = 1
	await wait_physics_frames(2)

	watch_signals(scanner)

	scanner.scan()
	await wait_physics_frames(2)

	assert_signal_not_emitted(scanner, "impact")
	assert_eq(handler.handle_count, 0)


func test_instant_scanner_applies_effects_to_first_hurt_area_only() -> void:
	var handler := _make_handler()
	_make_hurt_area(Vector2(0.0, -5.0), handler)
	var scanner := _make_scanner()
	scanner.num_rays = 2
	scanner.hit_effect_application_mode = HitScanner2D.HitEffectsTargetMode.FIRST_HURT_AREA
	await wait_physics_frames(2)

	watch_signals(scanner)

	scanner.scan()
	await wait_physics_frames(2)

	assert_signal_emit_count(scanner, "impact", 2)
	assert_eq(handler.handle_count, 1)


func test_instant_scanner_applies_effects_to_every_hurt_area_by_default() -> void:
	var handler := _make_handler()
	_make_hurt_area(Vector2(0.0, -5.0), handler)
	var scanner := _make_scanner()
	scanner.num_rays = 2
	await wait_physics_frames(2)

	scanner.scan()
	await wait_physics_frames(2)

	assert_eq(handler.handle_count, 2)


func test_ballistic_scanner_hits_hurt_area() -> void:
	var handler := _make_handler()
	var hurt_area := _make_hurt_area(Vector2(0.0, -5.0), handler)
	var scanner := BallisticHitScanner2D.new()
	scanner.collision_mask = HURT_AREA_LAYER
	scanner.max_travel_distance = 20.0
	scanner.travel_speed = 100.0
	scanner.gravity = Vector2.ZERO
	scanner.spread_angle = 0.0
	scanner.num_rays = 1
	add_child_autofree(scanner)
	await wait_physics_frames(2)

	watch_signals(scanner)
	watch_signals(hurt_area)

	scanner.scan()
	await wait_physics_frames(8)

	assert_signal_emitted(scanner, "impact")
	assert_signal_emitted(hurt_area, "impact")
	assert_eq(handler.handle_count, 1)


func test_ballistic_scanner_emits_ray_casted() -> void:
	var scanner := BallisticHitScanner2D.new()
	scanner.max_travel_distance = 20.0
	scanner.spread_angle = 0.0
	scanner.num_rays = 2
	add_child_autofree(scanner)
	watch_signals(scanner)

	scanner.scan()

	assert_signal_emit_count(scanner, "ray_casted", 2)


func _make_scanner() -> InstantHitScanner2D:
	var scanner := InstantHitScanner2D.new()
	scanner.collision_mask = HURT_AREA_LAYER
	scanner.max_travel_distance = 20.0
	scanner.spread_angle = 0.0
	scanner.num_rays = 1
	add_child_autofree(scanner)
	return scanner


func _make_handler() -> StubHitEffectHandler2D:
	var handler := StubHitEffectHandler2D.new()
	add_child_autofree(handler)
	return handler


func _make_hurt_area(position: Vector2, handler: HitEffectHandler2D) -> HurtArea2D:
	var hurt_area := HurtArea2D.new()
	hurt_area.position = position
	hurt_area.collision_layer = HURT_AREA_LAYER
	hurt_area.collision_mask = 0
	hurt_area.monitoring = false
	hurt_area.monitorable = true
	hurt_area.hit_effect_handlers = [handler]

	var collision_shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2.ONE
	collision_shape.shape = box
	hurt_area.add_child(collision_shape)

	add_child_autofree(hurt_area)
	return hurt_area
