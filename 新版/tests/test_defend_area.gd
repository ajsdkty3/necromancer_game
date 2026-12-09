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
	assert(Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"}).kind == "END_AUTO","do not chase outside region")
	e.unit("enemy").position = [4,4]
	var action: Dictionary = Hollow.follow_command(e,e.unit("z"),{"actor":"z","kind":"END_AUTO"})
	assert(action.kind == "MOVE" and (Rules.cell(action.cell) == Vector2i(5,4) or Rules.adjacent8(Rules.cell(action.cell),Vector2i(5,4))),"reposition within defended region")
	print("Defense area: center attack, no chasing and local reposition passed")
	quit()
