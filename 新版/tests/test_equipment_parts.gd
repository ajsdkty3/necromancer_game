extends "res://tests/test_encirclement_actions.gd"
func run():
	var e = fixture([entry("source","hollow_skeleton_sword","undead",[4,4]),entry("target","brute","human",[5,4],"bandit"),entry("reserve","scavenger","human",[9,7],"bandit")])
	var source: Dictionary = e.unit("source")
	var target: Dictionary = e.unit("target")
	source.sacrifice_traits = ["wooden_shield","wooden_shield"]
	e.hit(target,source,5,"test",false,0,1,false,false,true,true)
	assert(source.hp == 7) # 5 - two equipped shields 2; no intrinsic sword shield.
	e.hit(target,source,1,"test",false,0,1,false,false,true,true)
	assert(source.hp == 7)
	source.sacrifice_traits = ["blood_fang","blood_fang","soul_particle","soul_particle"]
	target.morale = 10
	target.wounds = 0
	e.hit(source,target,1,"test",false,0,1,false,false,true,false)
	assert(target.wounds == 2 and target.morale == 7)
	var body: Dictionary = target.duplicate(true)
	body.id = "body"
	body.corpse = true
	body.team = "neutral"
	body.hp = 8
	body.max_hp = 10
	body.position = [4,3]
	e.units.append(body)
	source.hp = 1
	source.sacrifice_traits = ["ghoul_stomach","ghoul_stomach"]
	e.hit(source,body,1,"test",false,0,1,false,false,true,false)
	assert(source.hp == 3 and body.hp == 7)
	source.sacrifice_traits = ["ghost_head","ghost_head"]
	var hp: int = target.hp
	e.die(source)
	assert(target.hp == hp-4 and body.hp == 3)
	print("PASS equipment: five parts stack, shield parts stack, zero floor, wounds, morale, corpse healing, death blast")
	quit()
