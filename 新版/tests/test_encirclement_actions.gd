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
	var ally: Dictionary = e.unit("zombie_2")
	target.position = [11,5]
	ally.position = [5,5]
	actor.ap = 6
	attack.target = ally.id
	assert(e.validate(attack),"surrounded friendly unit is a legal target")
	e.execute(attack)
	assert(not ally.alive and actor.ap == 1,"encirclement attack damages a friendly unit")

	var brace = Rules.new(42,true,1,{"width":8,"height":6,"obstacles":[],"units":[
		{"id":"hook","name":"hook","type":"hollow_hook","team":"undead","position":[2,2]},
		{"id":"ally","name":"ally","type":"bound_zombie","team":"undead","position":[3,2]},
		{"id":"enemy","name":"enemy","type":"scavenger","team":"human","position":[6,2]}
	]})
	var friendly_brace := {"actor":"hook","kind":"BRACE","target":"ally"}
	assert(brace.validate(friendly_brace))
	brace.execute(friendly_brace)
	assert(brace.unit("ally").hp == 9 and brace.unit("hook").braced)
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
	assert(scene.buttons[1].text.contains("分散 · 1AP"))
	assert(scene.buttons[2].text.contains("进攻 · 1AP"))
	assert(scene.buttons[3].text.contains("防御 · 3AP"))
	assert(scene.buttons[4].text.contains("冥祝 · 5AP"))
	var lady: Dictionary = scene.engine.unit("pale_lady")
	var target_cell := Vector2i(10,5)
	scene.buttons[2].pressed.emit()
	assert(scene.mode == "ORDER_ATTACK")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene.screen(target_cell) + Vector2(26,26)
	scene._unhandled_input(click)
	while scene.busy: await process_frame
	assert(lady.ap == 5 and scene.engine.hollow_command.cell == [10,5])
	assert(not scene.buttons[4].disabled)
	scene.queue_free()
	await process_frame
	print("Encirclement actions: gating, cost rejection, ranged blocking and UI passed")
	quit()
