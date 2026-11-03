extends GutTest

class StubHitEffect2D:
	extends HitEffect2D

	var effect_name: String

	func _init(name: String = "") -> void:
		effect_name = name


class StubHitEffectHandler2D:
	extends HitEffectHandler2D

	var handled_effects: Array[HitEffect2D] = []
	var handled_params: HitParams2D
	var handle_count: int = 0
	var should_process: bool = true

	func _handle_hit(effects: Array[HitEffect2D], params: HitParams2D) -> bool:
		handled_effects.assign(effects)
		handled_params = params
		handle_count += 1
		return should_process


const HURT_AREA_LAYER := 1 << 8


func test_hurt_area_uses_ninth_collision_layer() -> void:
	assert_eq(HurtArea2D.COLLISION_LAYER_NUMBER, 9)
	assert_eq(HurtArea2D.COLLISION_LAYER, 1 << 8)


func test_receive_hit_combines_source_and_local_effects() -> void:
	var hurt_area := HurtArea2D.new()
	var handler := StubHitEffectHandler2D.new()
	var source_effect := StubHitEffect2D.new("source")
	var local_effect := StubHitEffect2D.new("local")

	hurt_area.effects = [local_effect]
	hurt_area.hit_effect_handlers = [handler]

	add_child_autofree(hurt_area)
	add_child_autofree(handler)
	watch_signals(hurt_area)

	var params := _make_params()
	params.source_effects = [source_effect]

	assert_true(hurt_area.receive_hit(params))
	assert_eq(handler.handled_effects.size(), 2)
	assert_same(handler.handled_effects[0], source_effect)
	assert_same(handler.handled_effects[1], local_effect)
	assert_same(handler.handled_params, params)
	assert_signal_emitted(hurt_area, "impact")


func test_receive_hit_returns_false_without_handlers() -> void:
	var hurt_area := HurtArea2D.new()
	add_child_autofree(hurt_area)

	assert_false(hurt_area.receive_hit(_make_params()))


func test_receive_hit_ignores_disabled_handlers() -> void:
	var hurt_area := HurtArea2D.new()
	var handler := StubHitEffectHandler2D.new()
	handler.enabled = false
	hurt_area.hit_effect_handlers = [handler]

	add_child_autofree(hurt_area)
	add_child_autofree(handler)
	watch_signals(hurt_area)

	assert_false(hurt_area.receive_hit(_make_params()))
	assert_eq(handler.handled_effects.size(), 0)
	assert_signal_not_emitted(hurt_area, "impact")


func test_get_effective_hurt_area_returns_self_without_proxy() -> void:
	var hurt_area := HurtArea2D.new()
	add_child_autofree(hurt_area)

	assert_same(hurt_area.get_effective_hurt_area(), hurt_area)


func test_get_effective_hurt_area_follows_proxy_chain() -> void:
	var first := HurtArea2D.new()
	var second := HurtArea2D.new()
	var target := HurtArea2D.new()

	first.proxy_hurt_area = second
	second.proxy_hurt_area = target

	add_child_autofree(first)
	add_child_autofree(second)
	add_child_autofree(target)

	assert_same(first.get_effective_hurt_area(), target)


func test_receive_hit_redirects_to_effective_hurt_area_when_respected() -> void:
	var target := HurtArea2D.new()
	var target_handler := StubHitEffectHandler2D.new()
	target.hit_effect_handlers = [target_handler]

	var proxy := HurtArea2D.new()
	var proxy_handler := StubHitEffectHandler2D.new()
	proxy.hit_effect_handlers = [proxy_handler]
	proxy.proxy_hurt_area = target

	add_child_autofree(target)
	add_child_autofree(proxy)
	add_child_autofree(target_handler)
	add_child_autofree(proxy_handler)
	watch_signals(target)
	watch_signals(proxy)

	var params := _make_params()
	params.proxy_process_mode = ProxyHurtAreaProcess.Mode.RESPECT

	assert_true(proxy.receive_hit(params))
	assert_eq(target_handler.handle_count, 1)
	assert_eq(proxy_handler.handle_count, 0)
	assert_signal_emitted(target, "impact")
	assert_signal_not_emitted(proxy, "impact")


func test_receive_hit_uses_proxy_effects_when_proxies_are_ignored() -> void:
	var target := HurtArea2D.new()
	var target_handler := StubHitEffectHandler2D.new()
	target.hit_effect_handlers = [target_handler]

	var proxy := HurtArea2D.new()
	var proxy_handler := StubHitEffectHandler2D.new()
	proxy.hit_effect_handlers = [proxy_handler]
	proxy.proxy_hurt_area = target

	add_child_autofree(target)
	add_child_autofree(proxy)
	add_child_autofree(target_handler)
	add_child_autofree(proxy_handler)
	watch_signals(target)
	watch_signals(proxy)

	var params := _make_params()
	params.proxy_process_mode = ProxyHurtAreaProcess.Mode.IGNORE

	assert_true(proxy.receive_hit(params))
	assert_eq(target_handler.handle_count, 0)
	assert_eq(proxy_handler.handle_count, 1)
	assert_signal_not_emitted(target, "impact")
	assert_signal_emitted(proxy, "impact")


func test_hit_area_calculates_direction_to_hurt_area() -> void:
	var hit_area := HitArea2D.new()
	hit_area.effects = [StubHitEffect2D.new("hit")]
	hit_area.hit_direction_mode = HitArea2D.HitDirectionMode.HIT_AREA_TO_HURT_AREA
	hit_area.collision_mask = HURT_AREA_LAYER
	hit_area.monitoring = true
	hit_area.add_child(_make_collision_shape(Vector2(10.0, 10.0)))

	var hurt_area := HurtArea2D.new()
	var handler := StubHitEffectHandler2D.new()
	var hurt_effect := StubHitEffect2D.new("hurt")
	hurt_area.effects = [hurt_effect]
	hurt_area.hit_effect_handlers = [handler]
	hurt_area.collision_layer = HURT_AREA_LAYER
	hurt_area.monitorable = true
	hurt_area.add_child(_make_collision_shape(Vector2.ONE))

	add_child_autofree(hit_area)
	add_child_autofree(hurt_area)
	add_child_autofree(handler)
	hurt_area.global_position = Vector2(2.0, 0.0)

	var impacts: Array[ImpactData2D] = []
	var impact_handler := func(impact_data: ImpactData2D) -> void:
		impacts.append(impact_data)
	hit_area.impact.connect(impact_handler)

	await wait_physics_frames(3)

	assert_eq(impacts.size(), 1)
	assert_eq(handler.handle_count, 1)
	assert_eq(handler.handled_effects.size(), 2)
	assert_same(handler.handled_effects[0], hit_area.effects[0])
	assert_same(handler.handled_effects[1], hurt_effect)
	assert_eq(impacts[0].direction, Vector2.RIGHT)
	assert_eq(impacts[0].position, Vector2(2.0, 0.0))

	hit_area.impact.disconnect(impact_handler)


func _make_params() -> HitParams2D:
	var params := HitParams2D.new()
	params.impact_data = ImpactData2D.new()
	params.source_effects = []
	return params


func _make_collision_shape(size: Vector2) -> CollisionShape2D:
	var collision_shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	collision_shape.shape = box
	return collision_shape
