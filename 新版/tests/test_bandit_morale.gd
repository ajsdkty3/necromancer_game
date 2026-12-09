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
	assert(bandit.hp == 12 and bandit.morale == 9)
	mirror.state = e.rng.state
	var death_loss := mirror.randi_range(1,2)
	e.die(e.unit("ally"))
	assert(bandit.morale == 9-death_loss-5)
	assert(not e.unit("ally_corpse").has("morale"))
	for seed_value in 20:
		e = Rules.new(seed_value,true,1,setup)
		bandit = e.unit("bandit")
		undead = e.unit("undead")
		var rng_state: int = e.rng.state
		bandit.morale = 1
		e.hit(undead,bandit,2,"test")
		var copy = Planner.restore(e.observation())
		assert(copy.unit("bandit") == bandit)
		assert(e.events.any(func(event): return event.kind == "morale" and event.result == "collapse"))
		assert(bandit.morale_collapsed and bandit.morale == 0 and e.rng.state == rng_state)
		assert(e.unit_definition(bandit).damage == 3)
		e.hit(undead,bandit,3,"test")
		assert(bandit.hp == 10,"collapse does not increase incoming damage")
	print("Bandit morale: damage rounding, ally death, last survivor, and deterministic collapse passed")
	quit()
