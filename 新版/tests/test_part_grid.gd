extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")

func _initialize():
	var c = Route.new()
	c.start_new(1)
	assert(not c.has_method("choose_part") and not c.has_method("inventory_slots"))
	var visited := 0
	for seed_value in 30:
		c.start_new(seed_value)
		for depth in range(4,13):
			var n: Dictionary = c.nodes[str(depth)]
			assert(not n.has("part_offers"))
			if n.kind != "choice": continue
			c.stage = depth
			c.launch()
			var index := visited % 3
			var expected := "hollow_" + str(n.offers[index].keys()[0])
			var count: int = c.roster.size()
			var remains: int = c.corpse_remains
			assert(c.choose_followers(index))
			assert(c.roster.size() == count+1 and c.roster.back().type == expected)
			assert(c.corpse_remains == remains and not c.choose_followers(index))
			visited += 1
	assert(visited > 0)
	print("PASS single follower rewards: ", visited)
	quit()
