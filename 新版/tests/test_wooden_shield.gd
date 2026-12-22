extends "res://tests/test_encirclement_actions.gd"

func run():
	var e = fixture([entry("archer","headhunter","human",[1,4],"bandit"),entry("sword","hollow_skeleton_sword","undead",[4,4]),entry("brute","brute","human",[5,4],"bandit")],"human")
	e.unit("sword").sacrifice_traits = ["wooden_shield"]
	e.definitions.headhunter.damage = 4
	e.definitions.headhunter.wound_stacks = 0
	e.human_order = ["archer","brute"]
	attack(e,"archer","HAMSTRING","sword")
	assert(e.unit("sword").hp == 6) # Obsolete equipment cannot reduce damage.
	e.unit("sword").hp = 10
	e.hit(e.unit("archer"),e.unit("sword"),1,"test",false,0,1,false,false,true,true)
	assert(e.unit("sword").hp == 9)
	e.hit(e.unit("brute"),e.unit("sword"),3,"test",false,0,1,false,false,true,false)
	assert(e.unit("sword").hp == 6) # Melee is not reduced.
	e.unit("sword").wounds = 1
	e.finish_unit(e.unit("sword"))
	assert(e.unit("sword").hp == 5) # Wounds are not ranged damage.
	var d: Dictionary = e.definitions.hollow_skeleton_sword
	assert(d.hp == 10 and d.damage == 4 and d.ap == 6 and d.speed == 4 and d.normal_cost == 4)
	print("PASS wooden shield: no equipment reduction, melee and wounds unchanged")
	quit()
