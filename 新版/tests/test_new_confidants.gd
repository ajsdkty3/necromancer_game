extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Campaign = preload("res://scripts/Campaign.gd")
func entry(id,kind,team,p): return {"id":id,"type":kind,"team":team,"position":p,"faction":"bandit" if team == "human" else "","autonomous":str(kind).begins_with("hollow_")}
func make(kind):
	var e = Rules.new(42,true,1,{"name":"亲信验证","width":16,"height":12,"obstacles":[],"units":[entry("actor",kind,"undead",[4,4]),entry("friend","hollow_zombie","undead",[4,5]),entry("enemy","brute","human",[5,4]),entry("reserve","brute","human",[14,10])]})
	e.undead_order = ["actor","friend"]
	e.undead_base_order = e.undead_order.duplicate()
	return e
func act(e,kind,target := "",cell := []):
	var a = {"actor":"actor","kind":kind}
	if target != "": a.target = target
	if not cell.is_empty(): a.cell = cell
	assert(e.validate(a),str(a))
	e.execute(a)
func _initialize(): call_deferred("run")
func run():
	var e = make("revenant")
	assert(e.unit("actor").hp == 25 and e.unit("actor").speed == 6)
	assert(not e.validate({"actor":"actor","kind":"SWEEP"}))
	act(e,"CLEAVE","enemy")
	assert(e.unit("enemy").hp == 15 and e.unit("actor").ap == 1)
	e = make("revenant")
	act(e,"GUARD_ALLY","",[4,5])
	e.hit(e.unit("enemy"),e.unit("friend"),3,"test")
	assert(e.unit("actor").hp == 22 and e.unit("friend").hp == 15)
	e.force_move(e.unit("friend"),Vector2i(3,5),"test")
	e.unit("enemy").position = [4,5]
	e.unit("enemy").team = "undead"
	assert(e.protector(e.unit("enemy")).id == "actor")
	assert(not e.paths("actor").is_empty())
	e.force_move(e.unit("actor"),Vector2i(3,4),"test")
	assert(e.protector(e.unit("enemy")).is_empty())
	e = make("revenant")
	e.unit("actor").ap = 8
	act(e,"SWEEP")
	assert(e.unit("actor").ap == 0 and e.unit("friend").hp == 10 and e.unit("enemy").hp == 15)
	e = make("vlad")
	e.unit("enemy").wounds = 4
	act(e,"BLOOD_KISS","enemy")
	assert(e.unit("enemy").hp == 19 and e.unit("enemy").morale == 5)
	e = make("vlad")
	e.unit("actor").ap = 8
	e.unit("actor").hp = 2
	e.unit("actor").blessing = 5
	e.unit("actor").bruises = 1
	e.unit("enemy").wounds = 4
	act(e,"BLOOD_FEAST","enemy")
	assert(e.unit("enemy").hp == 16 and e.unit("enemy").wounds == 4 and e.unit("actor").hp == 6)
	for collapsed in [false,true]:
		e = make("kane")
		e.unit("enemy").morale = 1
		e.unit("enemy").morale_collapsed = collapsed
		act(e,"SHATTER","enemy")
		assert(e.unit("enemy").hp == 12 and e.unit("enemy").morale_collapsed)
		e.unit("actor").ap = 8
		e.unit("actor").hp = 1
		act(e,"FEAR_FEED","enemy")
		assert(e.unit("actor").hp == (10 if collapsed else 11))
	e = make("hans")
	act(e,"APPETIZER","friend")
	assert(not e.unit("friend").alive and e.unit("friend_corpse").alive and e.unit_definition(e.unit("actor")).damage == 4)
	e.unit("actor").ap = 5
	e.unit("enemy").hp = 3
	act(e,"PREPARE","enemy")
	assert(e.unit_definition(e.unit("actor")).damage == 8)
	e = make("hans")
	e.unit("actor").ap = 8
	act(e,"CARVE_THREE","enemy")
	assert(e.unit("enemy").hp == 17)
	e = make("lucas")
	e.unit("friend").hp = 1
	act(e,"HEAL","friend")
	assert(e.unit("friend").hp == 4)
	e.die(e.unit("enemy"))
	e.unit("enemy_corpse").hp = 6
	e.unit("actor").hp = 1
	e.unit("actor").ap = 8
	act(e,"CORPSE_AID","enemy_corpse")
	assert(not e.unit("enemy_corpse").alive and e.unit("actor").hp == 7 and e.unit("friend").hp == 10)
	e = make("elizabeth")
	e.die(e.unit("enemy"))
	e.unit("enemy_corpse").hp = 2
	act(e,"SOOTHE","",[5,4])
	assert(e.unit("enemy_corpse").hp == 7)
	e.unit("actor").ap = 8
	act(e,"AWAKEN","enemy_corpse")
	var summoned: Dictionary = e.units.filter(func(u): return u.get("temporary",false))[0]
	assert(summoned.hp == 7 and summoned.max_hp == 15 and summoned.autonomous)
	assert(e.undead_order.count("actor") == 1 and e.undead_order.has(summoned.id))
	e = make("silas")
	act(e,"FERRY","friend",[7,7])
	assert(e.unit("friend").position == [7,7] and e.unit("actor").ap == 2)
	for direction in [1,-1]:
		e = make("silas")
		e.unit("enemy").position = [10,10]
		e.unit("friend").position = [6,5]
		var second: Dictionary = e.unit("friend").duplicate(true)
		second.id = "second"
		second.position = [3,5]
		second.hp = 1
		e.units.append(second)
		e.unit("friend").hp = 1
		e.unit("actor").blessing = 8
		e.unit("actor").ap = 8
		act(e,"MIGRATE","",[4+direction,4])
		assert(second.position == [3+direction*3,5] and e.unit("friend").position == [6+direction*3,5])
		assert(second.hp == 2 and e.unit("friend").hp == 2)
	e = make("silas")
	e.obstacles.append([7,5])
	e.unit("actor").ap = 8
	e.unit("friend").hp = 1
	act(e,"MIGRATE","",[5,4])
	assert(e.unit("friend").position == [4,5] and e.unit("friend").hp == 2)
	var c = Campaign.new()
	c.start_new(42)
	c.state = "camp"
	for kind in Campaign.ELITE_TYPES:
		for i in 5: c.roster.append({"id":kind+str(i),"type":"hollow_zombie","hp":15,"max_hp":15})
		var ids: Array = []
		for i in 5: ids.append(kind+str(i))
		assert(c.sacrifice_batch_for_elite(ids,kind))
		assert(not c.can_sacrifice_for_elite(["missing"],kind))
	assert(c.formation_positions().has("pale_lady"))
	assert(c.formation_slots()[1].filter(func(id): return id != "").size() == 3)
	assert(not c.bench_member("pale_lady"))
	var reserves: Array = c.reserve_members()
	assert(not c.move_formation_member(reserves[0].id,1,c.formation_slots()[1].find("pale_lady")))
	# Hans grows in battle but roster damage and casualties are restored afterwards.
	var camp = Campaign.new()
	camp.start_new(42)
	camp.stage = 4
	camp.state = "camp"
	camp.roster.append({"id":"chef","type":"hans","hp":20,"max_hp":20})
	camp.roster.append({"id":"food","type":"hollow_zombie","hp":15,"max_hp":15})
	var battle = camp.launch()
	battle.undead_order = ["chef","pale_lady","food"]
	battle.undead_index = 0
	battle.unit("chef").position = [3,3]
	battle.unit("food").position = [4,3]
	battle.execute({"actor":"chef","kind":"APPETIZER","target":"food"})
	assert(battle.unit_definition(battle.unit("chef")).damage == 4)
	for victim in battle.units.duplicate():
		if victim.alive and victim.team == "human" and not victim.corpse: battle.die(victim)
	assert(camp.resolve(battle))
	assert(camp.member_definition(camp.trait_member("chef")).damage == 1 and camp.trait_member("food").hp == 15)
	# UI uses shared legal actions and supports the two-stage teleport selection.
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	for kind in Campaign.ELITE_TYPES:
		scene.install_battle(make(kind))
		scene.selected = "actor"
		scene.refresh()
		assert(scene.buttons.size() >= 3)
	scene.install_battle(make("silas"))
	scene.selected = "actor"
	scene.refresh()
	scene.select_action("FERRY")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene.get_global_transform_with_canvas() * scene.project_grid(Vector2(4.5,5.5))
	scene._unhandled_input(click)
	assert(scene.ferry_target == "friend" and scene.engine.unit("actor").ap == 6)
	scene.select_action("")
	assert(scene.ferry_target == "" and scene.engine.unit("actor").ap == 6)
	scene.campaign = c
	scene.campaign_mode = true
	scene.show_elite_summoning()
	assert(scene.flow.buttons.summon_choice_revenant.disabled)
	scene.queue_free()
	await process_frame
	print("New confidants: combat, guard cells, migration order, temporary summons, unique recruitment and UI passed")
	quit()
