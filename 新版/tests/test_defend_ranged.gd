extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	var e = Rules.new(42,true,1,{"width":14,"height":8,"obstacles":[],"units":[
		{"id":"archer","type":"hollow_ambusher","team":"undead","autonomous":true,"position":[1,3]},
		{"id":"enemy","type":"brute","team":"human","position":[6,3]}]})
	e.hollow_command = {"kind":"ORDER_DEFEND","cell":[10,3]}
	var end := {"actor":"archer","kind":"END_AUTO"}
	var shot: Dictionary = Hollow.follow_command(e,e.unit("archer"),end)
	assert(shot.kind == "MOVE","reach defense column before shooting")
	e.unit("archer").position = [10,1]
	e.unit("enemy").position = [6,4]
	var action: Dictionary = Hollow.follow_command(e,e.unit("archer"),end)
	assert(action.kind == "MOVE" and action.cell == [10,2],"same column: march toward the defense row")
	e.unit("archer").position = [10,3]
	e.unit("enemy").position = [13,3]
	assert(Hollow.follow_command(e,e.unit("archer"),end).kind == "SHOOT","shoot from the designated cell")
	e.unit("enemy").position = [13,4]
	assert(Hollow.follow_command(e,e.unit("archer"),end) == end,"hold the designated cell when there is no shot")
	e.unit("archer").position = [11,1]
	action = Hollow.follow_command(e,e.unit("archer"),end)
	assert(action.kind == "MOVE" and action.cell == [10,1],"return to the designated column before changing row")
	check_ordered_detour()
	print("Ranged defense and shared ordered movement passed")
	quit()

func check_ordered_detour():
	for order in ["ORDER_ATTACK","ORDER_DEFEND"]:
		for kind in ["hollow_zombie","hollow_ambusher"]:
			var e = Rules.new(42,true,1,{"width":14,"height":10,"obstacles":[[3,0],[3,1],[3,2],[3,3]],"units":[
				{"id":"servant","type":kind,"team":"undead","autonomous":true,"position":[1,2]},
				{"id":"enemy","type":"brute","team":"human","position":[13,9]}]})
			e.hollow_command = {"kind":order,"cell":[6,1]}
			var end := {"actor":"servant","kind":"END_AUTO"}
			var route := [[2,2],[2,3],[2,4],[3,4],[4,4],[5,4],[6,4],[6,3],[6,2],[6,1]]
			if order == "ORDER_ATTACK" and kind == "hollow_ambusher": route.resize(4)
			for expected in route:
				var actor: Dictionary = e.unit("servant")
				actor.ap = actor.max_ap
				var step: Dictionary = Hollow.follow_command(e,actor,end)
				assert(step.kind == "MOVE" and step.cell == expected and e.validate(step),str([order,kind,expected,step]))
				e.execute(step)
			assert(Hollow.follow_command(e,e.unit("servant"),end) == end)
