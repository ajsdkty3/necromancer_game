extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
var failures := 0
func check(ok: bool,label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func run():
	var c = Campaign.new()
	var e = c.start_new(42)
	var original: Array = e.undead_order.duplicate()
	var first: String = original[0]
	var second: String = original[1]
	e.unit(first).ap = 2
	e.unit(first).wounds = 3
	var hp: int = e.unit(first).hp
	check(e.actions(first).has({"actor":first,"kind":"WAIT"}),"wait enumerated")
	check(not e.validate({"actor":second,"kind":"WAIT"}),"cannot wait for another unit")
	e.execute({"actor":first,"kind":"WAIT"})
	check(e.undead_order == [original[1],original[2],original[3],original[0]],"first moves to tail")
	check(e.unit(first).ap == 2 and e.unit(first).hp == hp and e.unit(first).wounds == 3,"wait preserves AP and does not settle wounds")
	check(e.active_undead() == second,"next unit active")
	e.execute({"actor":second,"kind":"WAIT"})
	check(e.undead_order == [original[2],original[3],original[0],original[1]],"second wait moves behind first")
	var restored = Planner.restore(e.observation())
	check(restored.undead_order == e.undead_order and restored.unit(first).waited and restored.undead_base_order == original,"snapshot preserves queue and used waits")
	for id in [original[2],original[3]]:
		e.execute({"actor":id,"kind":"END_UNDEAD"})
	check(e.active_undead() == first and e.unit(first).ap == 2,"waited actor returns with remaining AP")
	check(not e.validate({"actor":first,"kind":"WAIT"}),"cannot wait twice")
	e.execute({"actor":first,"kind":"END_UNDEAD"})
	check(e.unit(first).hp == hp-3 and e.unit(first).wounds == 1,"wounds settle only on actual end")
	e.execute({"actor":second,"kind":"END_UNDEAD"})
	check(e.phase == "human","all units finished")
	check(not e.validate({"actor":first,"kind":"WAIT"}),"cannot wait during enemy turn")
	while e.phase == "human":
		e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	check(e.undead_order == original and e.active_undead() == first,"original speed order next round")
	check(e.can_wait(first) and e.unit(first).ap == 6,"new round restores wait and AP")
	# Last remaining unit can wait once without dropping or duplicating its slot.
	for id in original.slice(0,3): e.execute({"actor":id,"kind":"END_UNDEAD"})
	var last: String = original[-1]
	e.execute({"actor":last,"kind":"WAIT"})
	check(e.active_undead() == last and not e.can_wait(last) and e.undead_order.size() == 4,"last-unit wait is safe")
	e.unit(last).stunned = true
	check(not e.can_wait(last),"stunned cannot wait")
	# Autonomous hollow turns remain automatic and cannot use player waiting.
	c = Campaign.new()
	c.start_new(42)
	c.roster.append({"id":"hollow","type":"hollow_ambusher","hp":5,"max_hp":5})
	c.state = "camp"
	e = c.launch()
	check(e.active_hollow() == "hollow" and not e.can_wait("hollow"),"hollow cannot wait")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	var ui_first: String = scene.engine.active_undead()
	check(not scene.wait_button.disabled,"wait UI available")
	await scene.run_action({"actor":ui_first,"kind":"WAIT"})
	check(scene.selected != ui_first and scene.selected == scene.engine.active_undead(),"waiting auto selects next")
	while scene.engine.active_undead() != ui_first:
		await scene.run_action({"actor":scene.engine.active_undead(),"kind":"END_UNDEAD"})
	check(scene.wait_button.disabled and scene.wait_button.text.contains("已等待"),"used wait UI disabled")
	scene.queue_free()
	await process_frame
	print("Wait action: ",failures," failures")
	quit(1 if failures else 0)
