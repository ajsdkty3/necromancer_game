extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	var e = Rules.new(42,true,1,{"width":12,"height":8,"obstacles":[],"units":[
		{"id":"z","type":"hollow_zombie","team":"undead","autonomous":true,"position":[3,3]},
		{"id":"near","type":"brute","team":"human","position":[3,2]},
		{"id":"goal","type":"brute","team":"human","position":[6,3]}]})
	e.hollow_command = {"kind":"ORDER_ATTACK","cell":[6,3]}
	var end := {"actor":"z","kind":"END_AUTO"}
	var action: Dictionary = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.kind == "MOVE" and action.cell == [4,3])
	assert(e.unit("z").position == [3,3] and e.unit("z").ap == 6)
	e.execute(action)
	action = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.kind == "MOVE" and action.cell == [5,3])
	e.execute(action)
	action = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.get("target") == "goal")
	e.unit("z").position = [3,3]
	e.unit("z").ap = 4
	action = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.get("target") == "near") # Cannot afford moving and attacking goal.
	e.unit("goal").position = [4,3]
	e.hollow_command.cell = [4,3]
	action = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.get("target") == "goal")
	# With no occupant at the command cell, stop around it instead of entering.
	e.unit("z").position = [3,3]
	e.unit("z").ap = 6
	e.unit("near").position = [10,6]
	e.unit("goal").position = [10,7]
	e.hollow_command.cell = [5,3]
	action = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.kind == "MOVE" and action.cell == [4,3])
	e.execute(action)
	action = Hollow.follow_command(e,e.unit("z"),end)
	assert(action.kind == "END_AUTO")
	assert(not e.paths("z").has(Vector2i(5,3)))
	for path in e.paths("z").values(): assert([5,3] not in path)
	print("Attack order target priority, approach AP and fallback passed")
	quit()
