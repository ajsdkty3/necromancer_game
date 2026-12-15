extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize(): call_deferred("run")

func run():
	var c = Campaign.new()
	preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	assert(not c.sacrifice_for_elite("zombie_0"))
	c.state = "camp"
	assert(not c.sacrifice_for_elite("pale_lady") and not c.sacrifice_for_elite("missing"))
	c.formation.zombie_0 = 5
	assert(c.sacrifice_for_elite("zombie_0"))
	assert(c.elite_sacrifice_progress == 1 and not c.formation.has("zombie_0"))
	assert(not c.sacrifice_for_elite("zombie_0"))
	assert(c.attribute("zombie_1","zombie_2"))
	assert(c.elite_sacrifice_progress == 1) # Other rituals do not contribute.
	var e = c.launch()
	for u in e.units.duplicate():
		if u.team == "human" and not u.corpse: e.die(u)
	assert(c.resolve(e) and c.confirm_rewards())
	assert(c.elite_sacrifice_progress == 1 and c.trait_member("zombie_0").is_empty())
	for i in 9:
		var id := "offering_%d" % i
		c.roster.append({"id":id,"type":"hollow_zombie","hp":10,"max_hp":10})
		assert(c.sacrifice_for_elite(id))
	assert(c.elite_sacrifice_progress == 0)
	var guards: Array = c.roster.filter(func(m): return m.type == "revenant")
	assert(guards.size() == 2 and guards[0].id != guards[1].id)
	assert(guards[0].hp == c.definitions.revenant.hp)
	e = preload("res://tests/fixtures/StartingBattle.gd").next_battle(c)
	assert(not e.unit(guards[0].id).autonomous)
	assert(Campaign.Traits.capacity(e.unit(guards[0].id)) == 3)
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.campaign_mode = true
	scene.campaign = c
	c.state = "camp"
	scene.show_team()
	scene.flow.buttons.sacrifice_entry.pressed.emit()
	assert(scene.flow.buttons.has("summon_elite"))
	scene.show_elite_summoning("zombie_2")
	assert(c.elite_sacrifice_progress == 0)
	scene.flow.buttons.confirm_elite.pressed.emit()
	assert(c.elite_sacrifice_progress == 1 and c.trait_member("zombie_2").is_empty())
	c.start_new(43)
	assert(c.elite_sacrifice_progress == 0 and c.elite_summon_serial == 0)
	scene.queue_free()
	await process_frame
	print("Elite summoning: accumulation, persistence, exclusions, deployment and UI passed")
	quit()
