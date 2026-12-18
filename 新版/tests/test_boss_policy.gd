extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
const Boss = preload("res://scripts/BossPolicy.gd")
func _initialize(): call_deferred("run")
func setup(entries: Array):
	var e = Rules.new(42,true,1,{"width":20,"height":15,"obstacles":[],"units":entries})
	e.begin_humans()
	return e
func entry(id: String, type: String, team: String, p: Array) -> Dictionary:
	return {"id":id,"type":type,"team":team,"position":p}
func active(e, id: String):
	e.human_index = e.human_order.find(id)
func run():
	var e = setup([entry("boss","gor","human",[10,7]),entry("u","bound_zombie","undead",[9,7])])
	var a: Dictionary = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "SHACKLE")
	assert(e.validate(a))
	e.unit("u").position = [6,7]
	a = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "BLOOD_HOOK")
	e.unit("boss").ap = 2
	assert(Boss.choose(e,e.unit("boss")).kind == "END_UNIT")
	e.unit("boss").ap = 8
	e.unit("u").position = [1,7]
	a = Boss.choose(e,e.unit("boss"))
	assert(a.kind == "MOVE" and a.cell == [9,7])
	e.obstacles = [[9,7]]
	a = Boss.choose(e,e.unit("boss"))
	assert(a.kind == "MOVE" and e.validate(a))
	e = setup([entry("boss","gor","human",[10,7]),entry("g","brute","human",[11,6]),entry("u","bound_zombie","undead",[3,7])])
	active(e,"g")
	assert(Boss.choose(e,e.unit("g")).is_empty())
	a = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "MOVE" and e.validate(a))
	# 友军/尸体遮住射线时不会穿过它们出手。
	e = setup([entry("boss","gor","human",[10,7]),entry("r","ambusher","human",[10,4]),entry("block","brute","human",[9,4]),entry("u","bound_zombie","undead",[7,4])])
	active(e,"r")
	a = Boss.choose(e,e.unit("r"))
	assert(a.kind != "SHOOT" and e.validate(a))
	e.unit("block").corpse = true
	a = Boss.choose(e,e.unit("r"))
	assert(a.kind != "SHOOT" and e.validate(a))
	e.unit("boss").alive = false
	assert(Boss.choose(e,e.unit("r")).is_empty())
	e = setup([entry("boss","gor","human",[10,7]),entry("r","ambusher","human",[10,4]),entry("u","bound_zombie","undead",[9,4])])
	active(e,"r")
	for i in 3:
		a = Policy.plan_snapshot(e.observation()).actions[0]
		assert(e.validate(a))
		if a.kind == "SHOOT": break
		assert(a.kind == "MOVE")
		e.execute(a)
	assert(a.kind == "SHOOT", "Ranged unit must reposition briefly then shoot")
	# Five-cell range, farthest clear target first, then use the remaining AP to prepare.
	e = setup([entry("boss","gor","human",[10,7]),entry("near","bound_zombie","undead",[8,7]),entry("far","bound_zombie","undead",[10,3]),entry("outside","bound_zombie","undead",[16,7])])
	assert(not e.validate({"actor":"boss","kind":"BLOOD_HOOK","target":"outside"}))
	assert(e.definitions.hollow_gor.ranged_range == 5)
	a = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "BLOOD_HOOK" and a.target == "far")
	e.execute(a)
	assert(e.unit("boss").ap == 2)
	a = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "MOVE" and e.validate(a),"Hook must be followed by preparation movement")
	e.execute(a)
	assert(e.unit("boss").ap == 1)
	# Adjacent at turn opening: root instead of taking the farther hook.
	e = setup([entry("boss","gor","human",[10,7]),entry("near","bound_zombie","undead",[9,7]),entry("far","bound_zombie","undead",[10,3])])
	a = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "SHACKLE" and a.target == "near")
	e.execute(a)
	a = Policy.plan_snapshot(e.observation()).actions[0]
	assert(a.kind == "MOVE" and e.validate(a),"Root must be followed by preparation movement")
	# 一轮完整Boss阵容集成：每次动作合法，不因阵型来回走导致死循环。
	e = Rules.new(-1,true,7)
	e.begin_humans()
	var count := 0
	var begun := Time.get_ticks_msec()
	while e.phase == "human" and e.winner == "" and count < 150:
		a = Policy.plan_snapshot(e.observation()).actions[0]
		assert(e.validate(a))
		e.execute(a)
		count += 1
	assert(count < 150)
	print("PASS boss shackle/hook, central advance, independent melee, ranged reposition/fire; opening turn ",count," actions in ",Time.get_ticks_msec()-begun,"ms")
	quit()
