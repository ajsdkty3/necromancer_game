extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var c = Campaign.new()
	var e = c.start_new(42)
	var actor: Dictionary = e.unit("pale_knight")
	var target: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
	actor.position = [4,5]
	target.position = [5,5]
	e.unit("zombie_0").position = [5,4]
	e.unit("zombie_1").position = [6,6]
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
	assert(scene.buttons[2].text.contains("围杀动作") and not scene.buttons[2].text.contains("优势"))
	assert(scene.buttons[2].disabled)
	scene.queue_free()
	await process_frame
	print("Encirclement actions: gating, cost rejection, ranged blocking and UI passed")
	quit()
