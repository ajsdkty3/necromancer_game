extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
const Human = preload("res://scripts/HumanPolicy.gd")
var ordered_round := -1
func _initialize(): call_deferred("run")
func lady_action(e, id: String) -> Dictionary:
	var end := {"actor":id,"kind":"END_UNDEAD"}
	var u: Dictionary = e.unit(id)
	if not e.can_act(u): return end
	var enemies: Array = e.units.filter(func(t): return t.alive and not t.corpse and t.team == "human")
	if enemies.is_empty(): return end
	var allies: Array = e.units.filter(func(t): return t.alive and not t.corpse and t.team == "undead" and t.id != id)
	if ordered_round != e.round_number and not allies.is_empty():
		enemies.sort_custom(func(a,b): return Hollow.distance(Rules.cell(u.position),Rules.cell(a.position)) < Hollow.distance(Rules.cell(u.position),Rules.cell(b.position)))
		var order := {"actor":id,"kind":"ORDER_ATTACK","cell":enemies[0].position}
		if e.round_number <= 2 and Hollow.distance(Rules.cell(u.position),Rules.cell(enemies[0].position)) > 8:
			order = {"actor":id,"kind":"ORDER_DEFEND","cell":[int(u.position[0])+3,int(u.position[1])]}
		if e.validate(order):
			ordered_round = e.round_number
			return order
	var legal: Array = e.actions(id,false)
	for a in legal:
		if a.kind == "BLESSING" and a.target != id and int(e.unit(a.target).get("blessing",0)) == 0: return a
	if not allies.is_empty() and int(u.ap) >= 4:
		allies.sort_custom(func(a,b): return int(a.position[0]) > int(b.position[0]))
		var support: Vector2i = Rules.cell(allies[0].position)
		var origin: Vector2i = Rules.cell(u.position)
		var best := origin
		var best_distance := Hollow.distance(origin,support)
		var paths: Dictionary = e.paths(id)
		for point in paths:
			if paths[point].size() > 2 or point.x > support.x-2: continue
			if enemies.any(func(t): return Hollow.distance(point,Rules.cell(t.position)) < 4): continue
			if Hollow.distance(point,support) < best_distance:
				best = point
				best_distance = Hollow.distance(point,support)
		if best != origin: return {"actor":id,"kind":"MOVE","cell":Rules.packed(best)}
	return end
func run():
	var report: Array = []
	for sample in 12:
		if "--even" in OS.get_cmdline_user_args() and sample % 2 == 1: continue
		var choices := [sample % 2, (sample / 2) as int % 3, (sample / 6) as int, (sample+1) % 3, (sample / 2) as int % 3, (sample+2) % 3]
		var c = Campaign.new(2)
		c.start_new(1700+sample)
		var choice_index := 0
		while c.state != "complete":
			if c.state == "choice":
				assert(c.choose_followers(choices[choice_index]))
				choice_index += 1
				c.advance()
				continue
			var e = c.battle
			ordered_round = -1
			Human.cached_steps.clear()
			var actions := 0
			var started := Time.get_ticks_msec()
			while e.winner == "" and e.round_number <= 45 and actions < 3000:
				var a: Dictionary
				if e.phase == "human":
					var id: String = e.human_order[e.human_index]
					a = Human.choose_action(e.observation(),e.actions(id))
				elif e.active_hollow() != "": a = Hollow.choose_action(e)
				else: a = lady_action(e,e.active_undead())
				assert(e.validate(a),str(a))
				e.execute(a)
				actions += 1
			var row := {"sample":sample,"choices":choices,"stage":c.stage,"winner":e.winner,"rounds":e.round_number,"actions":actions,"milliseconds":Time.get_ticks_msec()-started,"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()}
			report.append(row)
			print(JSON.stringify(row))
			var file = FileAccess.open("user://route_two_balance.json",FileAccess.WRITE)
			file.store_string(JSON.stringify(report,"  "))
			file.close()
			if e.winner != "undead": break
			assert(c.resolve(e) and c.confirm_rewards())
			if c.stage < c.last_stage: c.advance()
	quit()
