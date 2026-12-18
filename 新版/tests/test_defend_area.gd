extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func _initialize():
	var e = Rules.new(42,true,1,{"width":10,"height":8,"obstacles":[],"units":[
		{"id":"z","type":"hollow_zombie","team":"undead","autonomous":true,"position":[5,4]},
		{"id":"enemy","type":"scavenger","team":"human","position":[6,4]}]})
	e.hollow_command = {"kind":"ORDER_DEFEND","cell":[5,4]}
	assert(Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"}).get("target") == "enemy","attack intruder even standing on defense center")
	e.unit("z").position = [6,4]
	e.unit("enemy").position = [7,4]
	assert(Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"}).get("target") == "enemy","strike adjacent enemy outside region")
	e.unit("enemy").position = [8,4]
	assert(Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"}).get("cell") == [5,4],"occupy the defense center instead of chasing")
	e.unit("enemy").position = [4,4]
	var action: Dictionary = Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"})
	assert(action.kind == "MOVE" and (Rules.cell(action.cell) == Vector2i(5,4) or Rules.adjacent8(Rules.cell(action.cell),Vector2i(5,4))),"reposition within defended region")
	print("Defense area: center attack, no chasing and local reposition passed")
	e.unit("z").position = [1,3]
	e.unit("enemy").position = [1,2]
	e.hollow_command.cell = [7,3]
	action = Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"})
	assert(action.kind == "MOVE" and action.cell == [2,3],"take shortest open approach despite adjacent enemy")
	e.unit("z").position = [5,3]
	e.unit("enemy").position = [6,3]
	action = Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"})
	assert(action.get("target") == "enemy","clear nearest occupied defense cell rather than detouring to an empty one")
	e.unit("enemy").corpse = true
	e.unit("enemy").team = "undead"
	action = Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"})
	assert(action.get("target") == "enemy","corpses of either faction can be cleared from defense destination")
	e.unit("enemy").corpse = false
	action = Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"})
	assert(action.kind == "MOVE" and action.cell != [6,3],"skip a living ally's defense cell")
	check_defense_rings()
	quit()

func check_defense_rings():
	var entries := [
		{"id":"z","type":"hollow_zombie","team":"undead","autonomous":true,"position":[0,4]},
		{"id":"enemy","type":"scavenger","team":"human","position":[8,7]},
	]
	for y in range(2,7):
		for x in range(2,7):
			entries.append({"id":"ally_%d_%d" % [x,y],"type":"hollow_zombie","team":"undead","autonomous":true,"position":[x,y]})
	var e = Rules.new(42,true,1,{"width":10,"height":8,"obstacles":[],"units":entries})
	var actor: Dictionary = e.unit("z")
	var end := {"actor":"z","kind":"END_AUTO"}
	e.hollow_command = {"kind":"ORDER_DEFEND","cell":[4,4]}
	e.undead_order = ["z"]
	var action: Dictionary = Hollow.follow_command(e,actor,end)
	assert(action.kind == "MOVE" and action.cell == [1,4],"full inner and second rings deploy to the third ring")
	e.execute(action)
	assert(Hollow.follow_command(e,actor,end) == end,"unit holds its outer ring slot")
	e.unit("ally_2_4").alive = false
	action = Hollow.follow_command(e,actor,end)
	assert(action.kind == "MOVE" and action.cell == [2,4],"vacant second ring is filled before holding the third")
	e.execute(action)
	assert(Hollow.follow_command(e,actor,end) == end,"unit holds its second ring slot")
	e.unit("ally_3_4").alive = false
	action = Hollow.follow_command(e,actor,end)
	assert(action.kind == "MOVE" and action.cell == [3,4],"vacant inner zone is filled first")
	print("Defense rings: nested deployment, holding and refill passed")
