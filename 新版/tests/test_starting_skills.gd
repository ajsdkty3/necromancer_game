extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize():
	for kind in ["SLASH","THRUST","SCRATCH","GNAW"]:
		var c = Campaign.new()
		var e = c.start_new(42)
		assert(c.roster.size() == 3 and e.unit("zombie_2").is_empty())
		assert(e.unit("pale_knight").hp == 15 and e.unit("pale_knight").ap == 6)
		assert(e.units.filter(func(u): return u.type == "bound_zombie").size() == 2)
		var actor_id := "pale_knight" if kind in ["SLASH","THRUST"] else "zombie_0"
		while e.active_undead() != actor_id:
			e.execute({"actor":e.active_undead(),"kind":"END_UNDEAD"})
		e.unit("pale_knight").position = [4,5]
		e.unit("zombie_0").position = [5,4]
		e.unit("zombie_1").position = [6,5]
		var target: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
		target.position = [5,5]
		target.hp = 30
		target.max_hp = 30
		var actor: Dictionary = e.unit(actor_id)
		if kind == "GNAW": actor.hp = 3
		var action := {"actor":actor_id,"kind":kind,"target":target.id}
		assert(e.validate(action))
		e.execute(action)
		assert(actor.ap == (1 if kind == "THRUST" else 2))
		assert(target.hp == 30-(10 if kind == "THRUST" else (5 if kind == "SLASH" else 4)))
		if kind == "GNAW": assert(actor.hp == 7)
		assert(not e.validate(action))
	print("Starting army: knight + two zombies; current costs, damage and gnaw healing passed")
	quit()
