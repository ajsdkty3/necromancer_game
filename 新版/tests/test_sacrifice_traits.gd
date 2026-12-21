extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func _initialize(): call_deferred("run")

func member(id: String, kind := "hollow_zombie") -> Dictionary:
	return {"id":id,"type":kind,"hp":10,"max_hp":10}

func fixture(traits: Array, kind := "revenant"):
	var e = Rules.new(42,true,1,{"width":12,"height":10,"obstacles":[],"units":[
		{"id":"actor","type":kind,"team":"undead","position":[3,3],"sacrifice_traits":traits},
		{"id":"a","type":"hollow_zombie","team":"undead","position":[4,2]},
		{"id":"b","type":"hollow_zombie","team":"undead","position":[4,4]},
		{"id":"target","type":"brute","team":"human","faction":"bandit","position":[4,3],"hp":20,"max_hp":20},
		{"id":"reserve","type":"brute","team":"human","faction":"bandit","position":[10,8]}
	]})
	e.undead_order = ["actor","a","b"]
	return e

func run():
	var ghoul_campaign = Campaign.new()
	ghoul_campaign.state = "camp"
	ghoul_campaign.roster = [member("guard","revenant"),member("ghoul","hollow_ghoul")]
	assert(ghoul_campaign.attribute("ghoul","guard"))
	assert(ghoul_campaign.trait_member("guard").sacrifice_traits == ["ghoul"])
	var healing = fixture(["ghoul"])
	var attacker: Dictionary = healing.unit("actor")
	var remains: Dictionary = healing.unit("target")
	remains.corpse = true
	remains.hp = 3
	attacker.hp = 10
	healing.hit(attacker,remains,10,"test")
	assert(attacker.hp == 11) # Any positive corpse damage heals one HP per slot.
	healing.hit(attacker,healing.unit("reserve"),1,"test")
	assert(attacker.hp == 11) # Living targets do not trigger the trait.
	healing = fixture(["ghoul","ghoul"])
	attacker = healing.unit("actor")
	remains = healing.unit("target")
	remains.corpse = true
	attacker.hp = int(attacker.max_hp)-1
	healing.hit(attacker,remains,2,"test")
	assert(attacker.hp == attacker.max_hp)
	attacker.hp = 10
	healing.hit(attacker,remains,2,"test")
	assert(attacker.hp == 12) # Repeated slots stack.
	healing.hit(attacker,remains,1,"创伤",true)
	assert(attacker.hp == 12)
	var c = Campaign.new()
	c.state = "camp"
	c.roster = [member("guard","revenant"),member("z1"),member("z2"),member("s","hollow_scavenger"),member("d","hollow_dog")]
	assert(c.attribute("z1","guard"))
	assert(c.attribute("z2","guard"))
	assert(c.attribute("s","guard"))
	assert(c.trait_member("guard").max_hp == 13)
	assert(c.trait_member("guard").sacrifice_traits == ["zombie","zombie","scavenger"])
	assert(not c.attribute("d","guard"))
	assert(not c.trait_member("d").is_empty())
	assert(c.attribute("d","guard",1))
	assert(c.roster.size() == 1 and c.roster[0].max_hp == 12)
	assert(c.roster[0].sacrifice_traits == ["zombie","dog","scavenger"])
	c.roster.append(member("z3"))
	c.state = "battle"
	assert(not c.attribute("z3","guard"))
	c.state = "camp"
	c.roster = [member("h"),member("z1"),member("z2","hollow_scavenger"),member("z3"),member("d","hollow_dog")]
	assert(c.attribute("z1","h") and c.attribute("z2","h"))
	assert(not c.attribute("d","h"))
	assert(c.attribute("z3","h",1)) # Explicitly replace the chosen slot, even with a duplicate source.
	assert(c.trait_member("h").sacrifice_traits == ["zombie","zombie"])
	c.roster.append(member("pale_lady","pale_lady"))
	c.stage = 4
	var e = c.launch()
	assert(e.unit("h").sacrifice_traits.size() == 2 and e.unit("h").max_hp == 12)
	assert(Planner.restore(e.observation()).unit("h").sacrifice_traits.size() == 2)
	for u in e.units.duplicate():
		if u.team == "human": e.die(u)
	assert(c.resolve(e))
	assert(c.trait_member("h").sacrifice_traits.size() == 2)

	e = fixture(["butcher","dog","vagrant"])
	e.hit(e.unit("actor"),e.unit("target"),1,"test")
	assert(e.unit("target").wounds == 3 and e.unit("target").bruises == 1)
	e.hit(e.unit("actor"),e.unit("target"),1,"创伤",true)
	assert(e.unit("target").wounds == 3)
	e = fixture(["raider","ambusher","headhunter"])
	e.unit("target").wounds = 1
	e.hit(e.unit("actor"),e.unit("target"),1,"test")
	assert(e.unit("target").hp == 15)
	e = fixture(["executioner"])
	e.unit("target").hp = 10 # floor(20/2), not strictly below
	e.hit(e.unit("actor"),e.unit("target"),1,"test")
	assert(e.unit("target").hp == 8)
	e.hit(e.unit("actor"),e.unit("target"),1,"test")
	assert(e.unit("target").hp == 5)
	e = fixture(["brute"])
	e.hit(e.unit("actor"),e.unit("target"),1,"test")
	assert(e.unit("target").position == [5,3] and e.unit("target").hp == 18)
	e = fixture(["brute"])
	e.obstacles.append([5,3])
	e.hit(e.unit("actor"),e.unit("target"),1,"test")
	assert(not e.unit("target").stunned and e.unit("target").position == [4,3] and e.unit("target").hp == 17)
	for health in [6,7]:
		e = fixture([],"bound_executioner")
		e.unit("target").hp = health
		e.execute({"actor":"actor","kind":"EXECUTION","target":"target"})
		assert(e.unit("target").hp == 0)
	e = fixture(["dog"],"bound_raider")
	e.execute({"actor":"actor","kind":"CHOP","target":"target"})
	assert(e.unit("target").wounds == 2) # Two individually attributed hits.
	e = fixture(["dog"],"bound_executioner")
	e.execute({"actor":"actor","kind":"SLAUGHTER","cell":[4,3]})
	assert(e.unit("target").wounds == 3 and e.unit("a").wounds == 3)

	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.campaign_mode = true
	scene.campaign = Campaign.new()
	scene.campaign.state = "camp"
	scene.campaign.roster = [member("guard","revenant"),member("donor")]
	scene.open_attribution()
	var target_slot = scene.flow.buttons.attribute_unit_guard
	assert(target_slot._can_drop_data(Vector2.ZERO,{"sacrifice_material":"donor"}))
	assert(not target_slot._can_drop_data(Vector2.ZERO,{"sacrifice_material":"guard"}))
	assert(not target_slot._can_drop_data(Vector2.ZERO,{"team_member":"donor"}))
	var positions = scene.campaign.formation_positions().duplicate(true)
	target_slot._drop_data(Vector2.ZERO,{"sacrifice_material":"donor"})
	await process_frame
	assert(scene.campaign.roster.size() == 2)
	assert(scene.campaign.formation_positions() == positions)
	var popup = scene.get_node("AttributeDialog")
	popup.canceled.emit()
	await process_frame
	assert(scene.campaign.roster.size() == 2 and scene.flow.buttons.has("attribute_unit_guard"))
	scene.show_attribution("guard","donor")
	popup = scene.get_node("AttributeDialog")
	popup.confirmed.emit()
	await process_frame
	assert(scene.campaign.roster.size() == 1)
	assert(scene.flow.buttons.has("attribute_unit_guard") and not scene.flow.buttons.has("attribute_unit_donor"))
	# Full slots: no donor is consumed until replacement is confirmed.
	scene.campaign.trait_member("guard").sacrifice_traits = ["zombie","zombie","zombie"]
	scene.campaign.roster.append(member("donor2","hollow_dog"))
	scene.show_attribution("guard","donor2")
	scene.get_node("AttributeDialog").confirmed.emit()
	await process_frame
	var dialogs = scene.get_children().filter(func(n): return n is ConfirmationDialog and n.visible)
	assert(dialogs.size() == 1 and scene.campaign.roster.size() == 2)
	dialogs[0].confirmed.emit()
	await process_frame
	dialogs = scene.get_children().filter(func(n): return n is ConfirmationDialog and n.visible)
	popup = dialogs[0]
	assert(popup.get_ok_button().disabled)
	popup.canceled.emit()
	await process_frame
	assert(scene.campaign.roster.size() == 2)
	scene.show_attribute_replacement("guard","donor2")
	dialogs = scene.get_children().filter(func(n): return n is ConfirmationDialog and n.visible)
	popup = dialogs[0]
	popup.get_node("ReplacementSlots").item_selected.emit(1)
	assert(not popup.get_ok_button().disabled)
	popup.confirmed.emit()
	assert(scene.campaign.roster.size() == 1)
	assert(scene.campaign.trait_member("guard").sacrifice_traits == ["zombie","dog","zombie"])
	scene.queue_free()
	await process_frame
	print("Sacrifice slots, combat effects, persistence and UI passed")
	quit()
