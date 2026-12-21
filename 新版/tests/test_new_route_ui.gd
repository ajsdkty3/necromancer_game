extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(2)
	assert(scene.campaign.route_id == 2 and scene.campaign.last_stage == 12 and scene.campaign.state == "choice")
	assert(scene.flow.buttons.has("choose_4"))
	var route_two = scene.campaign
	scene.flow.buttons.choose_3.pressed.emit()
	assert(route_two.state == "map" and route_two.stage == 2)
	assert(route_two.choose_location(1))
	scene.show_route_state()
	assert(scene.engine.setup.terrain == "wasteland" and not scene.engine.obstacles.is_empty())
	scene.show_main_menu()
	scene.flow.buttons.start_route_three.pressed.emit()
	var route_three = scene.campaign
	assert(route_three.route_id == 3 and route_three.state == "choice")
	scene.show_main_menu()
	scene.flow.buttons.continue_route_two.pressed.emit()
	assert(scene.campaign == route_two and scene.campaign.state == "battle")
	scene.show_main_menu()
	scene.flow.buttons.continue_route_three.pressed.emit()
	assert(scene.campaign == route_three and scene.flow.buttons.has("choose_4"))
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://new_route_two_choice.png")
	scene.queue_free()
	print("Route two branching map and independent route progress passed")
	quit()
