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
	e.unit("archer").defend_arrived_column = 10
	e.unit("enemy").position = [6,4]
	var action: Dictionary = Hollow.follow_command(e,e.unit("archer"),end)
	assert(action.kind == "MOVE","reposition to obtain a firing angle")
	e.execute(action)
	shot = Hollow.follow_command(e,e.unit("archer"),end)
	assert(shot.kind == "SHOOT" and shot.target == "enemy","preserve AP to fire after repositioning")
	e.unit("archer").position = [5,3]
	e.unit("archer").ap = 6
	e.unit("enemy").position = [8,3]
	var other: Dictionary = e.unit("enemy").duplicate(true)
	other.id = "near_archer"
	other.position = [5,2]
	e.units.append(other)
	shot = Hollow.follow_command(e,e.unit("archer"),end)
	assert(shot.target == "enemy","prefer shootable enemy closest to defense center")
	e.hollow_command.cell = [5,3]
	shot = Hollow.follow_command(e,e.unit("archer"),end)
	assert(shot.target == "near_archer","same targeting rules inside defense zone")
	e.unit("archer").ap = 1
	assert(Hollow.follow_command(e,e.unit("archer"),end).kind == "END_AUTO","do not endlessly move when unable to afford a shot")
	e.unit("archer").ap = 6
	e.unit("archer").position = [4,3]
	e.unit("archer").defend_arrived_column = -1
	e.unit("enemy").position = [8,3]
	other.alive = false
	action = Hollow.follow_command(e,e.unit("archer"),end)
	assert(action.kind == "MOVE" and action.cell == [5,3],"arrive on boundary before shooting")
	e.execute(action)
	assert(e.unit("archer").defend_arrived_column == 5,"arrival persists in rules state")
	assert(Hollow.follow_command(e,e.unit("archer"),end).kind == "SHOOT","may shoot targets beyond boundary")
	e.unit("archer").position = [4,3]
	assert(Hollow.follow_command(e,e.unit("archer"),end).kind == "SHOOT","no forced return to boundary after arrival")
	e.unit("archer").position = [7,3]
	action = Hollow.follow_command(e,e.unit("archer"),end)
	assert(action.kind == "MOVE" and action.cell[0] <= 7,"return if displaced beyond boundary")
	e.unit("archer").position = [5,3]
	e.unit("enemy").position = [10,4]
	for i in 6:
		action = Hollow.follow_command(e,e.unit("archer"),end)
		if action.kind != "MOVE": break
		assert(action.cell[0] <= 5,"free firing-position search never crosses boundary")
		e.execute(action)
	print("Ranged defense: target priority, free firing positions, AP reservation passed")
	quit()
