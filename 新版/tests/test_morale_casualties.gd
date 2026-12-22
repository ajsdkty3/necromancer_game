extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
func fixture(count: int):
	var entries: Array = [{"id":"player","type":"revenant","team":"undead","position":[0,0]}]
	for i in count:
		entries.append({"id":"b%d" % i,"type":"butcher","team":"human","faction":"bandit","position":[i+1,2]})
	return Rules.new(42,true,1,{"width":12,"height":6,"obstacles":[],"units":entries})
func _initialize():
	for count in [5,6]:
		var e = fixture(count)
		var target: Dictionary = e.unit("b%d" % (count-1))
		var rng_state: int = e.rng.state
		e.die(e.unit("b0"))
		assert(target.morale == 9)
		e.die(e.unit("b1"))
		assert(target.morale == 8)
		e.die(e.unit("b2"))
		assert(target.morale == 2,"third casualty deducts 1 death morale plus 5 half-loss morale")
		assert(e.morale_half_loss_applied.human and e.rng.state == rng_state)
		var clone = Planner.restore(e.observation())
		assert(clone.observation() == e.observation(),"AI preserves one-time casualty state")
		for state in [e,clone]:
			state.die(state.unit("b3"))
			assert(state.unit(target.id).morale == 1,"half penalty never repeats")
			assert(state.unit(target.id).alive and not state.unit(target.id).get("fled",false))
			assert(state.winner == "")
	var e = fixture(2)
	e.unit("b1").morale = 1
	e.lose_morale(e.unit("b1"),1)
	e.die(e.unit("b0"))
	assert(e.unit("b1").morale == 0 and e.unit("b1").morale_collapsed,"last-survivor rule cannot revive collapsed morale")
	assert(e.unit("b1").alive and not e.unit("b1").get("fled",false) and e.unit("b1_corpse").is_empty())
	for count in [6,7,8,9]:
		e = fixture(count)
		var threshold := floori(count/3.0)
		for i in count-threshold:
			assert(e.winner == "")
			e.die(e.unit("b%d" % i))
		assert(e.winner == "")
		assert(not e.events.any(func(event): return event.kind == "flee"))
		assert(e.units.filter(func(u): return u.get("fled",false)).is_empty())
		assert(e.units.filter(func(u): return u.corpse).size() == count-threshold)
		for i in range(count-threshold,count):
			assert(e.winner == "")
			e.die(e.unit("b%d" % i))
		assert(e.winner == "undead")
		assert(e.defeated_enemies().size() == count)
		assert(e.units.filter(func(u): return u.corpse).size() == count)
	print("PASS casualties: morale preserved, no fleeing at any casualty threshold, victory only after last death, all defeated enemies reward eligible")
	quit()
