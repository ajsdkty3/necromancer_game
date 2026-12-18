extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Human = preload("res://scripts/HumanPolicy.gd")
func _initialize(): call_deferred("run")
func run():
	for with_boss in [false,true]:
		var units: Array = [
			{"id":"r","type":"ambusher","team":"human","position":[12,7]},
			{"id":"u","type":"bound_zombie","team":"undead","position":[3,7]}]
		if with_boss: units.append({"id":"g","type":"gor","team":"human","position":[14,14]})
		var e = Rules.new(42,true,1,{"width":20,"height":15,"obstacles":[],"units":units})
		e.begin_humans()
		e.human_index = e.human_order.find("r")
		for i in 4:
			var a: Dictionary = Human.plan_snapshot(e.observation()).actions[0]
			assert(a.kind == "MOVE" and e.validate(a))
			e.execute(a)
		assert(e.unit("r").position == [8,7])
		assert(Human.plan_snapshot(e.observation()).actions[0].kind == "END_UNIT")
		e.unit("r").ap = 6
		var shot: Dictionary = Human.plan_snapshot(e.observation()).actions[0]
		assert(shot.kind == "SHOOT")
		e.execute(shot)
		assert(Human.plan_snapshot(e.observation()).actions[0].kind == "END_UNIT")
		# Diagonal five cells is five range, not ten Manhattan steps.
		e.unit("r").position = [8,12]
		e.unit("r").ap = 6
		assert(Human.plan_snapshot(e.observation()).actions[0].kind == "SHOOT")
		# Blocking obstacle requires an angle adjustment instead of a blocked shot.
		e.obstacles = [[7,11]]
		var adjust: Dictionary = Human.plan_snapshot(e.observation()).actions[0]
		assert(adjust.kind == "MOVE" and e.validate(adjust))
	print("PASS enemy ranged: normal/boss battles, stop at range 5, hold with low AP, diagonal range, blocked ray")
	quit()
