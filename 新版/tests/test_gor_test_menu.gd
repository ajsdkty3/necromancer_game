extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.show_tests()
	assert(scene.flow.buttons.has("test7") and scene.flow.buttons.has("test8"))
	for level in range(1,7): assert(not scene.flow.buttons.has("test%d" % level))
	for level in [7,8]:
		var setup: Dictionary = scene.read_test_setup(level)
		scene.start_test(level)
		assert(not scene.campaign_mode and scene.engine.setup.source_run_seed == 1201+level-7)
		assert(scene.engine.resurrection_remaining == 1)
		for entry in setup.units:
			var actual: Dictionary = scene.engine.unit(entry.id)
			assert(actual.hp == entry.hp and actual.max_hp == entry.max_hp and Rules.cell(actual.position) == Rules.cell(entry.position))
			assert(actual.get("sacrifice_traits",[]) == entry.get("sacrifice_traits",[]))
		scene.open_test_formation(level)
		var configured: Dictionary = scene.configured_test_setup(level)
		for entry in configured.units:
			var original: Array = setup.units.filter(func(u): return u.id == entry.id)
			assert(Rules.cell(entry.position) == Rules.cell(original[0].position))
		var restored = Rules.new(-1,true,level,configured)
		assert(restored.resurrection_remaining == 1)
		assert(restored.units == scene.engine.units)
	scene.queue_free()
	await process_frame
	print("PASS two boss tests only; exact HP/traits/positions/charges preserved on load and formation editor")
	quit()
