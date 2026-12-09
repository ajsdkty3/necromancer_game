extends SceneTree

const Campaign = preload("res://scripts/Campaign.gd")
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func _initialize():
	var campaign = Campaign.new()
	var battle = preload("res://tests/fixtures/StartingBattle.gd").start(campaign,42)
	assert(campaign.roster.size() == 4 and battle.undead_order[0] == "pale_lady")
	var lady: Dictionary = battle.unit("pale_lady")
	assert(lady.hp == 10 and lady.max_hp == 10 and lady.ap == 6 and lady.speed == 10 and lady.position[0] == 3)
	for i in 3:
		var zombie: Dictionary = battle.unit("zombie_%d" % i)
		assert(zombie.type == "hollow_zombie" and zombie.hp == 10 and zombie.ap == 6 and zombie.speed == 3)
	lady.position = [2,2]
	var ally: Dictionary = battle.unit("zombie_0")
	ally.position = [7,6]
	ally.hp = 2
	var blessing := {"actor":lady.id,"kind":"BLESSING","target":ally.id}
	assert(not battle.validate(blessing))
	assert(not battle.validate({"actor":lady.id,"kind":"BLESSING","target":battle.human_order[0]}))
	ally.position = [6,6]
	assert(battle.validate(blessing))
	battle.execute(blessing)
	assert(lady.ap == 1 and ally.hp == 7 and ally.max_hp == 15)
	assert(battle.unit_definition(ally).damage == 8)
	var copy = Planner.restore(battle.observation())
	assert(copy.unit_definition(copy.unit(ally.id)).damage == 8)
	battle.execute({"kind":"END_ALL"})
	while battle.phase == "human":
		battle.execute({"actor":battle.human_order[battle.human_index],"kind":"END_UNIT"})
	assert(ally.hp == 7 and ally.max_hp == 10 and battle.unit_definition(ally).damage == 3)
	battle.execute(blessing)
	battle.die(ally)
	assert(not ally.alive and ally.max_hp == 10 and battle.unit(ally.id+"_corpse").alive)
	test_commands()
	print("Pale Lady: roster, blessing, command costs, attack route, defensive detour, and scatter passed")
	quit()

func test_commands():
	var entries := [
		{"id":"lady","name":"lady","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"zombie","name":"zombie","type":"hollow_zombie","team":"undead","position":[1,1],"autonomous":true},
		{"id":"peer","name":"peer","type":"hollow_zombie","team":"undead","position":[0,1],"autonomous":true},
		{"id":"enemy","name":"enemy","type":"scavenger","team":"human","position":[2,1]}
	]
	var waiting = Rules.new(42,true,1,{"width":8,"height":5,"units":entries,"obstacles":[]})
	waiting.execute({"actor":"lady","kind":"END_UNDEAD"})
	waiting.execute({"actor":"peer","kind":"END_AUTO"})
	assert(waiting.active_hollow() == "zombie")
	assert(Hollow.choose_action(waiting) == {"actor":"zombie","kind":"END_AUTO"})
	waiting.die(waiting.unit("lady"))
	assert(Hollow.choose_action(waiting) == {"actor":"zombie","kind":"SCRATCH","target":"enemy"})
	for kind in ["ORDER_ATTACK","ORDER_DEFEND","SCATTER"]:
		var e = Rules.new(42,true,1,{"width":8,"height":5,"units":entries,"obstacles":[]})
		var command := {"actor":"lady","kind":kind}
		if kind != "SCATTER":
			command.cell = [8,1]
			assert(not e.validate(command))
			command.cell = [7,1]
		var cost := 1
		e.unit("lady").ap = cost-1
		assert(not e.validate(command))
		e.unit("lady").ap = cost
		assert(e.validate(command))
		e.execute(command)
		var expected := command.duplicate(true)
		expected.origin = e.unit("lady").position.duplicate()
		assert(e.unit("lady").ap == 0 and Planner.restore(e.observation()).hollow_command == expected)
		e.execute({"actor":"lady","kind":"END_UNDEAD"})
		e.execute({"actor":"peer","kind":"END_AUTO"})
		assert(e.active_hollow() == "zombie")
		var action := Hollow.choose_action(e)
		assert(e.validate(action))
		match kind:
			"ORDER_ATTACK":
				assert(action.kind == "SCRATCH" and action.target == "enemy")
				e.unit("enemy").position = [1,2]
				assert(Hollow.choose_action(e) == {"actor":"zombie","kind":"SCRATCH","target":"enemy"},"attack engages an enemy off the route")
				e.unit("enemy").position = [2,1]
				e.hollow_command.cell = [0,1]
				action = Hollow.choose_action(e)
				assert(action.kind == "SCRATCH" and action.target == "peer")
				var hp: int = e.unit("peer").hp
				e.execute(action)
				assert(e.unit("peer").hp == hp-3)
				e.unit("zombie").ap = 6
			"ORDER_DEFEND":
				assert(action.kind == "MOVE" and action.cell[1] != 1)
				e.unit("enemy").position = [1,2]
				assert(Hollow.choose_action(e).kind == "MOVE","defense avoids fighting an enemy off the route")
				e.unit("enemy").position = [2,1]
				e.obstacles = [[1,0],[1,2]]
				action = Hollow.choose_action(e)
				assert(action.kind == "SCRATCH" and action.target == "enemy")
			"SCATTER":
				assert(action.kind == "MOVE" and action.cell[1] != 1)
		e.die(e.unit("lady"))
		assert(e.hollow_command.is_empty())
		assert(Hollow.choose_action(e) == {"actor":"zombie","kind":"SCRATCH","target":"enemy"})
