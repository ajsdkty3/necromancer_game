extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize(): call_deferred("run")

func run():
	var c := Campaign.new()
	preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	c.roster[0].type = "pale_knight"
	c.roster[1].type = "bound_zombie"
	c.state = "camp"
	var e = c.launch()
	var knight: Dictionary = e.unit("pale_lady")
	var zombie: Dictionary = e.unit("zombie_0")
	var target: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
	knight.position = [4,5]
	zombie.position = [5,4]
	e.unit("zombie_1").position = [6,5]
	target.position = [5,5]
	target.hp = 30
	e.execute({"actor":knight.id,"kind":"SLASH","target":target.id})
	assert(target.hp == 20 and knight.ap == 2 and zombie.ap == 6)
	assert(not e.validate({"actor":knight.id,"kind":"SLASH","target":target.id}))
	e.execute({"actor":knight.id,"kind":"MOVE","cell":[3,5]})
	assert(knight.ap == 1 and zombie.ap == 6)
	e.execute({"actor":knight.id,"kind":"MOVE","cell":[4,5]})
	assert(knight.ap == 0)
	e.execute({"actor":knight.id,"kind":"END_UNDEAD"})
	e.execute({"actor":zombie.id,"kind":"SCRATCH","target":target.id})
	assert(target.hp == 15 and zombie.ap == 2 and zombie.hp == 10)
	e.execute({"kind":"END_ALL"})
	while e.phase == "human":
		e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	assert(knight.ap == 6 and zombie.ap == 6)
	for kind in c.definitions:
		if not kind.begins_with("bound_"): continue
		var source: Dictionary = c.definitions.get(kind.trim_prefix("bound_"),c.definitions[kind])
		assert(c.definitions[kind].ap == source.ap)
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.install_battle(e)
	scene.selected = zombie.id
	scene.refresh()
	assert(scene.detail.text.contains("AP 6/6") and not scene.status.text.contains("支配力"))
	assert(scene.buttons[0].tooltip_text.contains("抓挠") and scene.buttons[0].tooltip_text.contains("围杀自动强化"))
	assert(scene.buttons[1].tooltip_text.contains("取消"))
	scene.queue_free()
	await process_frame
	print("Independent AP and normal attack upgrades passed")
	quit()
