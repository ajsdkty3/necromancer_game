extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize(): call_deferred("run")
func run():
	for sample in 324:
		var c = Campaign.new(2)
		c.start_new(42)
		assert(c.last_stage == 9 and c.roster.size() == 1)
		var code := sample
		var battles := 0
		var choices := 0
		while c.state != "complete":
			assert(c.relics.is_empty())
			if c.state == "choice":
				var count: int = c.node().offers.size()
				assert(c.choose_followers(code % count))
				code = floori(float(code)/count)
				choices += 1
				c.advance()
			else:
				assert(c.state == "battle" and c.stage in [3,6,9])
				battles += 1
				assert(c.battle.units.filter(func(u): return u.team == "undead").size() <= 12)
				var enemies: int = c.battle.units.filter(func(u): return u.team == "human").size()
				assert(enemies == {3:6,6:9,9:12}[c.stage])
				assert(enemies > c.battle.units.filter(func(u): return u.team == "undead").size(), "route two must not rely on a numerical player advantage")
				for u in c.battle.units.duplicate():
					if u.alive and u.team == "human": c.battle.die(u)
				assert(c.resolve(c.battle) and c.last_reward.is_empty())
				assert(c.confirm_rewards())
				if c.stage < c.last_stage: c.advance()
		assert(battles == 3 and choices == 6)
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(2)
	assert(scene.campaign.route_id == 2 and scene.campaign.state == "choice")
	scene.show_team()
	scene.show_route_state()
	scene.show_main_menu()
	scene.queue_free()
	print("Route two: all 324 choice paths, rewards, completion and UI smoke passed")
	quit()
