extends "res://tests/test_encirclement_actions.gd"

func run():
	for stacks in [0,1,2,3,5,16]:
		var e := fixture([entry("actor","revenant","undead",[3,4]),entry("target","brute","human",[4,4],"bandit"),entry("reserve","brute","human",[9,7],"bandit")])
		var u := e.unit("target")
		u.wounds = stacks
		var hp: int = u.hp
		var morale: int = u.morale
		var remaining: int = stacks
		while remaining > 0:
			e.finish_unit(u)
			hp -= 1
			remaining = floori(remaining / 2.0)
			assert(u.hp == hp and u.wounds == remaining)
			assert(u.morale == morale)
		e.finish_unit(u)
		assert(u.hp == hp)
	var e := fixture([entry("actor","revenant","undead",[3,4]),entry("target","brute","human",[4,4],"bandit"),entry("reserve","brute","human",[9,7],"bandit")])
	e.unit("target").hp = 1
	e.unit("target").wounds = 8
	e.finish_unit(e.unit("target"))
	assert(not e.unit("target").alive)
	print("Fixed wound tick: 0/1/2/3/5/16 stacks, decay, morale and lethal tick passed")
	quit()
