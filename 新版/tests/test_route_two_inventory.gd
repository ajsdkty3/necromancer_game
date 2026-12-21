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
	scene.campaign.unequipped_parts = ["ghost_head","soul_particle","blood_fang","ghoul_stomach","wooden_shield"]
	scene.show_team()
	await process_frame
	var ui = scene.team_inventory
	var first = ui.bag.find_child("BagPart_0",true,false)
	var fifth = ui.bag.find_child("BagPart_4",true,false)
	assert(fifth._can_drop_data(Vector2.ZERO,first.payload))
	fifth._drop_data(Vector2.ZERO,first.payload)
	assert(scene.campaign.inventory_slots()[4] == 0 and scene.campaign.inventory_slots()[0] == 4)
	var empty = ui.bag.find_child("BagEmpty_12",true,false)
	empty._drop_data(Vector2.ZERO,{"inventory_part":0})
	assert(scene.campaign.inventory_slots()[12] == 0 and scene.campaign.inventory_slots()[4] == -1)
	ui.show_member(id)
	await process_frame
	assert(ui.details.visible and ui.bag.visible and ui.left.get_global_rect().end.x <= ui.bag.get_global_rect().position.x)
	var item = ui.bag.find_child("BagPart_4",true,false)
	item.pressed.emit()
	assert(scene.campaign.equipped_parts(scene.campaign.trait_member(id)) == ["wooden_shield",null])
	await process_frame
	ui.details.find_child("EquippedPart_0",true,false).pressed.emit()
	assert(scene.campaign.equipped_parts(scene.campaign.trait_member(id)) == [null,null])
	var target_tile = ui.board.find_child("UnitTile_"+id,true,false)
	assert(target_tile._can_drop_data(Vector2.ZERO,{"inventory_part":0}))
	target_tile._drop_data(Vector2.ZERO,{"inventory_part":0})
	ui.equip_part(id,0)
	assert(not ui.board.find_child("UnitTile_"+id,true,false)._can_drop_data(Vector2.ZERO,{"inventory_part":0}))
	var count: int = scene.campaign.unequipped_parts.size()
	ui.equip_part(id,0)
	assert(scene.campaign.unequipped_parts.size() == count)
	assert(ui.bag._can_drop_data(Vector2.ZERO,{"equipped_member":id,"slot":1}))
	ui.bag._drop_data(Vector2.ZERO,{"equipped_member":id,"slot":1})
	assert(scene.campaign.unequipped_parts.size() == count+1)
	ui.close_member()
	await process_frame
	assert(ui.selected_id == "" and ui.board.visible)
	ui.show_member(id)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://route_two_inventory_preview.png")
		print("SCREENSHOT ",ProjectSettings.globalize_path("user://route_two_inventory_preview.png"))
	print("PASS inventory UI: selection, left detail and right bag, click equip/unload, full slots, drag unloading")
	scene.queue_free()
	await process_frame
	quit()
