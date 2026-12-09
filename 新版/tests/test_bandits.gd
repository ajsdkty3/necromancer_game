extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
var failures := 0
func check(value: bool, label: String):
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func fixture():
	var e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	e.obstacles.clear()
	e.unit("guard").position = [5,5]
	e.unit("guard").hp = 50
	e.unit("guard").max_hp = 50
	e.unit("raider_0").position = [4,5]
	e.unit("raider_1").position = [6,5]
	e.unit("ambusher_0").position = [5,4]
	e.unit("ambusher_1").position = [9,5]
	e.unit("hollow_hook").position = [0,0]
	e.phase = "human"
	e.human_order = ["raider_0","raider_1","ambusher_0","ambusher_1"]
	return e

func _initialize():
	var e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	check(e.units.size() == 6,"second level roster")
	for row in [["scavenger",6,2,3],["vagrant",6,2,4],["raider",6,2,4],["ambusher",6,2,4]]:
		var d: Dictionary = e.definitions[row[0]]
		check(d.ap == row[1] and d.damage == row[2] and d.normal_cost == row[3],"updated bandit balance")
		var hollow: Dictionary = e.definitions["hollow_"+row[0]]
		var bound: Dictionary = e.definitions["bound_"+row[0]]
		check(hollow.ap == d.ap and hollow.damage == d.damage and hollow.hp == d.hp,"unbound inherits original AP, HP and damage")
		check(bound.ap == d.ap and bound.damage == d.damage,"bound uses independent AP and original damage")
		check(hollow.normal_cost == d.normal_cost and bound.normal_cost == d.normal_cost,"variants inherit costs")
	for level in [101,102,103,104]:
		var route = Rules.new(42,true,level)
		for enemy in route.units:
			if enemy.team != "human": continue
			var delta: Vector2i = (Rules.cell(enemy.position)-Rules.cell(route.unit("pale_knight").position)).abs()
			check(delta.x in [10,11,9] and delta.x+delta.y <= 13,"route deployment roughly ten cells apart")
	check(e.unit("hollow_hook").hp == 4 and e.definitions.hollow_hook.damage == 1,"unbound hook uses one fifth of original stats")
	check(e.unit(e.human_order[0]).speed == 8 and e.unit(e.human_order[3]).speed == 7,"speed order")
	e = fixture()
	check(e.bonus(e.unit("raider_0")) == 0,"bandits do not gain human unity")
	var events: Array = e.execute({"actor":"raider_0","kind":"CHOP","target":"guard"})
	var hits: Array = events.filter(func(x): return x.kind == "damage")
	check(hits.size() == 3 and hits.all(func(x): return x.amount == 3),"frenzy three separate three damage hits")
	check(e.unit("guard").hp == 41 and e.unit("raider_0").ap == 2,"frenzy cost and damage")
	e = fixture()
	e.human_index = 3
	e.unit("ambusher_1").position = [9,9]
	check(e.validate({"actor":"ambusher_1","kind":"SHOOT","target":"guard"}),"ranged surround advantage")
	e.execute({"actor":"ambusher_1","kind":"SHOOT","target":"guard"})
	check(e.unit("guard").hp == 44,"weak shot (2+1)*2")
	e.unit("ambusher_1").position = [9,5]
	check(e.attack_range(e.unit("ambusher_1"),Vector2i(14,0)),"diagonal five range")
	check(not e.attack_range(e.unit("ambusher_1"),Vector2i(14,1)),"off axis excluded")
	check(not e.attack_range(e.unit("ambusher_1"),Vector2i(3,5)),"six range excluded")
	e = fixture()
	e.unit("ambusher_0").position = [0,8]
	check(not e.surrounded(e.unit("raider_0"),e.unit("guard")),"two adjacent allies insufficient")
	e.execute({"actor":"raider_0","kind":"CHOP","target":"guard"})
	check(e.unit("guard").hp == 46,"no surround no bonus")
	e = fixture()
	e.unit("guard").hp = 1
	events = e.execute({"actor":"raider_0","kind":"CHOP","target":"guard"})
	check(events.filter(func(x): return x.kind == "damage").size() == 1,"stop strikes after death")
	e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	for turn in 10:
		if e.winner != "": break
		while e.active_hollow() != "": e.execute(Hollow.choose_action(e))
		e.execute({"kind":"END_ALL"})
		var count := 0
		while e.phase == "human" and e.winner == "" and count < 40:
			var id: String = e.human_order[e.human_index]
			var a: Dictionary = Policy.choose_action(e.observation(),e.actions(id))
			check(e.validate(a),"AI legal action")
			e.execute(a)
			count += 1
		check(count < 40,"AI turn terminates")
	check(e.winner == "human","bandits advance and finish stationary opponents")
	print("Bandits: ",failures," failures")
	quit(1 if failures else 0)
