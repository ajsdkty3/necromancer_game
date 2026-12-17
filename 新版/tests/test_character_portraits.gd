extends SceneTree
const Portraits = preload("res://scripts/CharacterPortraits.gd")
const Rules = preload("res://scripts/Rules.gd")
const CONFIDANTS = ["pale_lady","revenant","vlad","kane","hans","lucas","elizabeth","silas"]
const BANDITS = ["scavenger","vagrant","dog","raider","ambusher","butcher","brute","executioner","headhunter"]
func _initialize(): call_deferred("run")
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	for kind in Portraits.PORTRAITS:
		var art: Resource = Portraits.PORTRAITS[kind]
		assert(art.texture != null and art.region.size.x > 0,kind)
		assert(Rect2(Vector2.ZERO,art.texture.get_size()).encloses(art.region),kind)
		assert(not Geometry2D.triangulate_polygon(art.outline).is_empty(),kind)
	var entries: Array = []
	for i in CONFIDANTS.size():
		entries.append({"id":CONFIDANTS[i],"type":CONFIDANTS[i],"team":"undead","position":[1+i%4*3,1+i/4*3]})
	for i in BANDITS.size():
		entries.append({"id":BANDITS[i],"type":BANDITS[i],"team":"human","position":[1+i%5*3,8+i/5*3]})
	scene.install_battle(Rules.new(42,true,1,{"name":"Portrait preview","width":15,"height":14,"obstacles":[],"units":entries}))
	scene.set_process(false)
	scene.opening_until = 0
	for unit in scene.engine.units:
		assert(scene.portrait_kind(unit) == unit.type,unit.type)
	for kind in BANDITS:
		assert(scene.portrait_kind({"type":"hollow_"+kind,"corpse":false}) == kind)
		assert(scene.portrait_kind({"type":"bound_"+kind,"corpse":false}) == kind)
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1600,1100)
		root.position = Vector2i(-2000,-2000)
		scene.hud.hide()
		scene.fit_battle_camera()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/character_art_preview.png")
	scene.queue_free()
	await process_frame
	print("All ",Portraits.PORTRAITS.size()," portraits validated; confidants and bandits mapped, including reborn variants")
	quit()
