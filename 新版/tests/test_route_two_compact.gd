extends SceneTree
const Route = preload("res://scripts/RouteThree.gd")
const Rules = preload("res://scripts/Rules.gd")

func _initialize():
	var checked := 0
	for route_id in [2,3]:
		for seed_value in 10:
			var c = Route.new(route_id)
			c.start_new(seed_value)
			assert(c.choose_followers(seed_value%5))
			c.grant_followers({"zombie":8})
			# Exercise both extreme manual slots in the eight-slot formation.
			assert(c.move_formation_member(c.roster[1].id,0,0))
			assert(c.move_formation_member(c.roster[2].id,2 if route_id == 2 else 1,7))
			if route_id == 2:
				assert(c.formation_slots().size() == 3)
				assert(c.bench_member(c.roster[2].id))
				assert(c.move_formation_member(c.roster[2].id,2,7))
				assert(c.move_formation_member(c.roster[1].id,2,7))
				assert(c.formation_positions()[c.roster[1].id] == [2,8])
				assert(c.formation_positions()[c.roster[2].id] == [3,1])
			for depth in range(2,13):
				for place in c.locations[depth]:
					if place.kind != "battle": continue
					c.stage = depth
					c.nodes[str(depth)] = place.duplicate(true)
					c.encounters.erase(depth)
					c.state = "camp"
					var e = c.launch()
					assert(e.width == (14 if route_id == 2 else 20) and e.height == (10 if route_id == 2 else 15))
					assert(e.units.filter(func(u): return u.team == "undead").size() == 7)
					var occupied := {}
					for u in e.units:
						var p := Rules.cell(u.position)
						assert(e.inside(p) and not occupied.has(p) and u.position not in e.obstacles)
						if route_id == 2:
							assert(p.x >= (1 if u.team == "undead" else 10) and p.x <= (3 if u.team == "undead" else 12))
						occupied[p] = true
					for p in e.obstacles: assert(e.inside(Rules.cell(p)))
					if depth == 12:
						assert(e.units.filter(func(u): return u.team == "human").size() == 10)
						assert(e.unit("gor_0").position[1] in [0,e.height-1])
					var original: Dictionary = e.setup.duplicate(true)
					c.state = "camp"
					assert(c.launch().setup == original)
					checked += 1
	print("PASS compact route two and unchanged route three: %d battle layouts, full party, manual edge slots, obstacles, boss, retries" % checked)
	quit()
