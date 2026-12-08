extends SceneTree

const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func _initialize():
	var entries := [
		{"id":"bandit","type":"brute","team":"human","faction":"bandit","position":[2,2]},
		{"id":"ally","type":"vagrant","team":"human","faction":"bandit","position":[3,3]},
		{"id":"undead","type":"revenant","team":"undead","position":[1,2]}
	]
	var setup := {"width":8,"height":6,"obstacles":[],"units":entries}
	var mirror := RandomNumberGenerator.new()
	var e = Rules.new(42,true,1,setup)
	var bandit: Dictionary = e.unit("bandit")
	var undead: Dictionary = e.unit("undead")
	assert(bandit.morale == 10 and not undead.has("morale"))
	e.hit(undead,bandit,3,"test")
	assert(bandit.hp == 27 and bandit.morale == 9)
	mirror.state = e.rng.state
	var death_loss := mirror.randi_range(1,2)
	e.die(e.unit("ally"))
	assert(bandit.morale == 9-death_loss-5)
	assert(not e.unit("ally_corpse").has("morale"))
	for should_collapse in [false,true]:
		e = Rules.new(42,true,1,setup)
		bandit = e.unit("bandit")
		undead = e.unit("undead")
		for seed_value in 100:
			mirror.seed = seed_value
			if (mirror.randf() < 0.75) == should_collapse:
				e.rng.seed = seed_value
				break
		bandit.morale = 1
		e.hit(undead,bandit,2,"test")
		var copy = Planner.restore(e.observation())
		assert(copy.unit("bandit") == bandit)
		var expected := "collapse" if should_collapse else "resilient"
		assert(e.events.any(func(event): return event.kind == "morale" and event.result == expected))
		assert(bandit.get("morale_collapsed",false) == should_collapse)
		assert(e.unit_definition(bandit).damage == (3 if should_collapse else 5))
		assert(bandit.morale == (0 if should_collapse else 5))
		e.hit(undead,bandit,3,"test")
		assert(bandit.hp == (22 if should_collapse else 25))
	print("Bandit morale: damage rounding, ally death, last survivor, collapse, resilience, and snapshots passed")
	quit()
