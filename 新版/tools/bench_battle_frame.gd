# Same seeded campaign battle for GPU frame-time and CPU sync/AI comparisons.
# Run graphically with --disable-vsync; headless cannot measure rendering cost.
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

	game.flow.hide()
	game.set_process(false)
	for i in 30:
		game.queue_redraw()
		await process_frame
	var start := Time.get_ticks_usec()
	for i in 120:
		game.queue_redraw()
		await process_frame
	print("BENCH frame_ms=",(Time.get_ticks_usec()-start)/120000.0," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	start = Time.get_ticks_usec()
	for i in 200: board.sync(game)
	print("BENCH sync_ms=",(Time.get_ticks_usec()-start)/200000.0)
	engine.phase = "human"
	start = Time.get_ticks_usec()
	var result: Dictionary = game.compute_ai(engine.observation(),false)
	print("BENCH ai_ms=",(Time.get_ticks_usec()-start)/1000.0," steps=",result.steps.size())
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://battle_optimized.png")
	game.queue_free()
	await process_frame
	quit()
