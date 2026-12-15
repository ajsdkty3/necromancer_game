extends SceneTree

func _initialize(): call_deferred("run")

func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.flow.buttons.start.pressed.emit()
	var story = scene.flow_layer.get_node("OpeningStory")
	assert(scene.campaign == null)
	assert(story.PANELS.size() == 7)
	for index in 7:
		assert(story.panel_index == index)
		assert(story.caption.text == story.PANELS[index])
		assert(scene.campaign == null)
		story.next_button.pressed.emit()
	assert(story.ended)
	assert(scene.campaign.route_id == 1 and scene.campaign.stage == 1)
	assert(scene.campaign.state == "choice")
	var campaign = scene.campaign
	story.advance()
	assert(scene.campaign == campaign)
	await process_frame
	assert(not scene.flow_layer.has_node("OpeningStory"))
	scene.show_main_menu()
	scene.flow.buttons["continue"].pressed.emit()
	assert(not scene.flow_layer.has_node("OpeningStory"))
	scene.show_main_menu()
	scene.flow.buttons.start_route_two.pressed.emit()
	assert(scene.campaign.route_id == 2 and not scene.flow_layer.has_node("OpeningStory"))
	scene.queue_free()
	print("Opening story: seven panels, click progression, route one start, continue and route two passed")
	quit()
