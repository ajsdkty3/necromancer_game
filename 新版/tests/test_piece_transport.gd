extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
const Rules = preload("res://scripts/Rules.gd")
const Game = preload("res://scripts/Battle.gd")

func _initialize(): call_deferred("run")

func run():
	var route = Route.new()
	route.start_new(731)
	while route.state != "battle":
		if route.state == "choice": route.choose_followers(0)
		elif route.state == "event": route.roll_remains()
		else: route.advance()
	var game = Game.new()
	root.add_child(game)
	game.set_process(false)
	game.campaign = route
	game.campaign_mode = true
	game.level = 103
	var engine = route.battle
	game.install_battle(engine)
	game.set_wasteland_audio(false)
	var actor: Dictionary = engine.unit(engine.active_undead())
	var start := Rules.cell(actor.position)
	var paths: Dictionary = engine.paths(actor.id)
	var goal := start
	for p in paths:
		if p.x != start.x and p.y != start.y and p.distance_to(start) > goal.distance_to(start): goal = p
	assert(goal != start)
	var expected := [start]
	for step in paths[goal]: expected.append(Rules.cell(step))
	game.run_action({"kind":"MOVE","actor":actor.id,"cell":Rules.packed(goal)})
	assert(game.motion_path == expected)
	var board = game.heath
	var heights := {0.0:0.0,0.12:0.5,0.5:1.0,0.88:0.5,1.0:0.0}
	for t in heights:
		game.progress = t
		board.sync(game)
		var pos: Vector3 = board.pieces[actor.id].position
		var target := Vector2(start) if t < 0.5 else Vector2(goal)
		if t == 0.5: target = Vector2(start).lerp(Vector2(goal),0.5)
		assert(game.animated_cell(actor).is_equal_approx(target))
		assert(is_equal_approx(pos.y,game.PICKUP_HEIGHT*heights[t]))
	game.progress = 0.0
	game.queue_redraw()
	await process_frame
	for p in expected: assert(board.fills[p.x+p.y*engine.width].a > 0.0)
	while game.busy: await process_frame
	assert(game.motion_path.is_empty() and Rules.cell(actor.position) == goal)
	board.sync(game)
	assert(board.pieces[actor.id].position.y == 0.0)
	var steps := [{"kind":"move","actor":"a","from":[0,0],"to":[1,0]},{"kind":"attack"},{"kind":"move","actor":"a","from":[1,0],"to":[1,1]}]
	assert(game.walk_segment(steps,0).path == [Vector2i.ZERO,Vector2i.RIGHT])
	print("PASS vertical pickup, straight travel, landing, full route and reaction break")
	game.queue_free()
	await process_frame
	quit()
