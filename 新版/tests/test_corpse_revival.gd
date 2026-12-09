extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize():
	for seed_value in range(12):
		var c = Campaign.new()
		var e = preload("res://tests/fixtures/StartingBattle.gd").start(c,seed_value)
		var friend: Dictionary = e.unit("zombie_0")
		var enemy: Dictionary = e.unit(e.human_order[0])
		e.die(friend)
		e.die(enemy)
		var count: int = e.units.size()
		var rng_state: int = e.rng.state
		for turn in 20:
			e.begin_phase("undead")
			e.begin_phase("human")
		assert(not friend.alive and not enemy.alive)
		assert(e.unit(friend.id+"_corpse").alive and e.unit(enemy.id+"_corpse").alive)
		assert(e.units.size() == count and e.rng.state == rng_state,"no revival roll or new followers")
		assert(not e.events.any(func(event): return event.kind == "revival"))
		for u in e.units.duplicate():
			if u.alive and not u.corpse and u.team == "human": e.die(u)
		assert(c.resolve(e) and c.confirm_rewards())
		assert(c.roster.size() == 4 and c.roster.any(func(u): return u.id == friend.id and u.hp == u.max_hp),"fallen follower returns after battle without adding duplicates")
	print("No revival: both sides leave corpses, no random revival or reward replacements across 12 seeds passed")
	quit()
