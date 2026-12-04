extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func run():
	var c = Campaign.new()
	c.start_new(42)
	c.roster.append({"id":"hollow","type":"hollow_scavenger","hp":5,"max_hp":5})
	c.state = "camp"
	var e = c.launch()
	var knight: Dictionary = e.unit("pale_knight")
	knight.wounds = 3
	e.execute({"actor":knight.id,"kind":"WAIT"})
	check(e.active_hollow() == "hollow","hollow interleaves")
	e.execute({"actor":"hollow","kind":"END_AUTO"})
	var completed: String = e.active_undead()
	e.unit(completed).wounds = 3
	e.execute({"actor":completed,"kind":"END_UNDEAD"})
	var hp: int = e.unit(completed).hp
	var order: Array = e.undead_order.duplicate()
	var events: Array = e.execute({"kind":"END_ALL"})
	check(e.phase == "human" and e.human_index == 0,"enters enemy phase")
	check(knight.hp == 12 and knight.wounds == 1,"waited unit effects applied once")
	check(e.unit(completed).hp == hp and e.unit(completed).wounds == 1,"already finished unit not processed again")
	check(not e.validate({"kind":"END_ALL"}),"enemy turn cannot end all")
	check(e.undead_order == order,"does not reorder current queue")
	while e.phase == "human": e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	check(e.active_undead() == "pale_knight" and knight.ap == 6 and not knight.waited,"normal next round")
	# Remaining hollow is ended without taking AI actions.
	c = Campaign.new()
	c.start_new(42)
	c.roster.append({"id":"slow_hollow","type":"hollow_vagrant","hp":5,"max_hp":5})
	c.state = "camp"
	e = c.launch()
	var position: Array = e.unit("slow_hollow").position.duplicate()
	e.unit("slow_hollow").wounds = 1
	e.execute({"kind":"END_ALL"})
	check(e.unit("slow_hollow").position == position and e.unit("slow_hollow").hp == 4 and e.unit("slow_hollow").auto_done,"remaining hollow skips actions but settles effects")
	# Terminal damage stops immediately.
	c = Campaign.new()
	e = c.start_new(42)
	c.roster = c.roster.slice(0,1)
	c.state = "camp"
	e = c.launch()
	e.unit("pale_knight").hp = 1
	e.unit("pale_knight").wounds = 1
	e.execute({"kind":"END_ALL"})
	check(e.winner == "human" and e.phase == "undead","terminal settlement stops before enemy actions")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	check(not scene.end_all_button.disabled,"button enabled on player turn")
	scene.end_all_button.pressed.emit()
	while scene.busy: await process_frame
	check(scene.engine.phase == "human" and scene.end_all_button.disabled,"button performs end-all and disables")
	scene.queue_free()
	await process_frame
	print("End all: ",failures," failures")
	quit(1 if failures else 0)
