extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func fixture(kind := "hollow_ghoul"):
	var e = Rules.new(42,true,1,{"width":10,"height":10,"obstacles":[],"units":[
		{"id":"actor","type":kind,"team":"undead","autonomous":true,"position":[3,3]},
		{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"a","type":"hollow_zombie","team":"undead","autonomous":true,"position":[4,2]},
		{"id":"b","type":"hollow_zombie","team":"undead","autonomous":true,"position":[4,4]},
		{"id":"enemy","type":"butcher","team":"human","faction":"bandit","position":[4,3]},
		{"id":"food","type":"scavenger","team":"human","faction":"bandit","position":[3,2]},
	]})
	e.undead_order = ["actor","lady","a","b"]
	return e

func _initialize():
	for kind in ["hollow_ghoul","hollow_zombie"]:
		for encircled in [false,true]:
			var e = fixture(kind)
			if not encircled: e.unit("b").position = [7,7]
			var damage: int = (2 if kind == "hollow_ghoul" else 3) + (1 if encircled else 0)
			e.execute({"actor":"actor","kind":"REND" if kind == "hollow_ghoul" else "SCRATCH","target":"enemy"})
			assert(e.unit("enemy").hp == 10-damage)
			assert(e.unit("actor").ap == 2)
	for order in [{},{"kind":"ORDER_ATTACK","cell":[9,9]},{"kind":"ORDER_DEFEND","cell":[9,9]},{"kind":"SCATTER"}]:
		var e = fixture()
		e.die(e.unit("food"))
		e.unit("food_corpse").hp = 7
		e.unit("actor").hp = 1
		e.hollow_command = order
		var action: Dictionary = Hollow.choose_action(e)
		assert(action.kind == "DEVOUR" and e.validate(action))
		e.execute(action)
		assert(e.unit("actor").hp == 17 and e.unit("actor").max_hp == 17)
		assert(e.unit("actor").ap == 2 and not e.unit("food_corpse").alive)
		assert(Hollow.adjacent_devour(e,e.unit("actor")).is_empty())
	print("Ghoul priority and unbound damage passed")
	quit()
