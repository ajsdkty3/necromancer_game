extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize(): call_deferred("run")

func run():
	var c = Campaign.new()
	preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	c.state = "camp"
	for i in 14:
		c.roster.append({"id":"servant_%d" % i,"type":"hollow_zombie","hp":10,"max_hp":10})
	for i in 6:
		c.roster.append({"id":"guard_%d" % i,"type":"revenant","hp":20,"max_hp":20})
	var total: int = c.roster.size()
	var slots: Array = c.formation_slots()
	assert(slots[0].count("") == 3 and slots[1].count("") == 9)
	assert(c.reserve_members().size() == total-12)
	var reserve: Dictionary = c.reserve_members().filter(func(m): return m.type == "hollow_zombie")[0]
	var outgoing: String = slots[0][4]
	assert(not c.move_formation_member(reserve.id,0,11)) # No tenth servant.
	assert(not c.move_formation_member(reserve.id,1,5))
	assert(c.move_formation_member(reserve.id,0,4))
	assert(c.reserve_members().any(func(m): return m.id == outgoing))
	assert(c.bench_member(reserve.id))
	assert(c.formation_positions().size() == 11)
	assert(c.move_formation_member(outgoing,0,4))
	var reserved_ids: Array = c.reserve_members().map(func(m): return m.id)
	var e = c.launch()
	assert(e.units.filter(func(u): return u.team == "undead").size() == 12)
	for id in reserved_ids: assert(e.unit(id).is_empty())
	e.execute({"actor":"pale_lady","kind":"END_UNDEAD"})
	assert(not c.bench_member(outgoing))
	for u in e.units.duplicate():
		if u.team == "human": e.die(u)
	assert(c.resolve(e) and c.confirm_rewards())
	assert(c.roster.size() == total)
	for id in reserved_ids: assert(not c.trait_member(id).is_empty())
	assert(c.attribute(reserved_ids[0],outgoing))
	assert(c.trait_member(reserved_ids[0]).is_empty())

	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.campaign_mode = true
	scene.campaign = c
	scene.show_team(outgoing)
	var before_clicks = c.formation_positions().duplicate(true)
	scene.click_team_position(0,4,outgoing)
	scene.click_team_position(1,5,"guard_0")
	assert(scene.team_selection == "guard_0" and c.formation_positions() == before_clicks)
	scene.click_team_position(0,11,"")
	assert(c.formation_positions() == before_clicks)
	var target_id: String = c.formation_slots()[0].filter(func(id): return id != "" and id != outgoing)[0]
	var target_column: int = c.formation_slots()[0].find(target_id)
	var source_column: int = c.formation_slots()[0].find(outgoing)
	var target_slot = scene.flow.buttons["team_0_%d_%s" % [target_column,target_id]]
	target_slot._drop_data(Vector2.ZERO,{"team_member":outgoing,"rank":0})
	assert(c.formation_slots()[0][target_column] == outgoing and c.formation_slots()[0][source_column] == target_id)
	var reserve_index: int = c.reserve_slots().rfind("")
	var reserve_slot = scene.flow.buttons["team_-1_%d_" % reserve_index]
	assert(reserve_slot._can_drop_data(Vector2.ZERO,{"team_member":outgoing,"rank":0}))
	reserve_slot._drop_data(Vector2.ZERO,{"team_member":outgoing,"rank":0})
	assert(c.reserve_slots()[reserve_index] == outgoing)
	assert(scene.flow.buttons.has("team_-1_%d_%s" % [reserve_index,outgoing]))
	assert(not c.formation_positions().has(outgoing))
	var before_reserve_click = c.formation_positions().duplicate(true)
	scene.click_team_reserve(outgoing)
	scene.click_team_position(0,target_column,"")
	assert(c.formation_positions() == before_reserve_click)
	scene.move_team_member(outgoing,0,target_column)
	assert(c.formation_positions().has(outgoing))
	scene.show_team("guard_0")
	if OS.get_environment("NECRO_CAPTURE") == "1" and DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/necro_roster.png")
	scene.queue_free()
	await process_frame
	print("Roster caps, reserves, swaps, persistence and integrated UI passed")
	quit()
