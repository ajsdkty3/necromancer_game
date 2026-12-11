extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	for type in ["hollow_zombie", "hollow_dog", "hollow_ambusher"]:
		var e = Rules.new(42,true,1,{"width":12,"height":9,"obstacles":[],"units":[
			{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
			{"id":"actor","type":type,"team":"undead","autonomous":true,"position":[4,4]},
			{"id":"near","type":"brute","team":"human","position":[5,4]},
			{"id":"far","type":"brute","team":"human","position":[9,4]}]})
		var command := {"actor":"lady","kind":"AUTO_ATTACK"}
		e.unit("lady").ap = 0
		assert(not e.validate(command))
		e.unit("lady").ap = 6
		assert(e.validate(command))
		assert(not e.validate({"actor":"lady","kind":"AUTO_ATTACK","cell":[1,1]}))
		e.execute(command)
		assert(e.unit("lady").ap == 5 and e.hollow_command.kind == "AUTO_ATTACK")
		e.execute({"actor":"lady","kind":"END_UNDEAD"})
		assert(e.active_hollow() == "actor")
		var action: Dictionary = Hollow.choose_action(e)
		assert(e.validate(action))
		if type == "hollow_ambusher":
			assert(action.kind == "MOVE", "adjacent archer creates space before firing")
			e.execute(action)
			assert(e.unit("actor").ap >= 4)
			action = Hollow.choose_action(e)
			assert(action.kind == "SHOOT" and action.target == "near")
		else:
			assert(action.target == "near", "melee including dogs attacks nearest enemy")
		e.execute(action)
		e.unit("actor").ap = 0
		assert(Hollow.choose_action(e).kind == "END_AUTO")
	print("Auto attack: cost, validation, nearest targeting and ranged spacing passed")
	quit()
