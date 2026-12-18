extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	assert(scene.flow.buttons.has("start_route_three"))
	scene.start_campaign(3)
	assert(scene.campaign.state == "choice" and scene.flow.buttons.has("choose_4"))
	scene.flow.buttons.choose_0.pressed.emit()
	assert(scene.campaign.state == "map" and scene.campaign.stage == 2)
	scene.flow.buttons.manage.pressed.emit()
	assert(scene.flow.buttons.has("sacrifice_entry"))
	scene.flow.buttons.back.pressed.emit()
	assert(scene.campaign.state == "map")
	var map = scene.flow.body.get_child(scene.flow.body.get_child_count()-1)
	assert(scene.flow.scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED)
	assert(map.visible_rows.keys() == [1,2,3,4])
	assert(map.node_position(1,1).y > map.node_position(2,1).y)
	var unknown: Array = map.get_children().filter(func(button): return button.text == "？")
	assert(not unknown.is_empty() and unknown.all(func(button): return button.disabled and button.tooltip_text.is_empty()))
	await process_frame
	await process_frame
	scene.flow.body.get_child(scene.flow.body.get_child_count()-1).location_chosen.emit(1)
	assert(scene.engine.width == 20 and scene.engine.height == 15)
	# Verify all event screens and the ready-to-claim summon entry.
	for event in 10:
		scene.campaign.state = "event"
		scene.campaign.nodes[str(scene.campaign.stage)] = {"kind":"event","title":"测试事件","event":event,"trait_source":"skull","recruit_reward":{"skeleton":2} if event == 8 else {"zombie":1}}
		scene.show_route_state()
		assert(scene.flow.scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO)
		if event == 9: assert(scene.flow.buttons.has("revive_grave") and scene.flow.buttons.has("sacrifice_grave"))
		if event == 8: assert(scene.flow.buttons.has("binding_choose_donor") and scene.flow.buttons.has("binding_leave"))
		if event >= 5:
			var portraits = scene.flow.body.find_children("*","PanelContainer",true,false).filter(func(child): return child.tooltip_text.contains("盾击" if event == 8 else "抓挠"))
			assert(portraits.size() == 1 and portraits[0].tooltip_text.contains("生命"))
		scene.campaign.state = "camp"
	scene.campaign.elite_sacrifice_progress = 5
	scene.show_elite_summoning()
	assert(scene.flow.buttons.has("claim_ready_elite"))
	scene.queue_free()
	await process_frame
	await create_timer(0.6).timeout
	print("PASS route three UI: entry, offers, connected map, battle, ten events, ready summon")
	quit()
