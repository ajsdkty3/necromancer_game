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
	var e = Rules.new(42,true,1,setup)
	var bandit: Dictionary = e.unit("bandit")
	var undead: Dictionary = e.unit("undead")
	assert(bandit.morale == 10 and not undead.has("morale"))
	e.hit(undead,bandit,3,"test")
	assert(bandit.hp == bandit.max_hp-3 and bandit.morale == 9)
	e.die(e.unit("ally"))
	assert(bandit.morale == 1 and bandit.alive and not bandit.get("fled",false) and e.unit("bandit_corpse").is_empty())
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
		assert(e.unit_definition(bandit).damage == e.definitions.brute.damage)
		e.hit(undead,bandit,3,"test")
		assert(bandit.hp == bandit.max_hp-5,"collapse does not increase incoming damage")
		e.phase = "human"
		e.human_order = ["bandit","ally"]
		e.human_index = 0
		e.begin_phase("human")
		assert(not e.can_act(bandit) and e.actions(bandit.id).is_empty())
		e.finish_unit(bandit)
		assert(bandit.morale == 0 and bandit.morale_collapsed and not e.can_act(bandit))
		e.finish_phase("human")
		e.begin_phase("undead")
		assert(bandit.morale == 0 and bandit.morale_collapsed,"remains collapsed through opponent turn")
		e.begin_phase("human")
		assert(bandit.morale == 5 and not bandit.morale_collapsed)
		assert(e.can_act(bandit),"can act again only after skipping the prior turn")
		# Wounds do not lower morale. A later collapse waits for a full turn.
		bandit.morale = 1
		bandit.wounds = 2
		e.finish_unit(bandit)
		assert(bandit.morale == 1 and not bandit.morale_collapsed)
		e.lose_morale(bandit,1)
		assert(bandit.morale_collapsed and bandit.morale == 0)
		e.begin_phase("human")
		bandit.hp = 1
		bandit.wounds = 1
		e.finish_unit(bandit)
		assert(not bandit.alive and bandit.morale == 0)
	print("Bandit morale: damage rounding, ally death, last survivor, and deterministic collapse passed")
	quit()
