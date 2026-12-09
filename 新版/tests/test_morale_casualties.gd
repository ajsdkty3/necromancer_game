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
		assert(target.morale == 4,"third casualty crosses rounded-up half threshold")
		assert(e.morale_half_loss_applied.human and e.rng.state == rng_state)
		var clone = Planner.restore(e.observation())
		assert(clone.observation() == e.observation(),"AI preserves one-time casualty state")
		for state in [e,clone]:
			state.die(state.unit("b3"))
			assert(state.unit(target.id).morale == (1 if count == 5 else 3),"half penalty never repeats; last survivor capped at one")
	var e = fixture(2)
	e.unit("b1").morale = 1
	e.lose_morale(e.unit("b1"),1)
	e.die(e.unit("b0"))
	assert(e.unit("b1").morale == 0 and e.unit("b1").morale_collapsed,"last-survivor rule cannot revive collapsed morale")
	e = fixture(6)
	for i in 5:
		e.unit("b5").morale = 10
		e.die(e.unit("b%d" % i))
	assert(e.unit("b5").morale == 1)
	print("Morale casualties: fixed losses, ceil-half once, snapshot replay and last survivor passed")
	quit()
