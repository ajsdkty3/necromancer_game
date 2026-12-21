extends "res://tests/test_encirclement_actions.gd"
func battle(kind: String):
	var e = fixture([entry("actor","hollow_"+kind,"undead",[3,4]),entry("target","brute","human",[4,4]),entry("reserve","scavenger","human",[9,7])])
	e.unit("target").hp = 100
	e.unit("target").max_hp = 100
	return e
func run():
	for stacks in [0,1,8]:
		var e = battle("butcher")
		e.unit("target").wounds = stacks
		attack(e,"actor","LACERATE","target")
		assert(e.unit("target").hp == 100-4-(4 if stacks > 0 else 0))
		assert(e.unit("target").wounds == stacks)
	for stacks in [0,1,8]:
		var e = battle("executioner")
		e.unit("target").wounds = stacks
		assert(not e.actions("actor",false).any(func(a): return a.kind == "SLAUGHTER"))
		attack(e,"actor","EXECUTION","target")
		assert(e.unit("target").hp == 100-5-stacks)
		assert(e.unit("target").wounds == 0)
	var e = battle("dog")
	attack(e,"actor","BITE","target")
	assert(e.unit("target").hp == 99 and e.unit("target").wounds == 0)
	e = battle("scavenger")
	attack(e,"actor","CARVE","target")
	assert(e.unit("target").hp == 97 and e.unit("target").wounds == 1)
	e = battle("vagrant")
	e.unit("target").position = [5,4]
	assert(e.validate({"actor":"actor","kind":"STONE","target":"target"}))
	attack(e,"actor","STONE","target")
	assert(e.unit("target").hp == 99 and e.unit("target").bruises == 1)
	e.unit("actor").ap = 6
	e.unit("target").position = [6,4]
	assert(not e.validate({"actor":"actor","kind":"STONE","target":"target"}))
	e = battle("raider")
	attack(e,"actor","CHOP","target")
	assert(e.unit("target").hp == 92)
	e = battle("headhunter")
	attack(e,"actor","HAMSTRING","target")
	assert(e.unit("target").hp == 97 and e.unit("target").wounds == 4)
	e = battle("whipper")
	attack(e,"actor","SLASH","target")
	assert(e.unit("target").hp == 99 and e.unit("target").wounds == 1 and e.unit("actor").ap == 3)
	var simulated = Planner.restore(battle("executioner").observation())
	simulated.unit("target").wounds = 6
	attack(simulated,"actor","EXECUTION","target")
	assert(simulated.unit("target").hp == 89 and simulated.unit("target").wounds == 0)
	print("PASS bandit revision: wound synergies, no dog wounds, ranged distance, multi-hit, simulation")
	quit()
