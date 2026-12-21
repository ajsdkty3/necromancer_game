extends "res://tests/test_encirclement_actions.gd"
const Human = preload("res://scripts/HumanPolicy.gd")
func run():
	var definitions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
	for row in [["raider",11,3,7],["butcher",15,2,2],["executioner",16,3,3],["headhunter",12,2,8]]:
		for prefix in ["","hollow_","bound_"]:
			var d: Dictionary = definitions[prefix+row[0]]
			assert(d.hp == row[1]*(2 if prefix == "" else 1) and d.damage == row[2] and d.speed == row[3])
	# Lacerate adds existing wounds to modified base damage before applying sacrifice wounds.
	var e := fixture([entry("a","hollow_butcher","undead",[3,3]),entry("t","brute","human",[4,3]),entry("reserve","brute","human",[9,7])])
	e.undead_order = ["a"]
	e.unit("a").blessing = 2
	e.unit("a").bruises = 1
	e.unit("a").sacrifice_traits = ["butcher"]
	e.unit("t").wounds = 3
	e.execute({"actor":"a","kind":"LACERATE","target":"t"})
	assert(e.unit("t").hp == 34 and e.unit("t").wounds == 5)
	# Bruise and knockback both happen on the normal brute hit.
	e = fixture([entry("a","hollow_brute","undead",[3,3]),entry("t","brute","human",[4,3]),entry("reserve","brute","human",[9,7])])
	e.undead_order = ["a"]
	e.execute({"actor":"a","kind":"CRUSH_ADVANCE","target":"t"})
	assert(e.unit("t").position == [5,3] and e.unit("t").bruises == 1)
	# Both AI factions reposition instead of shooting through friend/corpse/rock.
	for team in ["human","undead"]:
		var enemy := "undead" if team == "human" else "human"
		for block in ["friend","corpse","rock"]:
			e = fixture([entry("a","ambusher" if team == "human" else "hollow_ambusher",team,[2,2],"bandit"),entry("t","revenant",enemy,[6,2]),entry("block","scavenger",team,[4,2])],team)
			e.unit("a").autonomous = team == "undead"
			e.human_order = ["a","block"] if team == "human" else ["t"]
			e.undead_order = ["a","block"] if team == "undead" else ["t"]
			if block == "corpse":
				e.unit("block").corpse = true
				e.unit("block").team = "neutral"
			elif block == "rock":
				e.unit("block").alive = false
				e.obstacles = [[4,2]]
			assert(not e.clear_shot(e.unit("a"),e.unit("t")))
			var action: Dictionary = Human.plan_snapshot(e.observation()).actions[0] if team == "human" else Hollow.choose_action(e)
			assert(action.kind == "MOVE" and e.validate(action),str([team,block,action]))
	# Unsafe AOE is removed even when the friendly tile was the order target.
	e = fixture([entry("a","hollow_executioner","undead",[3,3]),entry("friend","hollow_zombie","undead",[4,2]),entry("t","brute","human",[4,3]),entry("reserve","brute","human",[9,7])])
	e.undead_order = ["a","friend"]
	var unsafe := {"actor":"a","kind":"SLAUGHTER","cell":[4,3]}
	assert(e.validate(unsafe) and not Hollow.safe_attack(e,e.unit("a"),unsafe))
	assert(not Hollow.safe_actions(e,e.unit("a")).has(unsafe))
	print("Bandit revision: variants, scaled wounds, bruise, both-faction blockers and safe AOE passed")
	quit()
