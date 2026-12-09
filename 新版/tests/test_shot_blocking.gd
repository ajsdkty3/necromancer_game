extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func fixture(diagonal := false):
	var e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	e.obstacles.clear()
	e.unit("ambusher_0").position = [1,1]
	e.unit("raider_0").position = [3,3] if diagonal else [3,1]
	e.unit("guard").position = [5,5] if diagonal else [5,1]
	e.unit("hollow_hook").alive = false
	e.unit("raider_1").alive = false
	e.unit("ambusher_1").alive = false
	e.unit("guard").hp = 20
	e.unit("raider_0").hp = 10
	e.phase = "human"
	e.human_order = ["ambusher_0","raider_0"]
	return e

func _initialize():
	for diagonal in [false,true]:
		var blocked = fixture(diagonal)
		blocked.obstacles = [[2,2] if diagonal else [2,1]]
		assert(not blocked.clear_shot(blocked.unit("ambusher_0"),blocked.unit("guard")))
		var events: Array = blocked.execute({"actor":"ambusher_0","kind":"SHOOT","target":"guard"})
		assert(events.all(func(x): return x.kind != "damage"))
		assert(blocked.unit("ambusher_0").ap == 2)
		assert(events.filter(func(x): return x.kind == "attack")[0].impact_cell == blocked.obstacles[0])
		# 单位在障碍之前则先命中单位。
		blocked.unit("ambusher_0").ap = 10
		blocked.obstacles = [[4,4] if diagonal else [4,1]]
		blocked.execute({"actor":"ambusher_0","kind":"SHOOT","target":"guard"})
		assert(blocked.unit("raider_0").hp == 8 and blocked.unit("guard").hp == 20)
	var terrain = fixture()
	terrain.unit("raider_0").alive = false
	terrain.human_order = ["ambusher_0"]
	terrain.obstacles = [[3,1]]
	terrain.unit("ambusher_0").ap = 5
	var terrain_plan: Dictionary = Planner.new().plan(terrain.observation())
	assert(terrain_plan.actions[0].kind == "MOVE")
	for action in terrain_plan.actions:
		if action.kind in ["SHOOT","WEAK_SHOT"]:
			assert(terrain.clear_shot(terrain.unit(action.actor),terrain.unit(action.target)))
		terrain.execute(action)
	# 绕障需要超过1AP，剩余5AP无法同时支付4AP射击；下回合再射击。
	assert(terrain.unit("guard").hp == 20)
	terrain.execute({"kind":"END_TURN"})
	var follow_up: Dictionary = Planner.new().plan(terrain.observation())
	for action in follow_up.actions: terrain.execute(action)
	assert(terrain.unit("guard").hp == 18)
	for diagonal in [false,true]:
		var e = fixture(diagonal)
		var a := {"actor":"ambusher_0","kind":"SHOOT","target":"guard"}
		assert(e.validate(a),"blocked shots remain possible and can cause friendly fire")
		var events: Array = e.execute(a)
		assert(e.unit("guard").hp == 20 and e.unit("raider_0").hp == 8)
		assert(e.unit("ambusher_0").ap == 2)
		assert(events.any(func(x): return x.kind == "intercept"))
		assert(events.filter(func(x): return x.kind == "attack")[0].targets == ["raider_0"])
	var e = fixture()
	e.unit("raider_1").alive = true
	e.unit("raider_1").position = [5,0]
	e.unit("ambusher_1").alive = true
	e.unit("ambusher_1").position = [6,1]
	e.unit("raider_0").position = [4,1]
	assert(not e.validate({"actor":"ambusher_0","kind":"WEAK_SHOT","target":"guard"}),"encirclement shot still requires a clear line")
	e = fixture()
	var plan: Dictionary = Planner.new().plan(e.observation())
	assert(plan.actions[0].kind == "MOVE","AI adjusts angle instead of firing through ally")
	for a in plan.actions:
		if a.kind in ["SHOOT","WEAK_SHOT"]:
			assert(e.clear_shot(e.unit(a.actor),e.unit(a.target)))
		e.execute(a)
	assert(e.unit("raider_0").hp == 10,"AI avoids friendly fire")
	if e.unit("guard").hp == 20:
		e.execute({"kind":"END_TURN"})
		var follow_up_plan: Dictionary = Planner.new().plan(e.observation())
		for action in follow_up_plan.actions: e.execute(action)
	assert(e.unit("guard").hp < 20,"AI finds an unobstructed shot within its AP budget")
	print("Shot blocking: axial/diagonal interception, weak shot, animation target and AI reposition passed")
	quit()
