extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize():
	var c := Campaign.new()
	var e = preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	assert(c.roster.size() == 4 and e.active_undead() == "pale_lady")
	var lady: Dictionary = e.unit("pale_lady")
	assert(lady.hp == 10 and lady.ap == 6 and lady.speed == 10)
	for i in 3:
		var zombie: Dictionary = e.unit("zombie_%d" % i)
		assert(zombie.type == "hollow_zombie" and zombie.autonomous)
		assert(zombie.hp == 10 and zombie.ap == 6 and zombie.speed == 3)
		assert(e.unit_definition(zombie).damage == 3)
		assert(e.special_targets(zombie.id).is_empty())
		assert(zombie.position[0] > lady.position[0])
	e.execute({"actor":lady.id,"kind":"END_UNDEAD"})
	assert(e.active_hollow() != "")
	print("Starting army: Pale Lady and three zombies passed")
	quit()
