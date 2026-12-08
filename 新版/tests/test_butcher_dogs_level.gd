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
	var expected := {"pale_knight":1,"bound_zombie":1,"hollow_scavenger":3,"butcher":2,"dog":4}
	for kind in expected:
		check(e.units.filter(func(u): return u.type == kind).size() == expected[kind],"exact unit count "+kind)
	check(e.units.size() == 11,"total unit count")
	var positions: Dictionary = {}
	for u in e.units:
		check(e.inside(Rules.cell(u.position)) and not positions.has(str(u.position)) and not e.obstacles.has(u.position),"legal deployment")
		positions[str(u.position)] = true
		check(u.autonomous == (u.type == "hollow_scavenger"),"only hollows autonomous")
	check(e.unit("scavenger_ally_0").hp == 10 and e.unit_definition(e.unit("scavenger_ally_0")).damage == 2,"full-stat unbound scavengers")
	e.die(e.unit("dog_0"))
	check(e.unit("dog_0_corpse").alive and e.units.size() == 12,"death creates a corpse before the next player turn")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	var campaign_before = scene.campaign
	var roster_before: Array = scene.campaign.roster.duplicate(true)
	scene.show_tests()
	check(scene.flow.buttons.has("test1") and scene.flow.buttons.has("test2") and scene.flow.buttons.has("test3") and scene.flow.buttons.has("test4"),"all four test entries")
	scene.flow.buttons.test3.pressed.emit()
	check(scene.level == 3 and not scene.campaign_mode and scene.engine.units.size() == 11 and not scene.flow.visible,"new entry launches standalone test")
	check(scene.campaign == campaign_before and scene.campaign.roster == roster_before,"campaign untouched")
	scene.engine.die(scene.engine.unit("dog_0"))
	scene.retry_current()
	check(scene.engine.unit("dog_0").alive and scene.engine.unit("dog_0_corpse").is_empty(),"restart restores test")
	scene.show_tests()
	scene.flow.buttons.test4.pressed.emit()
	check(scene.level == 4 and not scene.campaign_mode and scene.engine.units.size() == 17,"fourth menu item launches the new fixture")
	var roster := {"pale_lady":1,"hollow_zombie":8,"vagrant":4,"scavenger":4}
	for kind in roster:
		check(scene.engine.units.filter(func(u): return u.type == kind).size() == roster[kind],"correct unit count for "+kind)
	var battle_positions: Dictionary = {}
	for u in scene.engine.units:
		check(scene.engine.inside(Rules.cell(u.position)) and not battle_positions.has(u.position),"valid separate deployment")
		battle_positions[u.position] = true
		if u.type == "hollow_zombie": check(u.autonomous and u.position[0] == 5,"unbound zombies start in the front column")
		if u.team == "human": check(u.morale == 10,"enemy bandits start with morale")
	check(scene.engine.active_undead() == "pale_lady" and scene.campaign.roster == roster_before,"Pale Lady acts first without changing the campaign")
	scene.queue_free()
	await process_frame
	print("Butcher and dogs test level: ",failures," failures")
	quit(1 if failures else 0)
