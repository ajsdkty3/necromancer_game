extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Clearing = preload("res://scripts/CorpseClearing.gd")
const Human = preload("res://scripts/HumanPolicy.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func fixture(kind := "raider"):
	var entries := [
		{"id":"player","type":"pale_knight","team":"undead","position":[0,1]},
		{"id":"enemy","type":kind,"team":"human","faction":"bandit","position":[4,1]},
		{"id":"dead","type":"scavenger","team":"human","faction":"bandit","position":[2,1]},
		{"id":"reserve","type":"scavenger","team":"human","faction":"bandit","position":[5,1]}]
	for entry in entries: entry["name"] = entry.id
	var rocks: Array = []
	for x in 6:
		rocks.append([x,0])
		rocks.append([x,2])
	var e = Rules.new(42,true,1,{"name":"test","width":6,"height":3,"seed":42,"domination":15,"cap":15,"regen":15,"obstacles":rocks,"units":entries})
	e.die(e.unit("dead"))
	e.phase = "human"
	e.human_order = ["enemy"]
	e.human_index = 0
	return e
func _initialize(): call_deferred("run")
func run():
	var e = fixture()
	var a: Dictionary = Human.choose_action(e.observation(),e.actions("enemy"))
	assert(a.kind == "MOVE" and a.cell == [3,1])
	e.execute(a)
	a = Human.choose_action(e.observation(),e.actions("enemy"))
	assert(a.kind == "CHOP" and a.target == "dead_corpse")
	e.execute(a)
	assert(e.unit("dead_corpse").hp < 10)
	for kind in ["dog","butcher","executioner"]:
		e = fixture(kind)
		e.unit("enemy").position = [3,1]
		a = Human.choose_action(e.observation(),e.actions("enemy"))
		assert(a.get("target","") == "dead_corpse","blocked bandit uses an attack to clear corpse: "+kind)
		e.execute(a)
		assert(e.unit("dead_corpse").hp < 10)
	# The guard's default sweep costs 8 AP, but its affordable cleave can clear.
	e = fixture("revenant")
	e.unit("enemy").position = [3,1]
	a = Clearing.choose(e,"enemy")
	assert(a.kind == "CLEAVE" and a.target == "dead_corpse")
	# A route around the corpse exists beyond this turn's AP: do not clear.
	e = fixture()
	e.obstacles.clear()
	e.unit("enemy").ap = 1
	assert(Clearing.choose(e,"enemy").is_empty())
	# A long detour exists but costs more than opening the direct route.
	e = fixture()
	e.height = 4
	e.unit("enemy").position = [3,1]
	e.obstacles.erase([0,2])
	e.obstacles.erase([5,2])
	a = Clearing.choose(e,"enemy")
	assert(a.kind == "CHOP" and a.target == "dead_corpse")
	e = fixture()
	var body: Dictionary = e.unit("dead_corpse")
	for expected in [8,6,4,2,0]:
		e.phase = "human"
		e.human_index = e.human_order.size()
		e.skip_dead()
		assert(body.hp == expected and body.alive == (expected > 0))
	assert(not e.blocked(Vector2i(2,1)))
	# A ranged shot is intercepted by the corpse.
	e = fixture("ambusher")
	a = Clearing.choose(e,"enemy")
	assert(a.kind == "SHOOT" and a.target == "dead_corpse")
	# With no corpse, an obstacle barrier is not a reason to attack anything.
	e.die(e.unit("dead_corpse"))
	e.obstacles.append([2,1])
	assert(Clearing.choose(e,"enemy").is_empty())
	# Unrelated corpses cannot make an impassable obstacle wall clearable.
	e = fixture()
	e.obstacles.append([1,1])
	assert(Clearing.choose(e,"enemy").is_empty())
	check_weakest_order_blocker()
	print("Corpse clearing: melee approach/attack, ranged interception, detours and obstacles passed")
	quit()

func check_weakest_order_blocker():
	for order in ["ORDER_ATTACK","ORDER_DEFEND"]:
		var e = Rules.new(42,true,1,{"width":8,"height":8,"obstacles":[[0,1],[1,0]],"units":[
			{"id":"servant","type":"hollow_zombie","team":"undead","autonomous":true,"position":[1,1]},
			{"id":"horizontal","type":"scavenger","team":"human","position":[2,1]},
			{"id":"vertical","type":"scavenger","team":"human","position":[1,2]},
			{"id":"reserve","type":"brute","team":"human","position":[7,7]}
		]})
		e.die(e.unit("horizontal"))
		e.die(e.unit("vertical"))
		e.unit("vertical_corpse").hp = 2
		e.unit("vertical_corpse").team = "undead"
		e.hollow_command = {"kind":order,"cell":[5,5]}
		var servant: Dictionary = e.unit("servant")
		var end := {"actor":"servant","kind":"END_AUTO"}
		var action: Dictionary = Hollow.follow_command(e,servant,end)
		assert(action.get("target") == "vertical_corpse" and e.validate(action),str([order,action]))
		e.execute(action)
		assert(not e.unit("vertical_corpse").alive and e.unit("horizontal_corpse").alive)
		action = Hollow.follow_command(e,servant,end)
		assert(action.kind == "MOVE" and action.cell == [1,2],str([order,action]))
