extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func fixture(position: Array):
	var e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	e.obstacles.clear()
	for u in e.units:
		if u.id not in ["guard","ambusher_0"]: u.alive = false
	e.unit("guard").position = [5,5]
	e.unit("ambusher_0").position = position
	e.phase = "human"
	e.human_order = ["ambusher_0"]
	return e

func _initialize():
	for position in [[10,5],[10,0],[0,0],[5,0],[0,5],[0,9]]:
		var e = fixture(position)
		var plan: Dictionary = Planner.new().plan(e.observation())
		if position != [0,9]:
			assert(plan.actions[0].kind == "SHOOT","legal distant axial/diagonal shot should stay put")
		else:
			assert(plan.actions[0].kind == "MOVE","off-axis position needs a firing angle")
		for a in plan.actions:
			assert(e.validate(a))
			e.execute(a)
		assert(e.unit("guard").hp == 18,"must preserve four AP for one shot")
		var delta: Vector2i = (Rules.cell(e.unit("guard").position)-Rules.cell(e.unit("ambusher_0").position)).abs()
		assert(maxi(delta.x,delta.y) >= 2,"must not move into melee")
	var close = fixture([6,5])
	var plan: Dictionary = Planner.new().plan(close.observation())
	for a in plan.actions: close.execute(a)
	var gap: Vector2i = (Rules.cell(close.unit("guard").position)-Rules.cell(close.unit("ambusher_0").position)).abs()
	assert(not Rules.adjacent4(Rules.cell(close.unit("guard").position),Rules.cell(close.unit("ambusher_0").position)),"adjacent shooter may sidestep to a diagonal firing angle")
	assert(close.unit("guard").hp == 18,"reposition and shoot same turn")
	print("Ranged AI: diagonal/axial shots, firing angles, AP reserve and spacing passed")
	quit()
