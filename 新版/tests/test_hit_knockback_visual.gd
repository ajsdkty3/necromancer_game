extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Game = preload("res://scripts/Battle.gd")

func fixture(blocker:String):
	var setup := {"name":"击退表现","width":8,"height":6,"obstacles":[],"units":[
		{"id":"source","type":"hollow_skeleton_spear","team":"undead","position":[2,2]},
		{"id":"target","type":"brute","team":"human","faction":"bandit","position":[3,2]}]}
	if blocker == "log": setup.obstacles.append([0,0])
	if blocker in ["rock","log"]: setup.obstacles.append([4,2])
	if blocker in ["unit","corpse"]: setup.units.append({"id":"blocker","type":"scavenger","team":"human","position":[4,2]})
	var e = Rules.new(9,true,1,setup)
	if blocker == "corpse": e.die(e.unit("blocker"))
	return e

func _initialize():
	var game = Game.new()
	game.campaign_mode = true
	game.campaign = preload("res://scripts/RouteTwo.gd").new()
	for blocker in ["","rock","log","unit","corpse"]:
		var e = fixture(blocker)
		game.engine = e
		var source: Dictionary = e.unit("source")
		var target: Dictionary = e.unit("target")
		var hp: int = target.hp
		e.events.clear()
		assert(e.knockback(source,target) == blocker.is_empty())
		game.motion_id = target.id
		game.motion_from = Vector2(3,2)
		game.motion_to = Vector2(4,2)
		game.motion_kind = "knockback" if blocker.is_empty() else "collision"
		if blocker != "":
			game.impact_distance = game.collision_travel(Vector2i(3,2),Vector2i(4,2),e.events[0].state.units)
			assert(game.impact_distance >= (0.85 if blocker in ["log","corpse"] else 0.7))
			for t in [0.38,0.45,0.54]:
				game.progress = t
				assert(is_equal_approx(game.animated_cell(target).x,3.0+game.impact_distance))
			game.progress = 0.75
			assert(game.animated_cell(target).x < 3.0+game.impact_distance)
		game.progress = 0.4
		var visual := game.animated_cell(target)
		assert(visual.x > 3 and visual.x < 4)
		game.progress = 1.0
		if blocker.is_empty():
			assert(target.position == [4,2] and target.hp == hp)
			assert(e.events[0].kind == "move" and e.events[0].animation == "knockback")
			assert(game.animated_cell(target) == Vector2(4,2))
		else:
			assert(target.position == [3,2] and target.hp == hp-1)
			assert(e.events[0].kind == "collision" and e.events[0].to == [4,2])
			assert(e.events.filter(func(event): return event.kind == "damage").size() == 1)
			assert(game.animated_cell(target) == Vector2(3,2))
			if blocker == "unit": assert(e.unit("blocker").hp == e.unit("blocker").max_hp)
		game.motion_id = ""
		game.hit_effect = target.id
		game.hit_direction = Vector2.RIGHT
		game.progress = 0.4
		assert(game.animated_cell(target).distance_to(Vector2(Rules.cell(target.position))) > 0.01)
		for t in [0.0,1.0]:
			game.progress = t
			assert(game.animated_cell(target).is_equal_approx(Vector2(Rules.cell(target.position))))
		game.hit_effect = ""
	game.free()
	print("PASS hit and knockback visuals: recoil, forced slide, obstacle/unit collision bounce, unchanged positions and single collision damage")
	quit()
