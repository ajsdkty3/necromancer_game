extends SceneTree
func _initialize(): call_deferred("run")
func run():
	root.size = Vector2i(1440,900)
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(2)
	assert(scene.flow.buttons.has("choose_0") and scene.flow.buttons.has("choose_2") and not scene.flow.buttons.has("choose_3"))
	scene.flow.buttons.choose_0.pressed.emit()
	scene.campaign.grant_followers({"skeleton_sword":1})
	var id: String = scene.campaign.roster.back().id
	scene.show_team()
	await process_frame
	var ui = scene.team_inventory
	var tile = ui.board.find_child("UnitTile_"+id,true,false)
	assert(tile != null and ui.get_child_count() == 1)
	assert(not tile._can_drop_data(Vector2.ZERO,{"inventory_part":0}))
	var mate: String = scene.campaign.roster[1].id
	assert(tile._can_drop_data(Vector2.ZERO,{"roster_member":mate}))
	tile._drop_data(Vector2.ZERO,{"roster_member":mate})
	assert(scene.campaign.formation_positions().has(mate))
	ui.board.find_child("UnitTile_"+id,true,false).pressed.emit()
	await process_frame
	assert(ui.details.visible and ui.selected_id == id)
	print("PASS roster: formation drag, details, no bag")
	ui.close_member()
	await process_frame
	assert(ui.selected_id == "" and ui.board.visible)
	scene.queue_free()
	await process_frame
	quit()
