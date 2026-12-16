extends "res://tests/compare_route_two_tactics.gd"
## Isolated late-battle samples: prior battles are fixture setup, not claimed victories.
func run():
	var report: Array = []
	var seed_value := 20261
	var only_node := 0
	var only_variant := -1
	var only_tactic := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seed_value = int(arg.trim_prefix("--seed="))
		if arg.begins_with("--node="): only_node = int(arg.trim_prefix("--node="))
		if arg.begins_with("--variant="): only_variant = int(arg.trim_prefix("--variant="))
		if arg.begins_with("--tactic="): only_tactic = arg.trim_prefix("--tactic=")
	for stage in [8,10]:
		if only_node != 0 and stage != only_node: continue
		for variant in 2:
			if only_variant >= 0 and variant != only_variant: continue
			for tactic in ["advance","hold"]:
				if only_tactic != "" and tactic != only_tactic: continue
				var c := Campaign.new(2)
				c.start_new(seed_value)
				while true:
					if c.state == "choice":
						var best := 0
						var value := -1.0
						for i in 3:
							var score := 0.0
							for kind in c.node().offers[i]:
								var d: Dictionary = c.definitions["hollow_"+kind]
								score += int(c.node().offers[i][kind])*(float(d.hp)+float(d.damage)*2)
							if score > value:
								value = score
								best = i
						assert(c.choose_followers(best))
						var ranked: Array = c.roster.filter(func(m): return Campaign.formation_row(m) == 0)
						ranked.sort_custom(func(a,b): return float(c.definitions[a.type].hp)+float(c.definitions[a.type].damage)*2 > float(c.definitions[b.type].hp)+float(c.definitions[b.type].damage)*2)
						c.formation.clear()
						for m in c.roster: c.formation[m.id] = -1
						c.formation.pale_lady = 6
						var slots := [5,7,4,8,3,9,2,10,1]
						for i in mini(9,ranked.size()): c.formation[ranked[i].id] = slots[i]
						if c.stage+1 == stage: c.encounters[stage] = c.nodes[str(stage)].encounters[variant].duplicate(true)
						c.advance()
					if c.stage == stage: break
					for u in c.battle.units.duplicate():
						if u.alive and not u.corpse and u.team == "human": c.battle.die(u)
					assert(c.resolve(c.battle) and c.confirm_rewards())
					c.advance()
				var e = c.battle
				issued_round = -1
				Human.cached_steps.clear()
				var calls := 0
				print("START ",stage," ",variant," ",tactic)
				while e.winner == "" and e.round_number <= 35 and calls < 2400:
					var action: Dictionary
					if e.phase == "human": action = Human.choose_action(e.observation(),e.actions(e.human_order[e.human_index]))
					elif e.active_hollow() != "": action = Hollow.choose_action(e)
					else:
						var id: String = e.active_undead()
						var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
						if issued_round != e.round_number and not enemies.is_empty():
							enemies.sort_custom(func(a,b): return Hollow.distance(Rules.cell(e.unit(id).position),Rules.cell(a.position)) < Hollow.distance(Rules.cell(e.unit(id).position),Rules.cell(b.position)))
							action = {"actor":id,"kind":"ORDER_DEFEND" if tactic == "hold" else "ORDER_ATTACK","cell":[6,7] if tactic == "hold" else enemies[0].position}
							issued_round = e.round_number
							if not e.validate(action): action = support_action(e,id)
						else: action = support_action(e,id)
					assert(e.validate(action),str(action))
					e.execute(action)
					calls += 1
				var row := {"seed":seed_value,"node":stage,"variant":variant,"tactic":tactic,"winner":e.winner,"rounds":e.round_number,"calls":calls,"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()}
				report.append(row)
				print(JSON.stringify(row))
				var file := FileAccess.open("user://late_route_two_%d_%d_%d_%s.json" % [seed_value,only_node,only_variant,only_tactic],FileAccess.WRITE)
				file.store_string(JSON.stringify(report,"  "))
	quit()
