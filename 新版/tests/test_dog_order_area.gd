extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	var e = Rules.new(42,true,1,{"width":16,"height":9,"obstacles":[],"units":[
		{"id":"dog","type":"hollow_dog","team":"undead","autonomous":true,"position":[2,4]},
		{"id":"road","type":"brute","team":"human","position":[3,4]},
		{"id":"goal","type":"brute","team":"human","position":[6,4]},
		{"id":"far","type":"ambusher","team":"human","position":[12,4]}]})
	e.hollow_command = {"kind":"ORDER_ATTACK","origin":[1,4],"cell":[6,4]}
	e.unit("dog").dog_target = "far"
	var end := {"actor":"dog","kind":"END_AUTO"}
	var bitten := false
	for i in 20:
		e.unit("dog").ap = 9
		var action: Dictionary = Hollow.follow_command(e,e.unit("dog"),end)
		assert(e.validate(action))
		if action.kind == "BITE":
			assert(action.target == "goal")
			bitten = true
			break
		assert(action.kind == "MOVE" and action.cell[0] <= 7 and action.cell != [6,4])
		e.execute(action)
	assert(bitten)
	e.unit("goal").position = [13,6]
	e.unit("dog").dog_target = "goal"
	var hold: Dictionary = Hollow.follow_command(e,e.unit("dog"),end)
	assert(hold.kind == "END_AUTO","do not chase a target that leaves the command area")
	print("Dog attack order: bypass road enemies, ignore distant rear and stay around command cell passed")
	quit()
