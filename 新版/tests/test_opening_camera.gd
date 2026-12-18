extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	for level in [1,2,15]:
		scene.start_test(level)
		scene.set_process(false)
		var area: Rect2 = scene.battle_view_rect()
		assert(is_equal_approx(scene.scale.x,1.0))
		for u in scene.engine.units:
			if u.team == "undead":
				assert(area.has_point(scene.to_global(scene.project_grid(Vector2(u.position[0],u.position[1])+Vector2(0.5,0.5)))))
		scene.fit_battle_camera()
		for u in scene.engine.units:
			if not u.alive or u.corpse: continue
			var tile := Rect2(scene.portrait_origin(Vector2(u.position[0],u.position[1])),scene.cell_size())
			var card: Rect2 = scene.unit_card_rect(tile)
			var projected := Rect2(scene.to_global(card.position),card.size*scene.scale)
			assert(area.encloses(projected), "opening overview must show both sides outside HUD panels")
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = scene.to_global(scene.project_grid(Vector2(u.position[0],u.position[1])+Vector2(0.5,0.5)))
			scene.selected = ""
			scene._unhandled_input(click)
			assert(scene.selected == u.id,"zoomed board picking")
		var zoom: float = scene.scale.x
		assert(zoom <= 0.701)
		scene.zoom_battle(1.15,area.get_center())
		assert(scene.scale.x > zoom)
		scene.zoom_battle(10.0,area.get_center())
		assert(is_equal_approx(scene.scale.x,2.25))
		scene.fit_battle_camera()
		assert(is_equal_approx(scene.scale.x,zoom))
	scene.start_test(1)
	scene.set_process(false)
	scene.opening_until = 0
	scene.selected = ""
	scene.refresh()
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://opening_overview.png")
	print("Opening camera: both armies fit, zoomed picking and overview reset passed")
	scene.queue_free()
	await process_frame
	quit()
