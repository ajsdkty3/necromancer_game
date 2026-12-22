extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
func _initialize(): call_deferred("run")
func run():
	var event_counts := {"choice":0,"remains":0,"choose_unit":0,"choose_system":0}
	for seed_value in 150:
		var c = Route.new()
		c.start_new(seed_value)
		assert(c.nodes.size() == 11 and c.last_stage == 11 and not c.uses_branching_map)
		var count := 0
		for depth in range(1,12):
			var n: Dictionary = c.nodes[str(depth)]
			if n.kind == "battle":
				count += 1
				assert(depth in [3,5,7,9,11])
				var total := 0
				var power := 0
				for kind in n.encounters[0].enemies:
					assert(kind != "gor")
					var amount: int = n.encounters[0].enemies[kind]
					total += amount
					power += amount*int(c.definitions[kind].tier)
				assert(total >= 4 and total <= 10)
				assert(power == {3:4,5:6,7:9,9:11,11:15}[depth])
			elif n.kind == "choice":
				if depth == 1:
					assert(n.recruit_mode == "opening" and n.systems == [3] and n.offers.size() == 1)
					assert(n.offers[0].size() == 3)
					for kind in n.offers[0]: assert(kind in c.SYSTEM_POOLS[3] and n.offers[0][kind] == 1)
				elif n.recruit_mode == "choose_unit":
					assert(n.offers.size() == c.SYSTEM_POOLS[n.system].size())
					for i in n.offers.size(): assert(n.offers[i] == {c.SYSTEM_POOLS[n.system][i]:1})
				else:
					assert(n.recruit_mode == "choose_system" and n.offers.size() == c.SYSTEM_POOLS.size())
					for i in n.offers.size():
						assert(n.offers[i].size() == 1 and n.offers[i].keys()[0] in c.SYSTEM_POOLS[i] and n.offers[i].values()[0] == 1)
				if depth > 2:
					event_counts.choice += 1
					event_counts[n.recruit_mode] += 1
			else:
				assert(n.kind == "event" and n.event == "remains" and n.dice >= 1 and n.dice <= 6)
				event_counts.remains += 1
			if depth == 2: assert(n.kind == "choice" and n.recruit_mode == "choose_unit")
		assert(count == 5)
		var identical = Route.new()
		identical.start_new(seed_value)
		assert(identical.nodes == c.nodes)
		if seed_value >= 8: continue
		while c.state != "complete":
			match c.state:
				"choice":
					var before_count: int = c.roster.size()
					assert(not c.choose_followers(-1) and not c.choose_followers(c.node().offers.size()))
					assert(c.choose_followers(0))
					assert(c.roster.size() == before_count + (3 if c.stage == 1 else 1))
					assert(not c.choose_followers(0))
				"event": assert(c.roll_remains() >= 1 and c.roll_remains() == 0)
				"camp": c.advance()
				"battle":
					var e = c.battle
					assert(e.width == 14 and e.height == 10)
					if c.stage == 3: assert(c.roster.size() == 5)
					var before_roster: int = c.roster.size()
					for u in e.units.duplicate():
						if u.team == "human" and u.alive: e.die(u)
					var before: int = c.corpse_remains
					assert(c.resolve(e) and c.corpse_remains == before+c.encounter_power(c.stage))
					assert(c.roster.size() == before_roster, "No battle resurrection reward")
					assert(not c.resolve(e), "Reward cannot be claimed twice")
				"reward": assert(c.confirm_rewards())
				_: assert(false)
	var share: float = float(event_counts.choice)/(event_counts.choice+event_counts.remains)
	assert(share > 0.53 and share < 0.67)
	var unit_share: float = float(event_counts.choose_unit)/event_counts.choice
	assert(unit_share > 0.4 and unit_share < 0.6)
	var c = Route.new()
	c.start_new(15)
	c.choose_followers(0)
	c.corpse_remains = 100
	assert(c.recruit_with_remains() and c.corpse_remains == 97)
	assert(c.confidant_price() == 5 and c.buy_confidant("revenant") and c.corpse_remains == 92)
	var elite_id: String = c.roster.back().id
	assert(not c.buy_confidant("revenant"))
	assert(c.confidant_price() == 10 and c.corpse_return_value(elite_id) == 5)
	assert(c.return_servant_to_remains(elite_id) and c.corpse_remains == 97 and c.confidant_price() == 10)
	assert(c.buy_confidant("silas") and c.corpse_remains == 87 and c.confidant_price() == 15)
	assert(c.corpse_return_value("pale_lady") == 0 and not c.return_servant_to_remains("pale_lady"))
	c.grant_followers({"skeleton_sword":1,"rotfly":1,"flydemon":1})
	var sword: Dictionary = c.roster[-3]
	assert(c.corpse_return_value(sword.id) == 1 and c.corpse_return_value(c.roster[-2].id) == 2 and c.corpse_return_value(c.roster[-1].id) == 3)
	var defeat = Route.new()
	defeat.start_new(42)
	while defeat.state != "battle":
		if defeat.state == "choice": defeat.choose_followers(0)
		elif defeat.state == "event": defeat.roll_remains()
		else: defeat.advance()
	defeat.battle.die(defeat.battle.unit("pale_lady"))
	assert(defeat.battle.winner == "human" and defeat.resolve(defeat.battle) and defeat.state == "defeated")
	assert(defeat.retry() == null)
	print("PASS route two: 150 seeds, fixed 5 battles, 11 nodes, exact power, 60/40 and 50/50 recruitment, 8 complete flows, corpse-only rewards, refunds; events ",event_counts)
	quit()
