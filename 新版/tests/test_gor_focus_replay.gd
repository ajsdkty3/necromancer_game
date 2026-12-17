extends "res://tests/simulate_route_three.gd"
## Replay retained player formations against the current boss lineup with event capture; no combat/AI rules are changed.
func run():
	careful = true
	var reports: Array = []
	for level in [7,8]:
		var e = Rules.new(-1,true,level)
		issued_round = -1
		Human.cached_steps.clear()
		var hooks: Array = []
		var history: Array = []
		var count := 0
		var hook_casts := 0
		while e.winner == "" and e.round_number <= 35 and count < 1800:
			var phase: String = e.phase
			var round_number: int = e.round_number
			var action: Dictionary
			if phase == "human":
				var id: String = e.human_order[e.human_index]
				action = Human.choose_action(e.observation(),e.actions(id))
			elif e.active_hollow() != "": action = Hollow.choose_action(e)
			else: action = player_action(e,e.active_undead())
			assert(e.validate(action),str(action))
			var events: Array = e.execute(action)
			var brief: Array = []
			if phase == "human" and action.kind == "BLOOD_HOOK": hook_casts += 1
			for event in events:
				var copy: Dictionary = event.duplicate()
				copy.erase("state")
				brief.append(copy)
				if phase == "human" and action.kind == "BLOOD_HOOK" and event.kind == "move" and event.message.contains("被血钩拖动"):
					var victim: Dictionary = e.unit(event.actor)
					if victim.corpse or victim.team != "undead": continue
					hooks.append({"round":round_number,"target":victim.id,"name":victim.name,"type":victim.type,"from":event.from,"to":event.to,"hp_after_hook":int(victim.hp),"followup_attacks":[],"followup_damage":0,"attackers":[],"max_adjacent_enemies":0,"surrounded":false,"killed_same_enemy_turn":false})
				for hook in hooks:
					if hook.round != round_number or phase != "human": continue
					var targets: Array = event.state.units.filter(func(u): return u.id == hook.target)
					if targets.is_empty(): continue
					var victim: Dictionary = targets[0]
					if victim.alive:
						var adjacent: int = event.state.units.filter(func(u): return u.alive and not u.corpse and u.team == "human" and Rules.adjacent4(Rules.cell(u.position),Rules.cell(victim.position))).size()
						hook.max_adjacent_enemies = maxi(hook.max_adjacent_enemies,adjacent)
						hook.surrounded = hook.surrounded or adjacent >= 3
					if event.kind == "damage" and event.get("original_target","") == hook.target and event.source != action.get("actor",""):
						continue
					if event.kind == "damage" and event.get("original_target","") == hook.target:
						var source: Dictionary = e.unit(event.source)
						if source.team == "human" and source.type != "gor":
							if source.id not in hook.attackers: hook.attackers.append(source.id)
							hook.followup_attacks.append({"source":source.id,"name":source.name,"action":action.kind,"hp_loss":event.hp_loss,"hp_before":event.hp_before,"hp_after":event.hp_after,"formula":event.message})
							hook.followup_damage += int(event.hp_loss)
					if not victim.alive: hook.killed_same_enemy_turn = true
			history.append({"round":round_number,"phase":phase,"action":action,"events":brief})
			count += 1
		var survivors: int = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()
		assert(e.winner != "","Boss replay must reach a terminal state")
		var report := {"level":level,"source_run_seed":e.setup.source_run_seed,"winner":e.winner,"rounds":e.round_number,"survivors":survivors,"hook_casts":hook_casts,"pulls":hooks,"pulled_killed":hooks.filter(func(h): return h.killed_same_enemy_turn).size(),"surround_followup_kills":hooks.filter(func(h): return h.surrounded and h.killed_same_enemy_turn and h.followup_damage > 0).size(),"multi_attacker_kills":hooks.filter(func(h): return h.attackers.size() >= 2 and h.killed_same_enemy_turn).size()}
		reports.append(report)
		print(JSON.stringify(report))
		var file = FileAccess.open("res://tests/reports/gor_fixed_lineup_replay_%d.json" % e.setup.source_run_seed,FileAccess.WRITE)
		file.store_string(JSON.stringify({"summary":report,"timeline":history},"  "))
		file.close()
	var file = FileAccess.open("res://tests/reports/gor_fixed_lineup_summary.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(reports,"  "))
	file.close()
	print("PASS both retained formations tested against updated boss lineup; hook coordination recorded")
	quit()
