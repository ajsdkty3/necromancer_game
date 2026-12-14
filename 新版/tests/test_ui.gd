extends SceneTree
const Rules = preload("res://scripts/Rules.gd")

func _initialize():
	call_deferred("run")

func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.start_test(0)
	await process_frame
	scene.selected = "guard"
	scene.refresh()
	assert(scene.buttons.size() == 6)
	assert(scene.buttons[1].disabled, "Sweep costs 8AP and cannot be used with 6AP")
	assert(not scene.buttons[0].disabled)
	assert(scene.status.text.contains("独立AP"))
	assert(not scene.end_button.disabled)
	assert(scene.reachable.size() > 0)
	scene.mode = "MOVE"
	await process_frame
	# 图形模式运行时保存首关选中状态，用于检查布局。
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://first_level.png")
	await scene.run_action({"actor":"guard","kind":"MOVE","cell":[4,5]})
	assert(scene.engine.unit("guard").position == [4,5])
	assert(scene.engine.unit("guard").ap == 5)
	assert(not scene.busy)
	scene.selected = "guard"
	scene.refresh()
	scene.select_action("SWEEP")
	scene.select_action("")
	assert(scene.mode == "")
	scene.restart()
	assert(scene.engine.unit("guard").ap == 6 and scene.engine.units.size() == 4)
	await scene.run_action({"kind":"END_TURN"})
	var deadline := Time.get_ticks_msec() + 15000
	while (scene.engine.phase == "human" or scene.busy) and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(scene.engine.phase == "undead" and not scene.busy, "AI animation must finish and return control")
	assert(scene.engine.round_number == 2 and not scene.end_button.disabled)
	assert(scene.engine.unit("shield").protecting)
	scene.level = 2
	scene.install_battle(Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json"))))
	assert(scene.engine.units.size() == 6 and scene.restart_button.text.contains("第二关"))
	scene.selected = "hollow_hook"
	scene.refresh()
	assert(scene.detail.text.contains("HP 4/4") and scene.detail.text.contains("独立AP 10/10"))
	assert(scene.buttons[1].tooltip_text.contains("移动触发1基础伤害"))
	assert(scene.buttons[1].disabled)
	assert(not scene.end_button.disabled)
	await scene.run_action({"actor":"guard","kind":"END_UNDEAD"})
	deadline = Time.get_ticks_msec() + 15000
	while (scene.engine.active_hollow() != "" or scene.busy) and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(not scene.busy)
	assert(scene.engine.unit("hollow_hook").auto_done)
	scene.selected = "ambusher_0"
	scene.refresh()
	assert(scene.detail.text.contains("恃众凌弱") and not scene.detail.text.contains("众志成城"))
	assert(scene.buttons[1].tooltip_text.contains("八方向直线5格"))
	scene.mode = "SHOOT"
	await process_frame
	print("UI: startup, availability, movement, cancel, restart, full AI turn playback passed")
	scene.queue_free()
	await process_frame
	quit()
