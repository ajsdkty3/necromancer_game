extends "res://tests/test_encirclement_actions.gd"

func run():
	for spec in [["revenant","CLEAVE",40,40,0,0,11], ["revenant","CLEAVE",40,40,2,1,12], ["bound_executioner","EXECUTION",40,40,0,0,7], ["bound_executioner","EXECUTION",19,40,0,0,11], ["bound_executioner","EXECUTION",20,40,0,0,7], ["bound_executioner","EXECUTION",19,40,2,1,13]]:
		var e := fixture([entry("actor",spec[0],"undead",[3,4]), entry("a","hollow_zombie","undead",[4,3]), entry("b","hollow_zombie","undead",[4,5]), entry("target","brute","human",[4,4],"bandit"), entry("reserve","brute","human",[9,7],"bandit")])
		e.undead_order = ["actor","a","b"]
		e.unit("actor").blessing = spec[4]
		e.unit("actor").bruises = spec[5]
		e.unit("target").hp = spec[2]
		e.unit("target").max_hp = spec[3]
		attack(e,"actor",spec[1],"target")
		assert(e.unit("target").hp == spec[2]-spec[6],str(spec))
	var e := fixture([entry("actor","revenant","undead",[3,4]),entry("a","hollow_zombie","undead",[4,3]),entry("b","hollow_zombie","undead",[4,5]),entry("target","brute","human",[4,4],"bandit"),entry("reserve","brute","human",[9,7],"bandit")])
	e.undead_order = ["actor","a","b"]
	assert(not e.validate({"actor":"actor","kind":"SWEEP"}))
	e.unit("actor").ap = 8
	e.unit("actor").max_ap = 8
	assert(e.surrounded(e.unit("actor"),e.unit("target")))
	e.execute({"actor":"actor","kind":"SWEEP"})
	assert(e.unit("target").hp == 15)
	assert(e.unit("a").hp == 10 and e.unit("b").hp == 10)
	assert(e.unit("actor").ap == 0)
	print("Fixed damage formulas and sweep exemption passed")
	quit()
