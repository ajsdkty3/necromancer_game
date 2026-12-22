# Rebuild the fixed 14x10 campaign terrain albedo. Requires a graphical Godot run.
# godot --path 新版 --script res://tools/bake_campaign_ground.gd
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


	var viewport := SubViewport.new()
	viewport.size = Vector2i(2048,2048)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(viewport)
	var rect := ColorRect.new()
	rect.size = Vector2(2048,2048)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/visual/bake_campaign_ground.gdshader")
	for param in board.soil.shader.get_shader_uniform_list():
		var value = board.soil.get_shader_parameter(param.name)
		if value != null: mat.set_shader_parameter(param.name,value)
	rect.material = mat
	viewport.add_child(rect)
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	assert(image.save_png("res://assets/environment/campaign_ground.png") == OK)
	print("Ground baked")
	viewport.queue_free()
	game.queue_free()
	await process_frame
	quit()
