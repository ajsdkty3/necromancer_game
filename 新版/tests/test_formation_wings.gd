extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Route = preload("res://scripts/RouteThree.gd")
func _initialize():
	for route_id in [1,2,3]:
		var c = Route.new() if route_id == 3 else Campaign.new(route_id)
		c.start_new(42)
		c.state = "camp"
		c.grant_followers({"zombie":2})
		var slots: Array = c.formation_slots()
		assert(slots[0].size() == 13 and slots[1].size() == 13)
		assert(slots[0][4] == "reward_1" and slots[0][8] == "reward_2")
		var first: String = slots[0][4]
		var second: String = slots[0][8]
		c.save_formation_slots(slots)
		c.grant_followers({"ghoul":8})
		slots = c.formation_slots()
		var center: int = 6
		for col in range(center-1,center+2): assert(slots[0][col] == "")
		assert(slots[0][4] == first and slots[0][8] == second)
		assert(slots[0][3] == "reward_3" and slots[0][9] == "reward_4")
		assert(slots[0][0] == "reward_9" and slots[0][12] == "")
		assert(slots[0].count("") == 4 and c.reserve_members().size() == 1)
		# Manual placement remains available; only automatic placement avoids the corridor.
		assert(c.move_formation_member(first,0,center))
		assert(c.formation_slots()[0][center] == first)
	for level in [7,8]:
		var setup: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/level_%02d.json" % level))
		var occupied := {}
		for u in setup.units:
			assert(not occupied.has(str(u.position)))
			occupied[str(u.position)] = true
			if u.team != "undead": continue
			if str(u.type).begins_with("hollow_"):
				assert(int(u.position[1]) not in [6,7,8])
			else: assert(int(u.position[1]) in [6,7,8])
	print("PASS three routes: wings, three-cell corridor, new recruits, reserves, manual placement; both boss tests")
	quit()
