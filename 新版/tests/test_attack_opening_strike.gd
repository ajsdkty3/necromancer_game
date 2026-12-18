extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func _initialize():
	for kind in ["hollow_zombie","hollow_dog","hollow_ambusher"]:
		var e = Rules.new(42,true,1,{"width":16,"height":12,"obstacles":[],"units":[
			{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
			{"id":"a","type":kind,"team":"undead","autonomous":true,"position":[3,5]},
			{"id":"near","type":"brute","team":"human","position":[3,4]},
			{"id":"goal","type":"brute","team":"human","position":[8,5]}]})
		e.hollow_command = {"kind":"ORDER_ATTACK","cell":[8,5]}
		e.execute({"actor":"lady","kind":"END_UNDEAD"})
		var a: Dictionary = Hollow.choose_action(e)
		assert(a.kind != "MOVE" and a.get("target","") == ("goal" if kind == "hollow_ambusher" else "near") and e.validate(a),str(a))
		e.execute(a)
		assert(e.unit("a").order_opening_advance)
		a = Hollow.choose_action(e)
		if kind == "hollow_ambusher":
			assert(a.kind == "END_AUTO","hold with insufficient AP while the designated target is in range")
			e.unit("a").ap = 12
			for i in 2:
				a = Hollow.choose_action(e)
				assert(a.kind == "SHOOT" and a.target == "goal" and e.validate(a))
				e.execute(a)
			assert(e.unit("a").position == [3,5])
			e.unit("goal").position = [10,8]
			e.unit("a").ap = 6
			e.unit("near").position = [0,11]
			assert(Hollow.choose_action(e).kind == "END_AUTO","hold a clear line to the empty designated square")
			e.obstacles.append([6,5])
			a = Hollow.choose_action(e)
		assert(a.kind == "MOVE" and a.cell == [4,5] and e.validate(a),str(a))
		e.execute(a)
		assert(not e.unit("a").order_opening_advance)
	print("PASS attack order: melee advance, ranged hold and repeat fire, resume when target is lost")
	quit()
