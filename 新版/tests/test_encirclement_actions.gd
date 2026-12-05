extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var c = Campaign.new()
	c.start_new(42)
	c.roster[0].type = "pale_knight"
	c.state = "camp"
	var e = c.launch()
	e.execute({"kind":"SKIP_DEATH_PACT"})
	var actor: Dictionary = e.unit("pale_lady")
	var target: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
	actor.position = [4,5]
	target.position = [5,5]
	e.unit("zombie_0").position = [5,4]
	e.unit("zombie_1").position = [6,6]
	e.unit("zombie_2").position = [3,3]
	var attack := {"actor":actor.id,"kind":"THRUST","target":target.id}
	assert(not e.validate(attack),"two orthogonal allies insufficient")
	var hp: int = target.hp
	e.execute(attack)
	assert(target.hp == hp and actor.ap == 6,"invalid attack spends nothing")
	e.unit("zombie_1").position = [6,5]
	assert(e.validate(attack),"three orthogonal allies enable encirclement")
	e.execute(attack)
	assert(actor.ap == 1)
	# Ranged encirclement must not hit an unencircled intervening unit.
	e = Rules.new(42,true,1,{"name":"test","width":12,"height":10,"seed":42,"obstacles":[],"units":[
		{"id":"archer","name":"archer","type":"bound_ambusher","team":"undead","position":[2,5]},
		{"id":"target","name":"target","type":"brute","team":"human","position":[6,5]},
		{"id":"a","name":"a","type":"bound_zombie","team":"undead","position":[6,4]},
		{"id":"b","name":"b","type":"bound_zombie","team":"undead","position":[7,5]},
		{"id":"c","name":"c","type":"bound_zombie","team":"undead","position":[6,6]}]})
	attack = {"actor":"archer","kind":"WEAK_SHOT","target":"target"}
	assert(e.validate(attack))
	var blocker: Dictionary = e.unit("target").duplicate(true)
	blocker.id = "blocker"
	blocker.position = [4,5]
	e.units.append(blocker)
	assert(not e.validate(attack),"unencircled interceptor cannot receive encirclement attack")
	blocker.alive = false
	e.obstacles.append([4,5])
	assert(not e.validate(attack),"blocked ranged target excluded")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	await scene.run_action({"kind":"SKIP_DEATH_PACT"})
	assert(scene.buttons[2].text.contains("凋零 · 4AP"))
	assert(scene.buttons[2].disabled)
	assert(not scene.buttons[1].disabled)
	var nearby: Dictionary = scene.engine.unit(scene.engine.human_order[0])
	nearby.position = [6,5]
	scene.refresh()
	assert(not scene.buttons[2].disabled and not scene.buttons[1].disabled)
	var lady: Dictionary = scene.engine.unit("pale_lady")
	lady.hp = 2
	var target_cell := Rules.cell(lady.position)
	scene.buttons[1].pressed.emit()
	assert(scene.mode == "DEATH_EMBRACE")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene.screen(target_cell) + Vector2(26,26)
	scene._unhandled_input(click)
	while scene.busy: await process_frame
	assert(lady.ap == 2 and lady.hp == 7)
	assert(scene.buttons[1].text.contains("需要 4 AP，剩余 2 AP"))
	scene.queue_free()
	await process_frame
	print("Encirclement actions: gating, cost rejection, ranged blocking and UI passed")
	quit()
