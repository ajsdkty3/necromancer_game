extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	scene.offset = Vector2(350,100)
	var i := 0
	for u in scene.engine.units:
		u.position = [4+i%3,3+i/3]
		u.wounds = 5+i
		u.bruises = 1
		u.disarmed = i%2 == 0
		u.stunned = true
		i += 1
	scene.shown = scene.engine.observation()
	scene.selected = "pale_knight"
	scene.refresh()
	assert(scene.SIZE == 78)
	assert(scene.negative_statuses(scene.engine.unit("pale_knight")).size() == 4)
	assert(scene.negative_statuses({"alive":true,"corpse":true,"wounds":3}).is_empty())
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://status_icons.png")
	scene.queue_free()
	await process_frame
	quit()
