extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func entry(id: String, type: String, team: String, position: Array, faction := "") -> Dictionary:
	return {"id":id,"type":type,"team":team,"position":position,"faction":faction,"autonomous":type == "hollow_ghoul"}

func fixture(entries: Array, team := "undead", obstacles := []) -> Rules:
	var e := Rules.new(42,true,1,{"width":10,"height":9,"units":entries,"obstacles":obstacles})
	e.phase = team
	return e

func attack(e: Rules, actor: String, kind: String, target: String):
	var action := {"actor":actor,"kind":kind,"target":target}
	assert(e.validate(action),str(action))
	e.execute(action)

func _initialize(): call_deferred("run")

func run():
	test_cleave_and_commands()
	test_bandit_attacks()
	test_ghoul()
	test_friendly_fire_planning()
	print("Combat overhaul passed")
	quit()

func test_cleave_and_commands():
	for encircled in [false,true]:
		var e := fixture([
			entry("guard","revenant","undead",[3,4]),
			entry("a","bound_zombie","undead",[4,3]),
			entry("b","bound_zombie","undead",[4,5] if encircled else [5,5]),
			entry("target","shield","human",[4,4]),
			entry("reserve","hook","human",[9,7]),
		])
		e.undead_order = ["guard","a","b"]
		e.unit("target").hp = 30
		attack(e,"guard","CLEAVE","target")
		assert(e.unit("target").hp == (24 if encircled else 25))
		assert(e.unit("guard").ap == 1)
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	scene.install_battle(preload("res://tests/fixtures/StartingBattle.gd").start(scene.campaign,42))
	assert(scene.buttons[0].tooltip_text.contains("进攻命令 · 0AP"))
	assert(scene.buttons[1].tooltip_text.contains("防御命令 · 0AP"))
	assert(scene.buttons[2].tooltip_text.contains("冥祝 · 4AP"))
	assert(scene.action_box is HBoxContainer and scene.buttons.size() == 4)
	var lady = scene.engine.unit(scene.engine.active_undead())
	assert(lady.name == "死灵法师")
	assert(scene.portrait_frame("pale_lady",false).texture.resource_path.ends_with("/necromancer.png"))
	var recipient = scene.engine.units.filter(func(u): return u.alive and u.team == "undead" and u.id != lady.id)[0]
	recipient.position = [lady.position[0]+1,lady.position[1]]
	assert(not scene.engine.validate({"actor":lady.id,"kind":"SWAP","target":recipient.id}))
	assert(not scene.engine.actions(lady.id).any(func(a): return a.kind == "SWAP"))
	lady.ap = 3
	var blessing := {"actor":lady.id,"kind":"BLESSING","target":recipient.id}
	assert(not scene.engine.validate(blessing))
	lady.ap = 6
	assert(scene.engine.validate(blessing))
	scene.engine.execute(blessing)
	assert(lady.ap == 2 and recipient.blessing == 2)

	for kind in ["ORDER_ATTACK","ORDER_DEFEND"]:
		var ap_before: int = lady.ap
		var command := {"actor":lady.id,"kind":kind,"cell":[8,4]}
		assert(scene.engine.validate(command))
		scene.engine.execute(command)
		assert(lady.ap == ap_before)
		assert(scene.engine.hollow_command.kind == kind)

	lady.ap = 0
	for kind in ["ORDER_ATTACK","ORDER_DEFEND"]:
		assert(scene.engine.validate({"actor":lady.id,"kind":kind,"cell":[8,4]}))
	scene.refresh()
	assert(not scene.buttons[0].disabled and not scene.buttons[1].disabled)
	assert(not scene.engine.can_command(lady,"SCATTER"))
	assert(not scene.engine.can_command(lady,"AUTO_ATTACK"))
	assert(not scene.engine.validate({"actor":lady.id,"kind":"AUTO_ATTACK"}))
	assert(not scene.engine.validate({"actor":lady.id,"kind":"SCATTER"}))
	assert(scene.buttons.all(func(button): return button.custom_minimum_size.x == 56))
	scene.open_test_formation(6)
	scene.start_test(6)
	assert(Rules.is_hollow(scene.engine.unit("ghoul")) and scene.engine.unit("butcher").hp == 30)
	scene.queue_free()

func test_bandit_attacks():
	for spec in [
		["scavenger","CARVE",3,1],["vagrant","STONE",3,0],
		["raider","CHOP",8,0],["ambusher","SHOOT",4,0],
		["butcher","LACERATE",5,2],["dog","BITE",2,1],
		["executioner","EXECUTION",7,2],["headhunter","HAMSTRING",3,4],
	]:
		var ranged: bool = spec[0] in ["ambusher","vagrant","headhunter"]
		var e := fixture([
			entry("actor",spec[0],"human",[2,2] if ranged else [3,4],"bandit"),
			entry("target","revenant","undead",[4,4]),
			entry("a","scavenger","human",[4,3],"bandit"),
			entry("b","scavenger","human",[4,5],"bandit"),
			entry("c","scavenger","human",[5,4],"bandit"),
		],"human")
		e.human_order = ["actor","a","b","c"]
		if spec[0] in ["executioner","butcher"]: e.unit("target").wounds = 2
		attack(e,"actor",spec[1],"target")
		assert(e.unit("target").hp == 25 - spec[2],str(spec))
		assert(e.unit("target").wounds == spec[3],str(spec))
		if spec[0] == "vagrant": assert(e.unit("target").bruises == 1)
		assert(e.special_targets("actor").is_empty())
		if spec[0] == "headhunter":
			e.finish_unit(e.unit("target"))
			assert(e.unit("target").hp == 21 and e.unit("target").wounds == 2)
	var e := fixture([
		entry("zombie","bound_zombie","undead",[3,4]),
		entry("a","bound_zombie","undead",[4,5]),
		entry("b","bound_zombie","undead",[5,4]),
		entry("victim","brute","human",[4,4],"bandit"),
	])
	attack(e,"zombie","SCRATCH","victim")
	assert(e.unit("victim").hp == 36 and e.unit("zombie").ap == 1)

func test_ghoul():
	var e := fixture([
		entry("ghoul","hollow_ghoul","undead",[3,4]),
		entry("target","scavenger","human",[4,4],"bandit"),
		entry("reserve","hook","human",[9,7]),
	])
	e.unit("target").hp = 2
	attack(e,"ghoul","REND","target")
	e.unit("ghoul").ap = 6
	e.unit("ghoul").hp = 2
	e.unit("target_corpse").hp = 7
	assert(Hollow.choose_action(e).kind == "DEVOUR")
	attack(e,"ghoul","DEVOUR","target_corpse")
	assert(not e.unit("target_corpse").alive)
	assert(e.unit("ghoul").hp == 8 and e.unit("ghoul").max_hp == 8 and e.unit("ghoul").ap == 2)

func test_friendly_fire_planning():
	var entries := [
		entry("archer","ambusher","human",[1,1],"bandit"),
		entry("friend","raider","human",[3,1],"bandit"),
		entry("target","revenant","undead",[5,1]),
	]
	var e := fixture(entries,"human")
	e.human_order = ["archer"]
	var plan: Dictionary = Planner.new().plan(e.observation())
	assert(plan.actions[0].kind == "MOVE")
	assert(plan.actions.all(func(a): return a.kind != "SHOOT"))
	e = fixture(entries,"human",[[0,1],[1,0],[1,2],[2,0],[2,2]])
	e.human_order = ["archer"]
	plan = Planner.new().plan(e.observation())
	assert(plan.actions.all(func(a): return a.kind != "SHOOT"))
	for action in plan.actions: e.execute(action)
	assert(e.unit("friend").hp == e.unit("friend").max_hp)
	e = fixture([
		entry("executioner","executioner","human",[2,2],"bandit"),
		entry("east","raider","human",[3,2],"bandit"),
		entry("south","raider","human",[2,3],"bandit"),
		entry("target","revenant","undead",[3,3]),
	],"human")
	e.human_order = ["executioner"]
	plan = Planner.new().plan(e.observation())
	assert(plan.actions.all(func(a): return a.kind != "SLAUGHTER"))
	for action in plan.actions: e.execute(action)
	assert(e.unit("east").hp == e.unit("east").max_hp and e.unit("south").hp == e.unit("south").max_hp)
