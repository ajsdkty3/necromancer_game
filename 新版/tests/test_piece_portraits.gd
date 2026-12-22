extends SceneTree
const Portrait = preload("res://scripts/visual/PiecePortrait.gd")
func _initialize(): call_deferred("run")
func run():
	var row := HBoxContainer.new()
	root.add_child(row)
	for kind in ["hollow_skeleton_sword","hollow_skeleton","hollow_skeleton_chain","scavenger","vagrant","dog","pale_lady"]:
		var image := Portrait.new()
		image.unit_type = kind
		image.team = "undead" if kind.begins_with("hollow") or kind == "pale_lady" else "human"
		image.custom_minimum_size = Vector2(160,180)
		row.add_child(image)
	for i in 6: await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		for child in row.get_children():
			assert(child.texture is ImageTexture)
			assert(not child.texture.get_image().get_used_rect().size == Vector2i.ZERO)
		root.get_texture().get_image().save_png("user://current_piece_portraits.png")
		assert(Portrait.cache.size() == 7)
	print("PASS current piece portraits: model factory, nonempty rendered images, static cache")
	row.queue_free()
	await process_frame
	quit()
