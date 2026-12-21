extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
func _initialize(): call_deferred("run")
func run():
	var c = Route.new()
	c.start_new(9)
	c.choose_followers(0)
	assert(c.battle_summon_type == "hollow_skeleton_sword" and c.corpse_summon_type == "hollow_skeleton_sword")
	assert(c.configure_mage_summon("hollow_bloodkin"))
	assert(c.configure_mage_summon("hollow_wraith",true))
	assert(not c.configure_mage_summon("hollow_flydemon") and not c.configure_mage_summon("raider"))
	c.skeleton_summons = 1
	while c.state != "battle":
		if c.state == "choice": c.choose_followers(0)
		elif c.state == "event":
			if c.node().event == "parts": c.choose_part(0)
			else: c.roll_remains()
		else: c.advance()
	var e = c.battle
	e.phase = "undead"
	e.undead_order.erase("pale_lady")
	e.undead_order.push_front("pale_lady")
	e.undead_index = 0
	var hero: Dictionary = e.unit("pale_lady")
	assert(hero.speed == 10 and e.unit_definition(hero).normal_cost == 5)
	var actions: Array = e.actions(hero.id,false).filter(func(a): return a.kind == "SUMMON_SKELETON")
	assert(not actions.is_empty())
	e.execute(actions[0])
	assert(hero.ap == 4 and hero.skeleton_summons_left == 0)
	assert(e.units.any(func(u): return u.type == "hollow_bloodkin" and u.get("temporary",false) and u.autonomous))
	# Corpse revival works repeatedly with zero summon charges.
	for attempt in range(2):
		var position: Array = []
		for candidate in e.attack_area_cells(hero,4):
			if not e.blocked(e.cell(candidate)):
				position = candidate
				break
		assert(not position.is_empty())
		var corpse: Dictionary = hero.duplicate(true)
		corpse.merge({"id":"revival_test_%d" % attempt,"type":"corpse","team":"neutral","position":position,"corpse":true,"hp":3,"max_hp":10,"alive":true},true)
		e.units.append(corpse)
		hero.ap = 3
		assert(e.actions(hero.id,false).filter(func(a): return a.kind == "REVIVE_CORPSE").is_empty())
		hero.ap = 6
		var revival := {"actor":hero.id,"kind":"REVIVE_CORPSE","target":corpse.id}
		assert(e.validate(revival))
		assert(not e.validate({"actor":hero.id,"kind":"REVIVE_CORPSE","target":hero.id}))
		e.execute(revival)
		assert(not corpse.alive and hero.ap == 2 and hero.skeleton_summons_left == 0)
		assert(not e.validate(revival))
		assert(e.units.any(func(u): return u.alive and u.type == "hollow_wraith" and u.position == position and u.get("temporary",false) and u.autonomous and u.hunt_nearest))
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(2)
	scene.flow.buttons.choose_0.pressed.emit()
	scene.show_team("pale_lady")
	await process_frame
	var ui = scene.team_inventory
	var species = ui.details.find_child("BattleSummonSpecies",true,false)
	species.item_selected.emit(1)
	var units = ui.details.find_child("BattleSummonUnit",true,false)
	units.item_selected.emit(1)
	assert(scene.campaign.battle_summon_type == "hollow_bloodkin")
	assert(scene.campaign.corpse_summon_type == "hollow_skeleton_sword")
	scene.queue_free()
	await process_frame
	print("PASS mage: blessing cost, speed, independent summon configurations, specified temporary summon, species/unit UI")
	quit()
