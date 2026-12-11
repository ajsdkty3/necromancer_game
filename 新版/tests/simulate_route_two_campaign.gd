extends "res://tests/compare_route_two_tactics.gd"
## A complete run with actual victories (no skipped battles).
func run():
	var c = Campaign.new(2)
	c.start_new(1700)
	var choices: Array = cases[2]
	var choice_index := 0
	var report: Array = []
	while c.state != "complete":
		if c.state == "choice":
			assert(c.choose_followers(choices[choice_index]))
			choice_index += 1
			c.advance()
			continue
		var e = c.battle
		strategy = "rush" if c.stage == 3 else "focus"
		ordered_round = -1
		issued_round = -1
		Human.cached_steps.clear()
		var actions := 0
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
		var row := {"stage":c.stage,"policy":strategy,"winner":e.winner,"rounds":e.round_number,"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size()}
		report.append(row)
		print(JSON.stringify(row))
		var file = FileAccess.open("user://route_two_campaign.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"seed":1700,"choices":choices,"results":report},"  "))
		file.close()
		if e.winner != "undead":
			quit(1)
			return
		assert(c.resolve(e) and c.confirm_rewards())
		if c.stage < c.last_stage: c.advance()
	print("Route two complete: three actual victories, no forced battle outcomes")
	quit()
