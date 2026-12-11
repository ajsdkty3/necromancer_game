extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	var entries: Array = []
	var types := ["pale_lady","bound_zombie","hollow_zombie","bound_vagrant","hollow_vagrant","vagrant"]
	for i in types.size():
		entries.append({"id":"u%d" % i,"type":types[i],"team":"human" if i == 5 else "undead","faction":"bandit" if i == 5 else "undead","position":[3+i%3,2+i/3*2]})
	scene.install_battle(Rules.new(42,true,1,{"name":"素材预览","width":10,"height":8,"units":entries,"obstacles":[]}))
	scene.set_process(false)
	scene.scale = Vector2.ONE
	scene.offset = Vector2(200,30)
	scene.opening_until = 0
	assert(scene.portrait_kind(scene.engine.unit("u1")) == "zombie")
	assert(scene.portrait_kind(scene.engine.unit("u4")) == "vagrant")
	scene.queue_redraw()
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://zombie_vagrant_preview.png")
	print("Zombie and vagrant portrait preview passed")
	quit()
