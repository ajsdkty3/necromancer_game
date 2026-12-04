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
		if enemy.team == "human": scene.engine.hit(scene.engine.unit("pale_knight"),enemy,100,"预览")
	scene.campaign.resolve(scene.engine)
	scene.show_rewards()
	await capture("reward_menu.png")
	scene.claim_reward("raise_0")
	scene.show_team(scene.campaign.roster[2].id)
	await capture("team_menu.png")
	print("Saved main_menu.png, reward_menu.png, team_menu.png in user data directory")
	scene.queue_free()
	await process_frame
	quit()
