extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
func _initialize():
	var c = Route.new()
	c.start_new(1)
	c.choose_followers(0)
	c.grant_followers({"skeleton_sword":1})
	var id: String = c.roster.back().id
	c.unequipped_parts = ["ghost_head","blood_fang","wooden_shield","wooden_shield","soul_particle"]
	assert(c.inventory_slots().size() == 24)
	assert(c.move_inventory_part(0,4)) # First to fifth: exchange.
	assert(c.inventory_slots()[4] == 0 and c.inventory_slots()[0] == 4)
	assert(c.move_inventory_part(0,12)) # Empty slot leaves a hole.
	assert(c.inventory_slots()[4] == -1 and c.inventory_slots()[12] == 0)
	assert(c.equip_inventory_part(id,1))
	assert(c.inventory_slots()[1] == -1 and c.inventory_slots()[12] == 0)
	assert(c.unequipped_parts[c.inventory_slots()[0]] == "soul_particle")
	assert(not c.unload_part_to_inventory(id,0,12))
	assert(c.unload_part_to_inventory(id,0,20))
	assert(c.unequipped_parts[c.inventory_slots()[20]] == "blood_fang")
	assert(c.return_part(c.inventory_slots()[12]))
	assert(c.inventory_slots()[12] == -1 and c.unequipped_parts[c.inventory_slots()[20]] == "blood_fang")
	c.unequipped_parts.append("ghoul_stomach")
	assert(c.unequipped_parts[c.inventory_slots()[1]] == "ghoul_stomach")
	assert(c.unequipped_parts[c.inventory_slots()[20]] == "blood_fang")
	c.state = "battle"
	var before: Dictionary = c.part_placement.duplicate()
	assert(not c.move_inventory_part(0,5) and not c.unload_part_to_inventory(id,0,6))
	assert(before == c.part_placement)
	c.start_new(2)
	assert(c.unequipped_parts.is_empty() and c.part_placement.is_empty())
	print("PASS part grid: swap, empty move, equip preserves holes, targeted unload, return, new items, locks, reset")
	quit()
