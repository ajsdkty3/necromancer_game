extends "res://tests/compare_route_two_tactics.gd"
func run():
	var report: Array = []
	var samples := 3
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--samples="): samples = int(arg.trim_prefix("--samples="))
	for sample in samples:
		var c := Campaign.new(2)
		c.start_new(20260+sample)
		while c.state != "complete":
			if c.state == "choice":
				var best := 0
				var score := -INF
				for i in 3:
					var value := 0.0
					for kind in c.node().offers[i]:
						var d: Dictionary = c.definitions["hollow_"+kind]
						value += int(c.node().offers[i][kind])*(float(d.hp)+float(d.damage)*2)
					if sample == 1: value = float(i == 0)
					if sample == 2: value = -value
					if value > score:
						score = value
						best = i
				assert(c.choose_followers(best))
				# Select the nine strongest servants; keep central lane open.
				var ranked: Array = c.roster.filter(func(m): return Campaign.formation_row(m) == 0)
				ranked.sort_custom(func(a,b): return float(c.definitions[a.type].hp)+float(c.definitions[a.type].damage)*2 > float(c.definitions[b.type].hp)+float(c.definitions[b.type].damage)*2)
				c.formation.clear()
				for m in c.roster: c.formation[m.id] = -1
				c.formation.pale_lady = 5
				var slots := [4,6,3,7,2,8,1,9,0]
				for i in mini(9,ranked.size()): c.formation[ranked[i].id] = slots[i]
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
			var row := {"sample":sample,"node":c.stage,"winner":e.winner,"rounds":e.round_number,"actions":count,"ms":Time.get_ticks_msec()-started,"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()}
			report.append(row)
			print(JSON.stringify(row))
			var file := FileAccess.open("user://route_two_undead_balance.json",FileAccess.WRITE)
			file.store_string(JSON.stringify(report,"  "))
			file.close()
			if e.winner != "undead": break
			assert(c.resolve(e) and c.confirm_rewards())
			if c.stage < c.last_stage: c.advance()
	quit()
