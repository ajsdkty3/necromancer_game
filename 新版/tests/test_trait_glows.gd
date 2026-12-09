extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_test(0)
	scene.engine.unit("hook_a").position = [5,5]
	scene.engine.unit("hook_b").position = [6,5]
	scene.shown = scene.engine.observation()
	scene.refresh()
	assert(scene.enemy_faction_name() == "王国军")
	assert(scene.trait_glows["hook_a"].g > 0.9 and scene.trait_glows["hook_a"].r < 0.3)
	scene.level = 2
	scene.install_battle(Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json"))))
	var e = scene.engine
	e.obstacles.clear()
	e.unit("guard").position = [5,5]
	e.unit("raider_0").position = [4,5]
	e.unit("raider_1").position = [6,5]
	e.unit("ambusher_0").position = [5,4]
	e.unit("ambusher_1").position = [9,9]
	scene.shown = e.observation()
	scene.refresh()
	assert(scene.enemy_faction_name() == "强盗")
	assert(scene.trait_glows["raider_0"].g < 0.3)
	assert(scene.trait_glows.has("ambusher_1"))
	e.obstacles = [[7,7]]
	scene.shown = e.observation()
	scene.refresh()
	assert(not scene.trait_glows.has("ambusher_1"))
	e.unit("ambusher_0").alive = false
	scene.shown = e.observation()
	scene.refresh()
	assert(scene.trait_glows.is_empty())
	await process_frame
	scene.queue_free()
	await process_frame
	print("Trait glows: kingdom green, bandit red, obstruction and loss of surround passed")
	quit()
