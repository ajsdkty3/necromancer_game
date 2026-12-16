extends "res://tests/compare_route_two_tactics.gd"
func run():
	var report: Array = []
	var samples := 3
	var seed_base := 20260
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seed_base = int(arg.trim_prefix("--seed="))
		if arg.begins_with("--samples="): samples = int(arg.trim_prefix("--samples="))
	for sample in samples:
		var c := Campaign.new(2)
		c.start_new(seed_base+sample)
		while c.state != "complete":
			if c.state == "choice":
				var best := 0
				var score := -INF
				for i in 3:
					var value := 0.0
					for kind in c.node().offers[i]:
						var d: Dictionary = c.definitions["hollow_"+kind]
						value += int(c.node().offers[i][kind])*(build_value(d))
					if sample == 1: value = float(i == 0)
					if sample == 2: value = -value
					if value > score:
						score = value
						best = i
				assert(c.choose_followers(best))
				# Select the nine strongest servants; keep central lane open.
				var ranked: Array = c.roster.filter(func(m): return Campaign.formation_row(m) == 0)
				ranked.sort_custom(func(a,b): return build_value(c.definitions[a.type]) > build_value(c.definitions[b.type]))
				c.formation.clear()
				for m in c.roster: c.formation[m.id] = -1
				c.formation.pale_lady = 5
				var slots := [4,6,3,7,2,8,1,9,0]
				for i in mini(9,ranked.size()): c.formation[ranked[i].id] = slots[i]
				if "--guard" in OS.get_cmdline_user_args():
					var elites: Array = c.roster.filter(func(m): return Campaign.formation_row(m) == 1 and m.id != "pale_lady")
					for i in elites.size(): c.formation[elites[i].id] = 6+i
					var reserves := c.reserve_members()
					if c.stage >= 7 and reserves.size() >= 5 and elites.size() < 2:
						assert(c.sacrifice_batch_for_elite(reserves.slice(0,5).map(func(m): return m.id)))
				c.advance()
				continue
			var e = c.battle
			ordered_round = -1
			issued_round = -1
			Human.cached_steps.clear()
			var count := 0
			var started := Time.get_ticks_msec()
			while e.winner == "" and e.round_number <= 35 and count < 1800:
				var action: Dictionary
				if e.phase == "human":
					var id: String = e.human_order[e.human_index]
					action = Human.choose_action(e.observation(),e.actions(id))
				elif e.active_hollow() != "": action = Hollow.choose_action(e)
				else: action = support_action(e,e.active_undead())
				assert(e.validate(action),str(action))
				e.execute(action)
				count += 1
			var row := {"seed":seed_base+sample,"sample":sample,"node":c.stage,"winner":e.winner,"rounds":e.round_number,"actions":count,"ms":Time.get_ticks_msec()-started,"enemy_survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human").size(),"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()}
			report.append(row)
			print(JSON.stringify(row))
			var file := FileAccess.open("user://route_two_undead_balance.json",FileAccess.WRITE)
			file.store_string(JSON.stringify(report,"  "))
			file.close()
			if e.winner != "undead": break
			assert(c.resolve(e) and c.confirm_rewards())
			if c.stage < c.last_stage: c.advance()
	quit()

# Current commands: no AUTO_ATTACK. Issue one attack order each round, then support.
func support_action(e, id: String) -> Dictionary:
	if e.unit(id).type != "pale_lady": return guard_action(e,id)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if issued_round != e.round_number and not enemies.is_empty():
		var origin := Rules.cell(e.unit(id).position)
		enemies.sort_custom(func(a,b): return Hollow.distance(origin,Rules.cell(a.position)) < Hollow.distance(origin,Rules.cell(b.position)))
		var order := {"actor":id,"kind":"ORDER_ATTACK","cell":enemies[0].position}
		if e.validate(order):
			issued_round = e.round_number
			return order
	if "--careful" in OS.get_cmdline_user_args():
		var u: Dictionary = e.unit(id)
		if int(u.ap) < 4: return {"actor":id,"kind":"END_UNDEAD"}
		var origin := Rules.cell(u.position)
		var nearest := 999
		for enemy in enemies: nearest = mini(nearest,Hollow.distance(origin,Rules.cell(enemy.position)))
		if nearest <= 6 and int(u.ap) > 4:
			var best := origin
			var safest := nearest
			for point in e.paths(id):
				if Hollow.distance(origin,point) != 1: continue
				var distance := 999
				for enemy in enemies: distance = mini(distance,Hollow.distance(point,Rules.cell(enemy.position)))
				if distance > safest:
					safest = distance
					best = point
			if best != origin: return {"actor":id,"kind":"MOVE","cell":Rules.packed(best)}
	return super.support_action(e,id)

func build_value(d: Dictionary) -> float:
	var value := float(d.hp)+float(d.damage)*2
	if "--utility" in OS.get_cmdline_user_args():
		value += float({"SCREAM":20,"DETONATE":14,"REND":16,"CHOP":12,"SHOOT":8}.get(d.normal,0))
	return value

func guard_action(e, id: String) -> Dictionary:
	var actor: Dictionary = e.unit(id)
	var end := {"actor":id,"kind":"END_UNDEAD"}
	var targets: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if targets.is_empty(): return end
	targets.sort_custom(func(a,b): return int(a.hp) < int(b.hp))
	for target in targets:
		var hit := {"actor":id,"kind":"CLEAVE","target":target.id}
		if e.validate(hit): return hit
	var origin := Rules.cell(actor.position)
	var best := origin
	var distance := 999
	for target in targets: distance = mini(distance,Hollow.distance(origin,Rules.cell(target.position)))
	for point in e.paths(id):
		if Hollow.distance(origin,point) != 1: continue
		var nearest := 999
		for target in targets: nearest = mini(nearest,Hollow.distance(point,Rules.cell(target.position)))
		if nearest < distance:
			distance = nearest
			best = point
	return end if best == origin else {"actor":id,"kind":"MOVE","cell":Rules.packed(best)}
