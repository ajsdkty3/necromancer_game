extends SceneTree

func _initialize(): call_deferred("run")

func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.start_test(1)
	scene.set_process(false)
	scene.opening_until = 0
	scene.last_death_until = 0
	scene.last_morale_until = 0
	var lady: Dictionary = scene.engine.unit("pale_lady")
	scene.scale = Vector2.ONE
	scene.offset = Vector2(650,430)-Vector2(lady.position[0],lady.position[1])*scene.cell_size()
	scene.selected = lady.id
	scene.refresh()
	scene.queue_redraw()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://pale_lady_bust_preview_0.png")
	print("Pale Lady: rendered idle portrait")
	scene.queue_free()
	await process_frame
	quit()
