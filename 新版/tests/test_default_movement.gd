extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func click(scene, cell: Vector2i, button: int):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = scene.get_global_transform_with_canvas()*scene.project_grid(Vector2(cell)+Vector2(0.5,0.5))
	scene._unhandled_input(event)
func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.install_battle(Rules.new(42,true,1,{"name":"Movement input","width":10,"height":10,"obstacles":[[3,4]],"units":[
		{"id":"actor","type":"silas","team":"undead","position":[3,3]},
		{"id":"friend","type":"revenant","team":"undead","position":[5,3]},
		{"id":"enemy","type":"scavenger","team":"human","position":[8,8]}
	]}))
	scene.engine.undead_order = ["actor","friend"]
	scene.engine.undead_index = 0
	scene.selected = "actor"
	scene.refresh()
	assert(scene.buttons[0].tooltip_text.begins_with("[1] 渡魂"))
	assert(scene.buttons.size() == 3)
	click(scene,Vector2i(4,3),MOUSE_BUTTON_LEFT)
	assert(scene.selected == "actor" and not scene.busy and scene.engine.unit("actor").position == [3,3] and scene.engine.unit("actor").ap == 6)
	click(scene,Vector2i(4,3),MOUSE_BUTTON_RIGHT)
	while scene.busy: await process_frame
	assert(scene.engine.unit("actor").position == [4,3] and scene.engine.unit("actor").ap == 5)
	click(scene,Vector2i(3,3),MOUSE_BUTTON_RIGHT)
	while scene.busy: await process_frame
	assert(scene.engine.unit("actor").position == [3,3] and scene.engine.unit("actor").ap == 4)
	click(scene,Vector2i(3,4),MOUSE_BUTTON_LEFT)
	assert(scene.engine.unit("actor").position == [3,3] and scene.engine.unit("actor").ap == 4)
	scene.selected = "actor"
	scene.refresh()
	click(scene,Vector2i(5,3),MOUSE_BUTTON_LEFT)
	assert(scene.selected == "friend")
	click(scene,Vector2i(5,3),MOUSE_BUTTON_LEFT)
	assert(scene.selected == "")
	scene.selected = "actor"
	scene.refresh()
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	scene._unhandled_input(key)
	assert(scene.mode == "FERRY")
	click(scene,Vector2i(4,3),MOUSE_BUTTON_LEFT)
	assert(scene.engine.unit("actor").position == [3,3] and scene.engine.unit("actor").ap == 4)
	click(scene,Vector2i(5,3),MOUSE_BUTTON_LEFT)
	assert(scene.ferry_target == "friend")
	click(scene,Vector2i(4,3),MOUSE_BUTTON_RIGHT)
	assert(scene.mode == "" and scene.ferry_target == "" and scene.selected == "actor")
	assert(scene.engine.unit("actor").position == [3,3] and scene.engine.unit("actor").ap == 4)
	click(scene,Vector2i(4,3),MOUSE_BUTTON_RIGHT)
	while scene.busy: await process_frame
	assert(scene.engine.unit("actor").position == [4,3] and scene.engine.unit("actor").ap == 3)
	scene.queue_free()
	await process_frame
	print("Default movement: right-click movement, occupied cells, blocked cells, deselection and skill shortcut passed")
	quit()
