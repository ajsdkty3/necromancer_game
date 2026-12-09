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
	check(e.unit("scavenger_ally_0").hp == 5 and e.unit_definition(e.unit("scavenger_ally_0")).damage == 2,"full-stat unbound scavengers")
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
	check(scene.flow.buttons.has("formation_test1") and scene.flow.buttons.has("formation_test5"),"each end of the test list exposes formation")
	scene.flow.buttons.formation_test1.pressed.emit()
	check(scene.flow.buttons.has("formation_start"),"formation shown before combat")
	scene.move_formation_slot("hollow_dog_0",0,15)
	scene.move_formation_slot("pale_lady",1,13)
	scene.flow.buttons.formation_start.pressed.emit()
	check(scene.engine.unit("hollow_dog_0").position == [5,15] and scene.engine.unit("pale_lady").position == [3,13],"test uses chosen positions")
	scene.retry_current()
	check(scene.engine.unit("hollow_dog_0").position == [5,15],"test retry retains formation")
	check(scene.level == 1 and scene.engine.units.size() == 26 and not scene.campaign_mode,"test one opens the replacement encounter")
	var first_roster := {"pale_lady":1,"revenant":1,"hollow_dog":2,"hollow_ambusher":2,"hollow_raider":2,"hollow_butcher":2,"headhunter":2,"ambusher":6,"vagrant":8}
	for kind in first_roster:
		check(scene.engine.units.filter(func(u): return u.type == kind).size() == first_roster[kind],"test one unit count for "+kind)
	check(scene.engine.active_undead() == "pale_lady","Pale Lady opens test one")
	scene.show_tests()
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
