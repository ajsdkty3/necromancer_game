extends SceneTree

const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	var c = Campaign.new()
	var battle = c.start_new(42)
	var friend: Dictionary = battle.unit("zombie_0")
	var enemy: Dictionary = battle.unit(battle.human_order[0])
	var enemy_damage: int = battle.unit_definition(enemy).damage
	battle.die(friend)
	battle.die(enemy)
	var broken: Dictionary = battle.unit("zombie_1")
	battle.die(broken)
	battle.die(battle.unit(broken.id+"_corpse"))
	assert(battle.unit(friend.id+"_corpse").alive and battle.unit(enemy.id+"_corpse").alive)
	var mirror := RandomNumberGenerator.new()
	var success_seed := -1
	for candidate in 100:
		mirror.seed = candidate
		if mirror.randf() >= 0.3: continue
		mirror.randi_range(1,int(friend.max_hp)-1)
		mirror.randi_range(1,3)
		if mirror.randf() < 0.3:
			success_seed = candidate
			break
	assert(success_seed >= 0)
	battle.rng.seed = success_seed
	var copy = Planner.restore(battle.observation())
	for rules in [battle,copy]:
		rules.execute({"kind":"END_ALL"})
		assert(rules.unit(friend.id+"_corpse").alive)
		while rules.phase == "human":
			rules.execute({"kind":"END_UNIT","actor":rules.human_order[rules.human_index]})
		assert(rules.phase == "undead" and rules.round_number == 2)
		assert(not rules.unit(friend.id+"_corpse").alive and not rules.unit(enemy.id+"_corpse").alive)
		assert(rules.unit("revived_"+broken.id).is_empty())
		for source in [friend,enemy]:
			var raised: Dictionary = rules.unit("revived_"+str(source.id))
			assert(raised.alive and raised.autonomous and raised.team == "undead")
			assert(raised.name.begins_with("复生－") and raised.position == source.position)
			assert(raised.hp == raised.max_hp and raised.hp >= 1 and raised.hp < source.max_hp)
			var original: int = 4 if source.id == friend.id else enemy_damage
			assert(raised.revived_damage >= 1 and raised.revived_damage <= maxi(1,original-1))
			assert(rules.undead_order.count(raised.id) == 1)
	assert(battle.observation() == copy.observation())
	var survivor_id := "revived_"+str(friend.id)
	var fallen_id := "revived_"+str(enemy.id)
	battle.die(battle.unit(fallen_id))
	assert(battle.unit(fallen_id+"_corpse").is_empty())
	var stats: Dictionary = battle.unit(survivor_id).duplicate()
	for u in battle.units.duplicate():
		if u.team == "human" and u.alive: battle.die(u)
	assert(c.resolve(battle) and c.confirm_rewards())
	var next = c.advance()
	var survivor: Dictionary = next.unit(survivor_id)
	assert(survivor.autonomous and survivor.hp == stats.max_hp and survivor.revived_damage == stats.revived_damage)
	test_revived_scavenger_carve()
	print("Corpse revival: both teams, RNG replay, permanent rolls, no second corpse, and deployment passed")
	quit()

func test_revived_scavenger_carve():
	var battle = Rules.new(42,true,1,{"width":8,"height":6,"obstacles":[],"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"scavenger","type":"scavenger","team":"human","faction":"bandit","position":[3,2]},
		{"id":"victim","type":"vagrant","team":"human","faction":"bandit","position":[4,2]}
	]})
	var victim: Dictionary = battle.unit("victim")
	battle.die(battle.unit("scavenger"))
	var mirror := RandomNumberGenerator.new()
	for seed_value in 100:
		mirror.seed = seed_value
		if mirror.randf() < 0.30:
			battle.rng.seed = seed_value
			break
	battle.execute({"kind":"END_UNDEAD","actor":"lady"})
	battle.execute({"kind":"END_UNIT","actor":"victim"})
	battle.execute({"kind":"END_UNDEAD","actor":"lady"})
	var revived: Dictionary = battle.unit("revived_scavenger")
	assert(not revived.is_empty() and battle.unit_definition(revived).damage == 1)
	var attack := Hollow.choose_action(battle)
	assert(attack == {"actor":revived.id,"kind":"CARVE","target":"victim"})
	var hp: int = victim.hp
	battle.execute(attack)
	assert(victim.hp == hp-1 and victim.wounds == 1,"revived Carve deals one HP and adds a wound")
	revived.bruises = 1
	battle.execute(attack)
	assert(victim.hp == hp-1 and victim.wounds == 2,"zero direct damage from bruising still adds a wound")
	battle.execute({"kind":"END_AUTO","actor":revived.id})
	battle.execute({"kind":"END_UNIT","actor":"victim"})
	assert(victim.hp == hp-3 and victim.wounds == 1,"wounds deal damage when the victim ends its turn")
