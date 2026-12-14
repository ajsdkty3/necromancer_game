extends "res://tests/compare_route_two_tactics.gd"
func run():
	var report: Array = []
	for first in Campaign.TIER_ONE.size():
		for second in range(first,Campaign.TIER_ONE.size()):
			var c := Campaign.new(2)
			c.start_new(801)
			var bundle := {}
			for index in [first,second]:
				var kind: String = Campaign.TIER_ONE[index]
				bundle[kind] = int(bundle.get(kind,0))+1
			c.nodes["1"].offers = [bundle]
			c.choose_followers(0)
			c.advance()
			var e = c.battle
			Human.cached_steps.clear()
			var count := 0
			while e.winner == "" and e.round_number <= 25 and count < 700:
				var action: Dictionary
				if e.phase == "human":
					var id: String = e.human_order[e.human_index]
					action = Human.choose_action(e.observation(),e.actions(id))
				elif e.active_hollow() != "": action = Hollow.choose_action(e)
				else: action = support_action(e,e.active_undead())
				assert(e.validate(action),str(action))
				e.execute(action)
				count += 1
			var row := {"party":bundle,"winner":e.winner,"rounds":e.round_number}
			report.append(row)
			print(JSON.stringify(row))
	var file := FileAccess.open("user://route_two_openers.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	quit()
