extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func run():
	var e = Rules.new(42,true,3)
	e.execute({"kind":"SKIP_DEATH_PACT"})
	var expected := {"pale_knight":1,"bound_zombie":1,"hollow_scavenger":3,"butcher":2,"dog":4}
	for kind in expected:
		check(e.units.filter(func(u): return u.type == kind).size() == expected[kind],"exact unit count "+kind)
	check(e.units.size() == 11 and e.revival_limit == 2,"total and revival cap")
	var positions: Dictionary = {}
	for u in e.units:
		check(e.inside(Rules.cell(u.position)) and not positions.has(str(u.position)) and not e.obstacles.has(u.position),"legal deployment")
		positions[str(u.position)] = true
		check(u.autonomous == (u.type == "hollow_scavenger"),"only hollows autonomous")
	check(e.unit("scavenger_ally_0").hp == 5 and e.unit_definition(e.unit("scavenger_ally_0")).damage == 1,"half-stat hollow scavengers")
	e.die(e.unit("dog_0"))
	for turn in 100:
		if e.revival_count > 0: break
		e.phase = "human"
		e.human_index = e.human_order.size()
		e.skip_dead()
	check(e.revival_count == 1 and e.units.any(func(u): return u.type == "hollow_dog"),"test level supports corpse revival")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	var campaign_before = scene.campaign
	var roster_before: Array = scene.campaign.roster.duplicate(true)
	scene.show_tests()
	check(scene.flow.buttons.has("test1") and scene.flow.buttons.has("test2") and scene.flow.buttons.has("test3"),"all three test entries")
	scene.flow.buttons.test3.pressed.emit()
	check(scene.level == 3 and not scene.campaign_mode and scene.engine.units.size() == 11 and not scene.flow.visible,"new entry launches standalone test")
	check(scene.campaign == campaign_before and scene.campaign.roster == roster_before,"campaign untouched")
	scene.engine.die(scene.engine.unit("dog_0"))
	scene.retry_current()
	check(scene.engine.unit("dog_0").alive and scene.engine.revival_count == 0,"restart restores test")
	scene.queue_free()
	await process_frame
	print("Butcher and dogs test level: ",failures," failures")
	quit(1 if failures else 0)
