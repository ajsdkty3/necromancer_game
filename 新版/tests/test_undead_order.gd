extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
var failures := 0
func check(ok: bool,label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func fixture(seed_value := 42):
	var c = Campaign.new()
	c.start_new(seed_value)
	c.roster.append({"id":"fast","type":"hollow_ambusher","hp":5,"max_hp":5})
	c.roster.append({"id":"slow","type":"hollow_vagrant","hp":5,"max_hp":5})
	c.state = "camp"
	return c.launch()
func end_undead(e):
	while e.phase == "undead" and e.winner == "":
		var id: String = e.active_undead()
		e.execute({"actor":id,"kind":"END_AUTO" if e.active_hollow() != "" else "END_UNDEAD"})
func run():
	var e = fixture()
	var order: Array = e.undead_order.duplicate()
	check(order[0] == "fast" and order[1] == "pale_knight","speed eight hollow before speed five player")
	check(e.active_hollow() == "fast" and not e.player_turn(),"automatic only at own slot")
	check(e.undead_order == fixture().undead_order,"seeded tie order")
	var slow_sequences: Dictionary = {}
	for seed_value in range(10):
		slow_sequences[str(fixture(seed_value).undead_order)] = true
	check(slow_sequences.size()>1,"tie order randomized at start")
	e.execute({"actor":"fast","kind":"END_AUTO"})
	check(e.active_undead() == "pale_knight" and e.player_turn(),"then knight player turn")
	var later: String = order[2]
	check(not e.can_act(e.unit(later)) and e.actions(later).is_empty(),"later unit locked")
	check(not e.validate({"actor":later,"kind":"END_UNDEAD"}),"cannot end wrong unit")
	e.unit("pale_knight").wounds = 3
	e.execute({"actor":"pale_knight","kind":"END_UNDEAD"})
	check(e.unit("pale_knight").hp == 12 and e.unit("pale_knight").wounds == 1,"wounds at individual end")
	check(e.active_undead() == later and not e.can_act(e.unit("pale_knight")),"cannot return to finished unit")
	var snapshot = Planner.restore(e.observation())
	check(snapshot.active_undead() == e.active_undead() and snapshot.undead_order == order,"simulation restores allied order")
	end_undead(e)
	check(e.phase == "human" and e.unit("pale_knight").hp == 12,"wounds not applied again at faction end")
	while e.phase == "human":
		e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	check(e.undead_order == order and e.active_hollow() == "fast","same order next round")
	check(e.units.filter(func(u): return u.team == "undead" and u.alive).all(func(u): return u.ap == u.max_ap),"AP restored")
	# Dead and stunned units skip automatically without a stranded turn.
	e = fixture()
	e.unit("pale_knight").stunned = true
	e.unit(order[2]).hp = 0
	e.die(e.unit(order[2]))
	e.execute({"actor":"fast","kind":"END_AUTO"})
	check(not e.can_act(e.unit("pale_knight")),"stunned unit cannot act")
	e.execute({"actor":"pale_knight","kind":"END_UNDEAD"})
	check(e.active_undead() != "pale_knight" and e.active_undead() != order[2],"dead/stunned skipped")
	# Skill cost and sequential UI selection.
	var c = Campaign.new()
	e = c.start_new(42)
	check(e.unit("pale_knight").speed == 5,"knight speed")
	check(e.definitions.bound_zombie.speed == 3 and e.definitions.bound_zombie.normal_cost == 4 and e.definitions.bound_zombie.special_cost == 4,"zombie costs and speed")
	e.execute({"actor":"pale_knight","kind":"END_UNDEAD"})
	var zombie_id: String = e.active_undead()
	var zombie: Dictionary = e.unit(zombie_id)
	zombie.position = [5,4]
	zombie.hp = 5
	var enemy: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
	for u in e.units:
		if u.team == "human": u.position = [15+e.units.find(u)%4,8]
	enemy.position = [5,5]
	enemy.hp = 20
	e.unit("pale_knight").position = [4,5]
	var allies: Array = e.units.filter(func(u): return u.team == "undead" and u.id != zombie_id and u.id != "pale_knight")
	allies[0].position = [6,5]
	check(e.validate({"actor":zombie_id,"kind":"GNAW","target":enemy.id}),"current zombie can gnaw with surrounding allies")
	e.execute({"actor":zombie_id,"kind":"GNAW","target":enemy.id})
	check(zombie.ap == 2 and zombie.hp == 9 and enemy.hp == 16,"gnaw costs four and heals")
	zombie.ap = 6
	e.execute({"actor":zombie_id,"kind":"SCRATCH","target":enemy.id})
	check(zombie.ap == 2 and enemy.hp == 12,"scratch costs four")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	check(scene.selected == "pale_knight","automatically select current player unit")
	check(scene.end_button.text.contains("当前单位"),"end button ends unit")
	var next_id: String = scene.engine.undead_order[1]
	scene.selected = next_id
	scene.refresh()
	check(scene.buttons[0].disabled and scene.buttons[1].disabled,"viewing later unit cannot act")
	scene.engine.execute({"actor":"pale_knight","kind":"END_UNDEAD"})
	scene.shown = scene.engine.observation()
	scene.refresh()
	check(scene.selected == next_id and scene.engine.can_act(scene.engine.unit(next_id)),"next unit auto selected")
	scene.queue_free()
	await process_frame
	print("Undead speed order: ",failures," failures")
	quit(1 if failures else 0)
