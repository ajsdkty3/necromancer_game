extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func fixture(seed_value := 42):
	var c := Campaign.new()
	preload("res://tests/fixtures/StartingBattle.gd").start(c,seed_value)
	c.roster.append({"id":"fast","type":"hollow_ambusher","hp":5,"max_hp":5})
	c.roster.append({"id":"bound","type":"bound_zombie","hp":10,"max_hp":10})
	c.state = "camp"
	return c.launch()

func _initialize():
	var e = fixture()
	var order: Array = e.undead_order.duplicate()
	assert(order.slice(0,3) == ["pale_lady","bound","fast"])
	assert(e.active_undead() == "pale_lady" and e.player_turn())
	assert(fixture(123).undead_order == order)
	assert(e.actions("bound").is_empty() and e.actions("fast").is_empty())
	assert(not e.validate({"actor":"bound","kind":"END_UNDEAD"}))
	e.unit("pale_lady").wounds = 3
	e.execute({"actor":"pale_lady","kind":"END_UNDEAD"})
	assert(e.active_undead() == "bound" and e.player_turn())
	assert(e.unit("pale_lady").hp == 7 and e.unit("pale_lady").wounds == 1)
	e.execute({"actor":"bound","kind":"END_UNDEAD"})
	assert(e.active_hollow() == "fast" and not e.player_turn())
	var snapshot = Planner.restore(e.observation())
	assert(snapshot.active_hollow() == "fast" and snapshot.undead_order == order)
	while e.active_hollow() != "":
		e.execute({"actor":e.active_hollow(),"kind":"END_AUTO"})
	assert(e.phase == "human" and e.unit("pale_lady").hp == 7)
	while e.phase == "human":
		e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	assert(e.undead_order == order and e.active_undead() == "pale_lady")
	assert(e.units.filter(func(u): return u.team == "undead" and u.alive).all(func(u): return u.ap == u.max_ap))
	e.unit("bound").stunned = true
	e.die(e.unit("fast"))
	e.execute({"actor":"pale_lady","kind":"END_UNDEAD"})
	assert(not e.can_act(e.unit("bound")))
	e.execute({"actor":"bound","kind":"END_UNDEAD"})
	assert(e.active_hollow() == order[3])
	print("Undead turn order: controlled units first, speed, wounds and skipping passed")
	quit()
