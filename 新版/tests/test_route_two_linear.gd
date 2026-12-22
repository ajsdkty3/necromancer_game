extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
func _initialize(): call_deferred("run")
func run():
	var event_counts := {"choice":0,"remains":0}
	for seed_value in 150:
		var c = Route.new()
		c.start_new(seed_value)
		assert(c.nodes.size() == 12 and not c.uses_branching_map)
		var count := 0
		for depth in range(1,13):
			var n: Dictionary = c.nodes[str(depth)]
			if n.kind == "battle":
				count += 1
				assert(depth >= 4)
				var enemies: Dictionary = n.encounters[0].enemies
				assert(not enemies.has("gor"))
				var total := 0
				var power := 0
				for kind in enemies:
					total += enemies[kind]
					power += enemies[kind]*int(c.definitions[kind].tier)
				assert(total >= 6 and total <= 10)
				assert(power >= depth+2-floori(depth/2.0) and power <= depth+2+floori(depth/2.0))
			elif n.kind == "choice":
				assert(n.offers.size() == 3)
				var seen := []
				for offer in n.offers:
					assert(offer.size() == 1 and offer.keys()[0] not in seen)
					seen.append(offer.keys()[0])
					assert(offer.values()[0] == (2 if depth <= 3 else 1))
				if depth >= 4: event_counts.choice += 1
			else:
				assert(n.kind == "event" and n.event == "remains" and n.dice >= 1 and n.dice <= 6)
				event_counts.remains += 1
			if depth <= 3: assert(n.kind == "choice")
		assert(count in [3,4])
		var identical = Route.new()
		identical.start_new(seed_value)
		assert(identical.nodes == c.nodes)
		if seed_value >= 8: continue
		while c.state != "complete":
			match c.state:
				"choice":
					var before_count: int = c.roster.size()
					assert(c.choose_followers(0))
					assert(c.roster.size() == before_count + (2 if c.stage <= 3 else 1))
					assert(not c.choose_followers(0))
				"event":
					assert(c.roll_remains() >= 1 and c.roll_remains() == 0)
				"camp": c.advance()
				"battle":
					var e = c.battle
					assert(e.width == 14 and e.height == 10)
					for u in e.units.duplicate():
						if u.team == "human" and u.alive: e.die(u)
					var before: int = c.corpse_remains
					assert(c.resolve(e) and c.corpse_remains == before+e.earned_corpse_remains())
				"reward": assert(c.confirm_rewards())
				_: assert(false)
	var share: float = float(event_counts.choice) / (event_counts.choice + event_counts.remains)
	assert(share > 0.74 and share < 0.86)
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
	assert(c.corpse_return_value(sword.id) == 2 and c.corpse_return_value(c.roster[-2].id) == 3 and c.corpse_return_value(c.roster[-1].id) == 4)
	var defeat = Route.new()
	defeat.start_new(42)
	while defeat.state != "battle":
		if defeat.state == "choice": defeat.choose_followers(0)
		elif defeat.state == "event": defeat.roll_remains()
		else: defeat.advance()
	defeat.battle.die(defeat.battle.unit("pale_lady"))
	assert(defeat.battle.winner == "human" and defeat.resolve(defeat.battle) and defeat.state == "defeated")
	assert(defeat.retry() == null)
	print("PASS linear route: 150 seeds, encounter budget, rewards once, 8 complete flows, economy, follower rewards; events ",event_counts)
	quit()
