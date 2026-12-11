extends SceneTree
const Rules = preload("res://scripts/Rules.gd")

func _initialize(): call_deferred("run")

func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var entries: Array = []
	var types := ["pale_lady","revenant","hollow_zombie","pale_lady","scavenger","raider","ambusher","dog","butcher"]
	for i in types.size():
		entries.append({"id":"u%d" % i,"type":types[i],"faction":"undead" if i < 4 else "bandit","team":"undead" if i < 4 else "human","position":[5,4] if i == 6 else [2+i%3,2+i/3]})
	scene.install_battle(Rules.new(42,true,1,{"name":"视觉预览","width":9,"height":8,"units":entries,"obstacles":[[6,4]]}))
	scene.set_process(false)
	scene.scale = Vector2.ONE
	scene.offset = Vector2(330,40)
	scene.opening_until = 0
	for ratio in [0.65,0.8,1.0]:
		scene.board_height_ratio = ratio
		for y in 8:
			for x in 9:
				var p := Vector2i(x,y)
				var tile := Rect2(scene.screen(p),scene.cell_size())
				for fraction in [Vector2(0.01,0.01),Vector2(0.5,0.5),Vector2(0.99,0.99)]:
					assert(scene.screen_to_cell(scene.project_grid(Vector2(p)+fraction)) == p)
				var card: Rect2 = scene.unit_card_rect(tile)
				assert(card.position.y < tile.position.y)
				assert(is_equal_approx(card.end.y,tile.end.y-8))
				var body := Rect2(card.position+Vector2(5,23),Vector2(card.size.x-10,card.size.y-25))
				for pose in 4:
					var art: Rect2 = scene.lady_art_rect(body,pose)
					assert(is_equal_approx(art.end.y,body.end.y))
					assert(is_equal_approx(art.size.x/art.size.y,scene.LADY_REGIONS[pose].size.x/scene.LADY_REGIONS[pose].size.y))
					var foreground: Rect2 = scene.unit_card_rect(Rect2(tile.position+Vector2(0,tile.size.y),tile.size))
					var covered_height := maxf(0,art.end.y-foreground.position.y+3.0)
					assert(covered_height/art.size.y <= 0.2501, "foreground including bars must cover at most a quarter of every pose")
	scene.board_height_ratio = 0.8
	var test_card: Rect2 = scene.unit_card_rect(Rect2(Vector2.ZERO,scene.cell_size()))
	for team in ["undead","human"]:
		var bars: Array = scene.unit_bar_rects({"team":team},test_card)
		for bar in bars:
			assert(bar.position.x >= test_card.position.x and bar.end.x <= test_card.end.x)
			assert(bar.end.y < test_card.position.y+23)
			for amount in [0.0,0.5,1.0]:
				var fill: Rect2 = scene.horizontal_bar_fill(bar,amount,1)
				assert(fill.position == bar.position)
				assert(is_equal_approx(fill.size.x,bar.size.x*amount))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene.project_grid(Vector2(4.95,3.95))
	scene._unhandled_input(click)
	assert(scene.selected == "u5", "compressed tile edge selects the correct unit")
	scene._unhandled_input(click)
	assert(scene.selected == "", "second click deselects")
	scene.selected = "u0"
	scene.engine.unit("u5").hp = 6
	scene.engine.unit("u5").morale = 4
	scene.engine.unit("u8").wounds = 3
	scene.engine.unit("u8").bruises = 1
	scene.shown = scene.engine.observation()
	scene.shown.units.reverse()
	var ordered: Array = scene.ordered_visible_units()
	for i in range(1,ordered.size()):
		assert(scene.unit_screen_position(ordered[i-1]).y <= scene.unit_screen_position(ordered[i]).y)
	scene.refresh()
	scene.queue_redraw()
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://upright_units_preview.png")
	print("Projection: tile picking, raised bottom anchors, depth order and undistorted art passed")
	scene.queue_free()
	await process_frame
	quit()
