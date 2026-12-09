extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")

func _initialize():
	var failures := 0
	for seed_value in [77,42]:
		var e = Rules.new(seed_value,true,0)
		var idle_turns := 0
		var first_hit := 0
		for turn in 10:
			if e.winner != "": break
			var old_hp: int = e.unit("guard").hp
			var old_distance := team_distance(e)
			e.execute({"kind":"END_TURN"})
			var actions: Array = []
			while e.phase == "human" and e.winner == "" and actions.size() < 40:
				var id: String = e.human_order[e.human_index]
				var a := Policy.choose_action(e.observation(),e.actions(id))
				if not e.validate(a):
					printerr("FAIL: invalid planned action")
					quit(1)
					return
				e.execute(a)
				actions.append(a)
			if actions.size() >= 40: failures += 1
			if e.unit("guard").hp < old_hp and first_hit == 0: first_hit = turn+1
			if team_distance(e) >= old_distance and e.unit("guard").hp == old_hp:
				idle_turns += 1
			else: idle_turns = 0
			if idle_turns >= 2:
				printerr("FAIL: stalled for two consecutive turns")
				failures += 1
		if first_hit == 0 or first_hit > 6 or e.winner != "human":
			printerr("FAIL: human team failed to advance and engage")
			failures += 1
		print("Seed ",seed_value,": first damage round ",first_hit,", winner ",e.winner)
	print("Advance regression: ",failures," failures")
	quit(1 if failures else 0)

func team_distance(e) -> int:
	var total := 0
	var target: Vector2i = Rules.cell(e.unit("guard").position)
	for u in e.units:
		if u.alive and not u.corpse and u.team == "human":
			var p: Vector2i = Rules.cell(u.position)
			total += absi(p.x-target.x)+absi(p.y-target.y)
	return total
