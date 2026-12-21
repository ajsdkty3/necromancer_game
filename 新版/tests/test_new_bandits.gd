extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)

func fixture(archetype: String):
	var setup := {"name":"test","width":16,"height":10,"seed":42,"domination":20,"cap":20,"regen":10,"obstacles":[],"units":[
		{"id":"actor","name":"actor","type":archetype,"team":"human","faction":"bandit","position":[4,5]},
		{"id":"target","name":"target","type":"revenant","team":"undead","position":[5,5]},
		{"id":"reserve","name":"reserve","type":"revenant","team":"undead","position":[14,8]}]}
	var e = Rules.new(42,true,1,setup)
	e.phase = "human"
	e.unit("target").hp = 50
	e.unit("target").max_hp = 50
	return e

func ally(e, id: String, p: Array, team := "human"):
	var u: Dictionary = e.unit("target").duplicate(true)
	u.merge({"id":id,"position":p,"team":team,"faction":"bandit"},true)
	e.units.append(u)
	return u

func surround(e):
	ally(e,"a",[5,4])
	ally(e,"b",[5,6])

func _initialize(): call_deferred("run")
func run():
	var e = fixture("brute")
	e.execute({"actor":"actor","kind":"CRUSH_ADVANCE","target":"target"})
	check(e.unit("actor").position == [4,5] and e.unit("target").position == [6,5],"ordinary hit pushes")
	check(e.unit("actor").ap == 0 and e.unit("target").hp == 46,"crush damage and cost")
	for blocker in ["rock","ally","enemy","edge"]:
		e = fixture("brute")
		surround(e)
		if blocker == "rock": e.obstacles = [[6,5]]
		elif blocker == "edge": e.width = 6
		else: ally(e,"blocker",[6,5],"human" if blocker == "ally" else "undead")
		var events: Array = e.execute({"actor":"actor","kind":"CRUSH_ADVANCE","target":"target"})
		check(e.unit("actor").position == [4,5] and e.unit("target").position == [5,5],"blocked push no follow")
		var hits: Array = events.filter(func(event): return event.kind == "damage" and event.target == "target")
		check(hits.size() == 2 and hits.back().amount == 1 and not e.unit("target").stunned,"collision deals one damage without stun")
		if blocker in ["ally","enemy"]: check(not e.unit("blocker").stunned,"blocker not stunned")
	e = fixture("brute")
	e.unit("target").hp = 1
	e.execute({"actor":"actor","kind":"CRUSH_ADVANCE","target":"target"})
	check(not e.unit("target").alive and e.unit("actor").position == [4,5],"killed target no follow")
	e = fixture("brute")
	surround(e)
	e.unit("actor").bruises = 1
	e.execute({"actor":"actor","kind":"CRUSH_ADVANCE","target":"target"})
	check(e.unit("target").hp == 46 and e.unit("target").position == [6,5],"surrounded bruised attack deals 4 and pushes")
	for row in [["butcher","LACERATE",1],["butcher","LACERATE",3],["dog","BITE",1]]:
		e = fixture(row[0])
		if row[0] == "butcher": e.unit("target").wounds = row[2]
		if row[2] == 3: surround(e)
		check(e.validate({"actor":"actor","kind":row[1],"target":"target"}),"new action legal")
		e.execute({"actor":"actor","kind":row[1],"target":"target"})
		check(e.unit("target").wounds == row[2],"butcher keeps existing wounds and dog applies one wound")
		if row[0] == "butcher": check(e.unit("target").hp == 50-2-int(row[2])-int(row[2] == 3),"lacerate adds existing wounds to damage")
		var hp := int(e.unit("target").hp)
		e.finish_unit(e.unit("target"))
		check(e.unit("target").hp == hp-(1 if int(row[2]) > 0 else 0),"wounds independent")
	e = fixture("dog")
	for i in 3: e.execute({"actor":"actor","kind":"BITE","target":"target"})
	check(e.unit("actor").ap == 0 and e.unit("target").wounds == 3 and e.unit("target").hp == 47,"dog three bites")
	e = fixture("executioner")
	ally(e,"friend",[5,4])
	ally(e,"victim",[5,6],"undead")
	check(e.slaughter_cells(e.unit("actor"),Vector2i(5,5)).size() == 3,"three forward cells")
	e.execute({"actor":"actor","kind":"SLAUGHTER","cell":[5,5]})
	for id in ["target","friend","victim"]:
		check(e.unit(id).hp == 47 and e.unit(id).wounds == 2,"slaughter including friendly fire")
	check(e.unit("actor").ap == 0,"slaughter cost")
	e = fixture("executioner")
	surround(e)
	e.unit("target").wounds = 5
	e.execute({"actor":"actor","kind":"EXECUTION","target":"target"})
	check(e.unit("target").hp == 43,"execution adds 3 to surrounded base damage")
	# Each added archetype has a legal useful AI attack and a playable hollow variant.
	for archetype in ["brute","butcher","dog","executioner"]:
		e = fixture(archetype)
		var planner = Planner.new()
		var action: Dictionary = planner.select_ability(e,"actor","control")
		check(not action.is_empty() and e.validate(action),"new bandit AI attack")
		e = fixture("hollow_"+archetype)
		e.phase = "undead"
		e.unit("actor").team = "undead"
		e.unit("actor").autonomous = true
		e.unit("target").team = "human"
		e.undead_order = ["actor","reserve"]
		var hollow_action: Dictionary = Hollow.choose_action(e)
		check(hollow_action.kind in [e.definitions[e.unit("actor").type].normal,"EXECUTION"] and e.validate(hollow_action),"hollow attacks nearest target")
	# UI exposes names, costs and directional selection; friends trigger the warning.
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	e = fixture("bound_executioner")
	e.phase = "undead"
	e.unit("actor").team = "undead"
	e.unit("target").team = "human"
	e.undead_order = ["actor","reserve"]
	ally(e,"friend",[5,4],"undead")
	scene.install_battle(e)
	scene.selected = "actor"
	scene.refresh()
	check(scene.buttons[0].tooltip_text.contains("屠戮") and scene.buttons[0].tooltip_text.contains("6"),"action description")
	scene.request_action({"actor":"actor","kind":"SLAUGHTER","cell":[5,5]})
	check(scene.warning.visible and e.unit("target").hp == 50,"friendly AOE confirmation before execution")
	scene.queue_free()
	await process_frame
	print("New bandits: ",failures," failures; push, stun, wounds, AOE, execution, AI, hollow and UI")
	quit(1 if failures else 0)
