extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	assert(scene.flow.buttons.has("start_route_three"))
	scene.start_campaign(3)
	assert(scene.campaign.state == "choice" and scene.flow.buttons.has("choose_0"))
	assert(scene.campaign.choose_followers(0))
	scene.campaign.advance()
	scene.show_route_state()
	assert(scene.campaign.state == "map")
	assert(scene.flow.body.get_child(scene.flow.body.get_child_count()-1).get_child_count() == 34)
	await process_frame
	await process_frame
	scene.flow.body.get_child(scene.flow.body.get_child_count()-1).location_chosen.emit(0)
	assert(scene.engine.width == 20 and scene.engine.height == 15)
	# Verify all event screens and the ready-to-claim summon entry.
	for event in 10:
		scene.campaign.state = "event"
		scene.campaign.nodes[str(scene.campaign.stage)] = {"kind":"event","title":"测试事件","event":event,"trait_source":"skull","recruit":"zombie"}
		scene.show_route_state()
		scene.campaign.state = "camp"
	scene.campaign.elite_sacrifice_progress = 5
	scene.show_elite_summoning()
	assert(scene.flow.buttons.has("claim_ready_elite"))
	scene.queue_free()
	await process_frame
	await create_timer(0.6).timeout
	print("PASS route three UI: entry, offers, connected map, battle, ten events, ready summon")
	quit()
