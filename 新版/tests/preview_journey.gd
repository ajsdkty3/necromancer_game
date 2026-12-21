extends SceneTree
func _initialize(): call_deferred("run")
func capture(file: String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://" + file)
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	await capture("main_menu.png")
	scene.start_campaign()
	scene.campaign.stage = 6
	scene.campaign.encounters[6] = scene.campaign.encounter_pools[2].encounters[4].duplicate(true)
	scene.campaign.state = "camp"
	scene.install_battle(scene.campaign.launch())
	for enemy in scene.engine.units.duplicate():
		if enemy.team == "human": scene.engine.hit(scene.engine.unit("pale_lady"),enemy,100,"预览")
	scene.shown = scene.engine.observation()
	scene.refresh()
	scene.show_victory_overlay()
	await capture("reward_menu.png")
	scene.victory_overlay.hide()
	scene.campaign.confirm_rewards()
	scene.show_team()
	await capture("team_menu.png")
	print("Saved main_menu.png, reward_menu.png, team_menu.png in user data directory")
	scene.queue_free()
	await process_frame
	quit()
