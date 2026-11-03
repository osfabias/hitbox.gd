extends GutTest

class StubHitEffect3D:
	extends HitEffect3D

	var effect_name: String

	func _init(name: String = "") -> void:
		effect_name = name


class StubHitEffectHandler3D:
	extends HitEffectHandler3D

	var handled_effects: Array[HitEffect3D] = []
	var handled_params: HitParams3D
	var handle_count: int = 0
	var should_process: bool = true

	func _handle_hit(effects: Array[HitEffect3D], params: HitParams3D) -> bool:
		handled_effects.assign(effects)
		handled_params = params
		handle_count += 1
		return should_process


func test_receive_hit_combines_source_and_local_effects() -> void:
	var hurt_area := HurtArea3D.new()
	var handler := StubHitEffectHandler3D.new()
	var source_effect := StubHitEffect3D.new("source")
	var local_effect := StubHitEffect3D.new("local")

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
	var hurt_area := HurtArea3D.new()
	add_child_autofree(hurt_area)

	assert_false(hurt_area.receive_hit(_make_params()))


func test_receive_hit_ignores_disabled_handlers() -> void:
	var hurt_area := HurtArea3D.new()
	var handler := StubHitEffectHandler3D.new()
	handler.enabled = false
	hurt_area.hit_effect_handlers = [handler]

	add_child_autofree(hurt_area)
	add_child_autofree(handler)
	watch_signals(hurt_area)

	assert_false(hurt_area.receive_hit(_make_params()))
	assert_eq(handler.handled_effects.size(), 0)
	assert_signal_not_emitted(hurt_area, "impact")


func test_get_effective_hurt_area_returns_self_without_proxy() -> void:
	var hurt_area := HurtArea3D.new()
	add_child_autofree(hurt_area)

	assert_same(hurt_area.get_effective_hurt_area(), hurt_area)


func test_get_effective_hurt_area_follows_proxy_chain() -> void:
	var first := HurtArea3D.new()
	var second := HurtArea3D.new()
	var target := HurtArea3D.new()

	first.proxy_hurt_area = second
	second.proxy_hurt_area = target

	add_child_autofree(first)
	add_child_autofree(second)
	add_child_autofree(target)

	assert_same(first.get_effective_hurt_area(), target)


func test_receive_hit_redirects_to_effective_hurt_area_when_respected() -> void:
	var target := HurtArea3D.new()
	var target_handler := StubHitEffectHandler3D.new()
	target.hit_effect_handlers = [target_handler]

	var proxy := HurtArea3D.new()
	var proxy_handler := StubHitEffectHandler3D.new()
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
	var target := HurtArea3D.new()
	var target_handler := StubHitEffectHandler3D.new()
	target.hit_effect_handlers = [target_handler]

	var proxy := HurtArea3D.new()
	var proxy_handler := StubHitEffectHandler3D.new()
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


func _make_params() -> HitParams3D:
	var params := HitParams3D.new()
	params.impact_data = ImpactData3D.new()
	params.source_effects = []
	return params
