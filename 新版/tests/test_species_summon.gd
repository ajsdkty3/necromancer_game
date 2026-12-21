extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
func _initialize(): call_deferred("run")
func run():
	var c = Route.new()
	c.start_new(11)
	c.choose_followers(0)
	assert(not c.recruit_with_remains() and not c.choose_recruit_system(0))
	for system in c.SYSTEM_POOLS.size():
		for repeat in 8:
			c.corpse_remains = 3
			var before: int = c.roster.size()
			assert(c.recruit_with_remains() and c.corpse_remains == 0 and c.pending_servant_summon)
			assert(c.roster.size() == before and not c.recruit_with_remains())
			assert(not c.choose_recruit_system(-1) and not c.choose_recruit_system(5))
			assert(c.choose_recruit_system(system) and not c.pending_servant_summon)
			assert(c.roster.size() == before+1 and c.corpse_remains == 0)
			assert(c.roster.back().type.trim_prefix("hollow_") in c.SYSTEM_POOLS[system])
			assert(not c.choose_recruit_system(system))
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(2)
	scene.flow.buttons.choose_0.pressed.emit()
	scene.campaign.corpse_remains = 3
	scene.show_linear_recruitment()
	scene.flow.buttons.recruit_servant.pressed.emit()
	assert(scene.campaign.pending_servant_summon and scene.flow.buttons.has("summon_species_3"))
	scene.flow.buttons.back.pressed.emit()
	scene.show_linear_recruitment()
	assert(scene.campaign.corpse_remains == 0 and scene.flow.buttons.has("summon_species_3"))
	scene.flow.buttons.summon_species_3.pressed.emit()
	assert(not scene.campaign.pending_servant_summon and scene.campaign.roster.back().type.trim_prefix("hollow_") in scene.campaign.SYSTEM_POOLS[3])
	scene.queue_free()
	await process_frame
	print("PASS species summons: five pools, cost once, invalid input, repeat prevention, leave/resume UI")
	quit()
