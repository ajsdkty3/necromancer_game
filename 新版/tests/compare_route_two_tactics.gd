extends "res://tests/simulate_route_two.gd"
## Paired battles: identical roster/seed, different legal player command policies.
## Earlier battles are skipped when building a fixture, never counted as wins.
var strategy := "rush"
var issued_round := -1
var cases := [[0,0,0,0,0,0],[1,1,1,2,2,1],[0,2,1,1,1,2],[1,0,0,0,0,0]]

func lady_action(e, id: String) -> Dictionary:
	if strategy == "focus": return super.lady_action(e,id)
	if strategy == "support": return support_action(e,id)
	var u: Dictionary = e.unit(id)
	var end := {"actor":id,"kind":"END_UNDEAD"}
	if not e.can_act(u): return end
	if issued_round != e.round_number:
		var order := {"actor":id,"kind":"AUTO_ATTACK"}
		if strategy == "hold":
			order = {"actor":id,"kind":"ORDER_DEFEND","cell":[6,5]}
		if e.validate(order):
			issued_round = e.round_number
			return order
	# Even the baseline uses blessing and safe following; it is not a deliberately idle player.
	ordered_round = e.round_number
	return super.lady_action(e,id)

func support_action(e, id: String) -> Dictionary:
	var u: Dictionary = e.unit(id)
	var end := {"actor":id,"kind":"END_UNDEAD"}
	if not e.can_act(u): return end
	if e.hollow_command.get("kind","") != "AUTO_ATTACK":
		var order := {"actor":id,"kind":"AUTO_ATTACK"}
		if e.validate(order): return order
	var allies: Array = e.units.filter(func(t): return t.alive and not t.corpse and t.team == "undead" and t.id != id)
	var enemies: Array = e.units.filter(func(t): return t.alive and not t.corpse and t.team == "human")
	var best: Dictionary = {}
	var best_score := -INF
	for ally in allies:
		if int(ally.get("blessing",0)) > 0: continue
		var a := {"actor":id,"kind":"BLESSING","target":ally.id}
		if not e.validate(a): continue
		var d: Dictionary = e.unit_definition(ally)
		var nearest := 999
		for enemy in enemies: nearest = mini(nearest,Hollow.distance(Rules.cell(ally.position),Rules.cell(enemy.position)))
		# Support units about to engage; multi-hit and ranged attacks use the buff well.
		var score: float = 20-nearest + (6 if d.normal == "CHOP" else 0) + (3 if d.has("ranged_range") else 0) + mini(5,int(ally.max_hp)-int(ally.hp))
		if score > best_score:
			best_score = score
			best = a
	if not best.is_empty(): return best
	if allies.is_empty(): return end
	var origin := Rules.cell(u.position)
	var paths: Dictionary = e.paths(id)
	var point := origin
	var distance_to_allies := 999
	for ally in allies: distance_to_allies = mini(distance_to_allies,Hollow.distance(origin,Rules.cell(ally.position)))
	for p in paths:
		if paths[p].size() != 1: continue
		if enemies.any(func(t): return Hollow.distance(p,Rules.cell(t.position)) <= 3): continue
		var closest := 999
		for ally in allies: closest = mini(closest,Hollow.distance(p,Rules.cell(ally.position)))
		if closest < distance_to_allies:
			point = p
			distance_to_allies = closest
	return end if point == origin else {"actor":id,"kind":"MOVE","cell":Rules.packed(point)}

func fixture(choices: Array, stage: int, seed_value: int):
	var c = Campaign.new(2)
	c.start_new(seed_value)
	var index := 0
	while c.stage != stage or c.state != "battle":
		if c.state == "choice":
			assert(c.choose_followers(choices[index]))
			index += 1
			c.advance()
		else:
			for u in c.battle.units.duplicate():
				if u.alive and u.team == "human": c.battle.die(u)
			assert(c.resolve(c.battle) and c.confirm_rewards())
			c.advance()
	return c.battle

func run():
	var report: Array = []
	var args := OS.get_cmdline_user_args()
	var samples := 2 if "--pilot" in args else cases.size()
	var seeds := 1 if "--pilot" in args else 2
	var policies := ["rush","focus","hold","support"]
	var first_sample := 0
	var only_stage := 0
	var seed_base := 1700
	for arg in args:
		if arg.begins_with("--policy="): policies = [arg.trim_prefix("--policy=")]
		if arg.begins_with("--sample="):
			first_sample = int(arg.trim_prefix("--sample="))
			samples = first_sample+1
		if arg.begins_with("--stage="): only_stage = int(arg.trim_prefix("--stage="))
		if arg.begins_with("--seed="): seed_base = int(arg.trim_prefix("--seed="))
	for sample in range(first_sample,samples):
		for seed_index in seeds:
			for stage in [3,6,9]:
				if only_stage != 0 and only_stage != stage: continue
				for policy in policies:
					strategy = policy
					var e = fixture(cases[sample],stage,seed_base+seed_index)
					ordered_round = -1
					issued_round = -1
					Human.cached_steps.clear()
					var actions := 0
					var allied_count: int = e.units.filter(func(u): return u.team == "undead").size()
					var enemy_count: int = e.units.filter(func(u): return u.team == "human").size()
					while e.winner == "" and e.round_number <= 30 and actions < 2400:
						var a: Dictionary
						if e.phase == "human":
							var id: String = e.human_order[e.human_index]
							a = Human.choose_action(e.observation(),e.actions(id))
						elif e.active_hollow() != "": a = Hollow.choose_action(e)
						else: a = lady_action(e,e.active_undead())
						assert(e.validate(a),str(a))
						e.execute(a)
						actions += 1
					var row := {"sample":sample,"seed":seed_base+seed_index,"stage":stage,"policy":policy,"allies":allied_count,"enemies":enemy_count,"winner":e.winner,"rounds":e.round_number,"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()}
					report.append(row)
					print(JSON.stringify(row))
					var suffix: String = "_"+str(policies[0]) if policies.size() == 1 else ""
					if "--sample="+str(first_sample) in args: suffix += "_sample%d" % first_sample
					if only_stage != 0: suffix += "_stage%d" % only_stage
					if seed_base != 1700: suffix += "_seed%d" % seed_base
					var file = FileAccess.open("user://route_two_tactics"+suffix+".json",FileAccess.WRITE)
					file.store_string(JSON.stringify(report,"  "))
					file.close()
	quit()
