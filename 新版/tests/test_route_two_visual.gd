extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
const Rules = preload("res://scripts/Rules.gd")
const Game = preload("res://scripts/Battle.gd")
const Pieces = preload("res://scripts/visual/CampaignPieces.gd")

func _initialize(): call_deferred("run")

func run():
	var route = Route.new()
	route.start_new(731)
	while route.state != "battle":
		if route.state == "choice": route.choose_followers(0)
		elif route.state == "event": route.roll_remains()
		else: route.advance()
	var engine = route.battle
	assert(engine.width == 14 and engine.height == 10)
	assert(engine.obstacles.size() > 0)
	# All free ground stays connected; neither deployment area contains obstacles.
	var visited := {Vector2i.ZERO:true}
	var queue := [Vector2i.ZERO]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		for direction in Rules.DIRS:
			var p: Vector2i = current+direction
			if engine.inside(p) and Rules.packed(p) not in engine.obstacles and not visited.has(p):
				visited[p] = true
				queue.append(p)
	assert(visited.size() == 140-engine.obstacles.size())
	for u in engine.units: assert(u.position not in engine.obstacles)
	var game = Game.new()
	root.add_child(game)
	game.set_process(false)
	game.campaign = route
	game.campaign_mode = true
	game.level = game.BREACH_TEST # Returning from a preview must not leak its settings.
	game.install_battle(engine)
	assert(engine.phase == "undead" and engine.first_team == "undead")
	assert(not game.end_button.disabled)
	assert(not game.logs.any(func(line): return "掷骰" in line))
	var board = game.heath
	assert(board != null and board.framed_field and board.campaign_figures)
	assert(board.wall_cells.is_empty() and not board.outlaw_road and not board.dusk)
	assert(game.battle_scenery().is_empty())
	board.sync(game)
	for u in game.shown.units:
		if u.alive: assert(board.pieces.has(u.id))
	# Every registered type has a rendered figure, not a 2D text fallback.
	for kind in engine.definitions:
		var figure = board.make_piece({"type":kind,"team":"undead" if kind.begins_with("hollow_") else "human","corpse":false})
		assert(figure.has_node("Bust"))
		assert(figure.get_node("Bust").mesh.get_aabb().size.y > 0.1)
		figure.free()
	assert(Pieces.new().model("dog",true) == Pieces.new().model("dog",true))
	for angle in 2:
		for x in 14:
			for y in 10:
				var cell := Vector2(x+0.5,y+0.5)
				assert(board.pick(board.project(cell)).distance_to(cell)<0.002)
		board.switch_angle()
	board.sync(game)
	var enemy: Dictionary = engine.units.filter(func(u): return u.team == "human" and not u.corpse)[0]
	engine.die(enemy)
	engine.summon_battle_unit("hollow_skeleton_hammer","visual_summon",[4,0],true,[])
	game.shown = engine.observation()
	board.sync(game)
	assert(board.pieces.has("visual_summon"))
	for u in game.shown.units:
		if u.corpse: assert(board.pieces.has(u.id))
	game.hit_effect = "visual_summon"
	board.sync(game)
	game.hit_effect = ""
	game.motion_id = "visual_summon"
	game.motion_from = Vector2(4,0)
	game.motion_to = Vector2(5,0)
	game.progress = 0.5
	board.sync(game)
	assert(board.pieces.visual_summon.position.is_equal_approx(board.world(Vector2(5,0.5))))
	assert(engine.unit("visual_summon").position == [4,0])
	game.motion_id = ""
	game.queue_redraw()
	for i in 8: await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://route_two_visual.png")
	print("PASS route two visual: 14x10, obstacles, all figures, cached models, picking both views, deaths and summons")
	game.queue_free()
	await process_frame
	quit()
