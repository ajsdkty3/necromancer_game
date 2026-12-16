extends SceneTree
const Portraits = preload("res://scripts/UndeadPortraits.gd")
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var entries: Array = []
	var i := 0
	for kind in Portraits.PORTRAITS:
		var art: Resource = Portraits.PORTRAITS[kind]
		assert(art.texture != null and art.region.size.x > 0)
		assert(not Geometry2D.triangulate_polygon(art.outline).is_empty(),kind)
		entries.append({"id":kind,"type":"hollow_"+kind,"team":"undead","autonomous":true,"position":[2+i%5*2,2+i/5*3]})
		i += 1
	entries.append({"id":"lady","type":"pale_lady","team":"undead","position":[0,5]})
	entries.append({"id":"enemy","type":"scavenger","team":"human","position":[12,2]})
	scene.install_battle(Rules.new(42,true,1,{"name":"亡灵兵种素材预览","width":14,"height":9,"obstacles":[],"units":entries}))
	scene.set_process(false)
	scene.opening_until = 0
	for unit in scene.engine.units:
		if unit.team == "undead": assert(scene.portrait_kind(unit) != "")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1400,900)
		root.position = Vector2i(-2000,-2000)
		scene.hud.hide()
		scene.fit_battle_camera()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/undead_art_preview.png")
	scene.queue_free()
	await process_frame
	print("All ten undead portraits load, map and triangulate correctly")
	quit()
