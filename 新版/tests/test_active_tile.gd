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

	assert(board.soil.get_shader_parameter("baked_field"))
	assert(board.soil.get_shader_parameter("baked_ground") != null)
	var actor: Dictionary = engine.unit(engine.active_undead())
	var p := Rules.cell(actor.position)
	var index: int = p.x+engine.width*p.y
	for mode in ["", "BLESSING", "ORDER_ATTACK"]:
		game.mode = mode
		game.selected = "" # Deselecting must not hide the acting unit.
		board.sync(game)
		game.draw_current_actor_tile(game.ordered_visible_units())
		assert(board.fills[index].a > 0.0)
		assert(board.ink[index].r > board.ink[index].b)
		board.flush_tiles()
		assert(board.uploaded_fills == board.fills)
	game.selected = engine.human_order[0]
	game.busy = true
	board.sync(game)
	game.draw_current_actor_tile(game.ordered_visible_units())
	assert(board.fills[index].a > 0.0)
	engine.phase = "human"
	game.shown = engine.observation()
	board.sync(game)
	game.draw_current_actor_tile(game.ordered_visible_units())
	assert(board.fills[index].a == 0.0)
	var enemy: Dictionary = engine.unit(engine.human_order[0])
	p = Rules.cell(enemy.position)
	index = p.x+engine.width*p.y
	assert(board.fills[index].a > 0.0)
	engine.winner = "undead"
	game.shown = engine.observation()
	board.sync(game)
	game.draw_current_actor_tile(game.ordered_visible_units())
	assert(board.fills[index].a == 0.0)
	print("PASS current actor marker: deselection, other selection, targeting, animation, enemy turn, battle end; baked terrain loaded")
	game.queue_free()
	await process_frame
	quit()
