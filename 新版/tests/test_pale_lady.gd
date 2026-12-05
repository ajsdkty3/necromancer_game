extends SceneTree

const Campaign = preload("res://scripts/Campaign.gd")

func _initialize():
	var campaign = Campaign.new()
	var battle = campaign.start_new(42)
	assert(campaign.roster.size() == 4)
	assert(battle.undead_order.front() == "pale_lady")
	var lady: Dictionary = battle.unit("pale_lady")
	assert(lady.hp == 10 and lady.ap == 6 and lady.speed == 5 and not lady.autonomous)
	assert(battle.unit_definition(lady).damage == 5 and lady.position[0] == 2)
	for i in 3:
		var zombie: Dictionary = battle.unit("zombie_%d" % i)
		assert(zombie.type == "hollow_zombie" and zombie.autonomous and zombie.position[0] == 5)
	battle.execute({"kind":"SKIP_DEATH_PACT"})
	lady.position = [5,5]
	var enemy: Dictionary = battle.unit(battle.human_order[0])
	enemy.position = [6,5]
	var ally: Dictionary = battle.unit("zombie_0")
	ally.position = [9,8]
	ally.hp = 1
	battle.obstacles = [[6,6]]
	var embrace := {"actor":lady.id,"kind":"DEATH_EMBRACE","target":ally.id}
	assert(not battle.validate(embrace))
	assert(not battle.validate({"actor":lady.id,"kind":"DEATH_EMBRACE","target":enemy.id}))
	ally.position = [8,8]
	assert(battle.validate(embrace))
	battle.execute(embrace)
	assert(ally.hp == ally.max_hp and lady.ap == 2)
	assert(not battle.validate(embrace))
	lady.ap = 6
	lady.hp = 2
	var self_heal := {"actor":lady.id,"kind":"DEATH_EMBRACE","target":lady.id}
	assert(battle.validate(self_heal))
	battle.execute(self_heal)
	assert(lady.hp == 7 and lady.ap == 2)
	var hp: int = enemy.hp
	lady.ap = 6
	var wither := {"actor":lady.id,"kind":"WITHER","target":enemy.id}
	enemy.position = [10,9]
	assert(not battle.validate(wither))
	enemy.position = [9,9]
	assert(not battle.surrounded(lady,enemy))
	assert(battle.special_targets(lady.id).is_empty())
	assert(battle.validate(wither))
	battle.execute(wither)
	assert(enemy.wounds == 3 and enemy.hp == hp and lady.ap == 2)
	battle.execute({"kind":"END_UNDEAD","actor":lady.id})
	while battle.phase == "undead":
		battle.execute({"kind":"END_AUTO","actor":battle.active_hollow()})
	battle.execute({"kind":"END_UNIT","actor":enemy.id})
	assert(enemy.hp == maxi(0,hp-3))
	print("Pale Lady: opening roster, square ranges, AP, healing cap, and ordinary Wither passed")
	quit()
