extends SceneTree

const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	var c = Campaign.new()
	var battle = c.start_new(42)
	assert(battle.reduced_stat(20) == 10 and battle.reduced_stat(5) == 3)
	assert(battle.reduced_stat(1) == 1 and battle.reduced_stat(0) == 1)
	var friend: Dictionary = battle.unit("zombie_0")
	var enemy: Dictionary = battle.unit(battle.human_order[0])
	battle.die(friend)
	battle.die(enemy)
	var second_friend: Dictionary = battle.unit("zombie_2")
	battle.die(second_friend)
	var broken: Dictionary = battle.unit("zombie_1")
	battle.die(broken)
	battle.die(battle.unit(broken.id+"_corpse"))
	assert(battle.unit(friend.id+"_corpse").alive and battle.unit(enemy.id+"_corpse").alive)
	var mirror := RandomNumberGenerator.new()
	var success_seed := -1
	for candidate in 100:
		mirror.seed = candidate
		if mirror.randf() >= 0.3: continue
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
		assert(not rules.unit(friend.id+"_corpse").alive and rules.unit(enemy.id+"_corpse").alive)
		assert(rules.unit("revived_"+broken.id).is_empty() and rules.unit("revived_"+enemy.id).is_empty())
		for source in [friend,second_friend]:
			var raised: Dictionary = rules.unit("revived_"+str(source.id))
			assert(raised.alive and raised.autonomous and raised.team == "undead")
			assert(raised.name.begins_with("复生－") and raised.position == source.position)
			assert(raised.hp == raised.max_hp and raised.max_hp == maxi(1,ceili(float(source.max_hp)/2.0)))
			assert(raised.revived_damage == 2)
			assert(rules.undead_order.count(raised.id) == 1)
	assert(battle.observation() == copy.observation())
	var survivor_id := "revived_"+str(friend.id)
	var fallen_id := "revived_"+str(second_friend.id)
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
	test_revived_attack_order()
	print("Corpse revival: half stats rounded up, allied corpses only, RNG replay, persistence, commands and no second corpse passed")
	quit()

func test_revived_attack_order():
	var battle = Rules.new(42,true,1,{"width":10,"height":6,"obstacles":[],"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"fallen","type":"hollow_scavenger","team":"undead","position":[4,2],"autonomous":true},
		{"id":"enemy","type":"scavenger","team":"human","position":[7,2]}
	]})
	# Order predates resurrection and points away from the nearest enemy.
	battle.execute({"actor":"lady","kind":"ORDER_ATTACK","cell":[1,2]})
	battle.die(battle.unit("fallen"))
	var mirror := RandomNumberGenerator.new()
	for candidate in 100:
		mirror.seed = candidate
		if mirror.randf() < 0.3:
			battle.rng.seed = candidate
			break
	battle.execute({"actor":"lady","kind":"END_UNDEAD"})
	battle.execute({"actor":"enemy","kind":"END_UNIT"})
	battle.execute({"actor":"lady","kind":"END_UNDEAD"})
	assert(battle.active_hollow() == "revived_fallen")
	var action := Hollow.choose_action(battle)
	assert(action == {"actor":"revived_fallen","kind":"MOVE","cell":[3,2]},"new recruit follows existing attack destination")
	assert(battle.validate(action))
	var copy = Planner.restore(battle.observation())
	assert(Hollow.choose_action(copy) == action)
	battle.unit("enemy").position = [4,3]
	assert(Hollow.choose_action(battle) == {"actor":"revived_fallen","kind":"CARVE","target":"enemy"},"attack enemies encountered en route")
	battle.unit("enemy").position = [7,2]
	battle.die(battle.unit("lady"))
	assert(battle.hollow_command.is_empty())
	assert(Hollow.choose_action(battle).cell == [5,2],"resume autonomous pursuit after commander dies")

func test_revived_scavenger_carve():
	var battle = Rules.new(42,true,1,{"width":8,"height":6,"obstacles":[],"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"scavenger","type":"hollow_scavenger","team":"undead","position":[3,2],"autonomous":true},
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
