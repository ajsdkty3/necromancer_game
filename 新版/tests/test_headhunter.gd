extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func fixture():
	var e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	e.obstacles.clear()
	for u in e.units:
		u.alive = u.id in ["guard","ambusher_0"]
	var hunter: Dictionary = e.unit("ambusher_0")
	hunter.merge({"type":"headhunter","name":"猎命者","hp":10,"max_hp":10,"ap":6,"max_ap":6,"speed":9,"position":[1,1]},true)
	e.unit("guard").position = [5,5]
	e.phase = "human"
	e.human_order = [hunter.id]
	return e

func surround(e):
	for pos in [[4,5],[6,5],[5,6]]:
		var ally: Dictionary = e.unit("raider_0").duplicate(true)
		ally.merge({"id":str(pos),"alive":true,"position":pos},true)
		e.units.append(ally)

func _initialize(): call_deferred("run")

func run():
	var e = fixture()
	var a := {"actor":"ambusher_0","kind":"HAMSTRING","target":"guard"}
	assert(e.validate(a))
	assert(not e.validate({"actor":"ambusher_0","kind":"SNIPE","target":"guard"}))
	assert(not e.attack_range(e.unit("ambusher_0"),Vector2i(6,5)))
	assert(not e.attack_range(e.unit("ambusher_0"),Vector2i(7,7)))
	e.execute(a)
	assert(e.unit("guard").hp == 17 and e.unit("guard").wounds == 2)
	assert(e.unit("ambusher_0").ap == 2)
	e.finish_unit(e.unit("guard"))
	assert(e.unit("guard").hp == 15 and e.unit("guard").wounds == 1)
	e = fixture()
	surround(e)
	var special := a
	assert(e.validate(special))
	e.execute(special)
	assert(e.unit("guard").hp == 16 and e.unit("guard").wounds == 5)
	for row in [[11,2],[9,1],[8,0]]:
		e.finish_unit(e.unit("guard"))
		assert(e.unit("guard").hp == row[0] and e.unit("guard").wounds == row[1])
	for kind in ["HAMSTRING"]:
		e = fixture()
		surround(e)
		e.obstacles = [[3,3]]
		e.execute({"actor":"ambusher_0","kind":kind,"target":"guard"})
		assert(e.unit("guard").hp == 20 and e.unit("guard").wounds == 0)
		assert(e.unit("ambusher_0").ap == 2)
		e = fixture()
		surround(e)
		e.unit("raider_0").alive = true
		e.unit("raider_0").position = [3,3]
		e.execute({"actor":"ambusher_0","kind":kind,"target":"guard"})
		assert(e.unit("guard").hp == 20 and e.unit("guard").wounds == 0)
		assert(e.unit("raider_0").hp == 9)
		assert(e.unit("raider_0").wounds == 2)
	e = fixture()
	surround(e)
	var plan: Dictionary = Planner.new().plan(e.observation())
	assert(plan.actions[0].kind == "HAMSTRING")
	for action in plan.actions:
		assert(e.validate(action))
		e.execute(action)
	assert(e.unit("guard").wounds == 5)
	print("Headhunter: range, costs, wounds, surround, interception and AI passed")
	quit()
