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
		assert(a.kind == "MOVE" and a.cell == [4,5] and e.validate(a),str(a))
		e.execute(a)
		assert(not e.unit("a").order_opening_advance)
	print("PASS attack order: zombie, dog and ranged opening strike then advance")
	quit()
