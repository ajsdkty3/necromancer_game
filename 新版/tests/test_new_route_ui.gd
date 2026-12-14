extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(2)
	assert(scene.campaign.last_stage == 10 and scene.campaign.state == "choice")
	assert(scene.flow.buttons.has("choose_0") or scene.flow.buttons.has("choice_0"))
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://new_route_two_choice.png")
	scene.queue_free()
	print("Route two choice UI passed")
	quit()
