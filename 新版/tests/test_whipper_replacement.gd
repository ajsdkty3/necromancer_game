extends "res://tests/test_encirclement_actions.gd"
func run():
	var e = fixture([entry("whip","whipper","human",[3,4],"bandit"),entry("target","revenant","undead",[4,4]),entry("reserve","scavenger","human",[9,7],"bandit")],"human")
	assert(not e.definitions.has("ambusher") and not e.definitions.has("hollow_ambusher") and not e.definitions.has("bound_ambusher"))
	for kind in ["whipper","hollow_whipper","bound_whipper"]:
		var d: Dictionary = e.definitions[kind]
		assert(d.hp == 15 and d.ap == 6 and d.damage == 1 and d.speed == 8 and d.normal_cost == 3 and d.wound_scale)
		assert(not d.has("ranged_range"))
	var a: Dictionary = preload("res://scripts/HumanPolicy.gd").choose_action(e.observation(),e.actions("whip"))
	assert(e.validate(a) and a.kind == "SLASH" and a.target == "target")
	e.execute(a)
	assert(e.unit("target").hp == e.unit("target").max_hp-1 and e.unit("target").wounds == 1)
	var c = preload("res://scripts/RouteTwo.gd").new()
	c.start_new(8)
	assert("whipper" in c.ENEMY_POOLS[1] and "ambusher" not in c.ENEMY_POOLS[1])
	c.grant_followers({"whipper":1})
	assert(c.roster.back().type == "hollow_whipper")
	print("PASS whipper replaces ambusher: definitions removed, melee AI, wounds, enemy pool, revival")
	quit()
