extends SceneTree
const Game = preload("res://scripts/Battle.gd")
const Route = preload("res://scripts/RouteTwo.gd")
func _initialize(): call_deferred("run")
func run():
	var game = Game.new()
	root.add_child(game)
	game.set_process(false)
	var route = Route.new()
	route.start_new(731)
	game.campaign = route
	game.campaign_mode = true
	game.show_route_state()
	assert(game.flow.buttons.has("choose_0") and not game.flow.buttons.choose_0.disabled)
	assert(not game.flow.buttons.has("choose_1"))
	for system in [0,1,2,4]: assert(game.flow.buttons["locked_system_%d" % system].disabled)
	var nodes: Dictionary = route.nodes.duplicate(true)
	game.show_route_state()
	assert(nodes == route.nodes)
	game.flow.buttons.choose_0.pressed.emit()
	assert(route.roster.size() == 4 and route.state == "camp")
	route.advance()
	game.show_route_state()
	for i in route.node().offers.size(): assert(game.flow.buttons.has("choose_%d" % i))
	game.flow.buttons.choose_0.pressed.emit()
	assert(route.roster.size() == 5)
	# Render each variant, including all six skeleton choices.
	for choose_unit in [true,false]:
		route.stage = 4
		route.state = "choice"
		var node := {"kind":"choice","depth":4,"title":"test"}
		route.configure_recruit_node(node,choose_unit)
		if choose_unit:
			node.system = 3
			node.offers = []
			for kind in route.SYSTEM_POOLS[3]: node.offers.append({kind:1})
		route.nodes["4"] = node
		game.show_route_state()
		assert(game.flow.buttons.has("choose_%d" % (node.offers.size()-1)))
		var count: int = route.roster.size()
		game.flow.buttons["choose_%d" % (node.offers.size()-1)].pressed.emit()
		assert(route.roster.size() == count+1)
	print("PASS recruitment UI: skeleton-only opening, disabled other races, fixed random results, unit/race choices")
	game.queue_free()
	await process_frame
	quit()
