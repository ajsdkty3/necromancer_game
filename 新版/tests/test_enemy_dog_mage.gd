extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Human = preload("res://scripts/HumanPolicy.gd")

func fixture():
	var e = Rules.new(42,true,1,{"name":"恶犬追击法师","width":10,"height":8,"seed":42,"obstacles":[[5,3]],"units":[
		{"id":"mage","type":"pale_lady","team":"undead","position":[2,3]},
		{"id":"decoy","type":"hollow_zombie","team":"undead","position":[7,4]},
		{"id":"dog","type":"dog","faction":"bandit","team":"human","position":[7,3]},
		{"id":"friend1","type":"scavenger","faction":"bandit","team":"human","position":[8,4]},
		{"id":"friend2","type":"scavenger","faction":"bandit","team":"human","position":[7,5]}]})
	e.phase = "human"
	e.human_order = ["dog","friend1","friend2"]
	e.human_index = 0
	return e

func choose(e):
	return Human.plan_snapshot(e.observation()).steps[0].action

func _initialize():
	var e = fixture()
	e.obstacles.clear()
	var seen := {}
	var bites := 0
	for step in 10:
		if e.unit("dog").ap < 2: e.unit("dog").ap = 7
		var action: Dictionary = choose(e)
		assert(e.validate(action))
		if action.kind == "BITE":
			assert(action.target == "mage")
			bites += 1
		else:
			assert(action.kind == "MOVE")
			var key := str(action.cell)
			assert(not seen.has(key), "dog must not circle while pursuing a stationary mage")
			seen[key] = true
		e.execute(action)
		if bites == 2: break
	assert(bites == 2)
	# Adjacent mage is always attacked despite the surrounded decoy.
	e = fixture()
	e.unit("dog").position = [3,3]
	assert(choose(e).target == "mage")
	e.unit("dog").ap = 2
	assert(choose(e).kind == "BITE")
	e.unit("dog").ap = 1
	assert(choose(e).kind == "END_UNIT")
	# A blocked mage does not cause endless repositioning.
	e = fixture()
	for p in [[1,3],[3,3],[2,2],[2,4]]: e.obstacles.append(p)
	var action: Dictionary = choose(e)
	assert(action.kind == "BITE" and action.target == "decoy")
	# Distant mage: attack an adjacent alternative rather than chase across the board.
	e = fixture()
	assert(choose(e).target == "decoy")
	# Unreachable mage, non-adjacent alternative: advance towards the alternative.
	e = fixture()
	for p in [[1,3],[3,3],[2,2],[2,4]]: e.obstacles.append(p)
	e.unit("decoy").position = [7,6]
	var alternative: Dictionary = choose(e)
	assert(alternative.kind == "MOVE" and alternative.dog_target == "decoy")
	for kind in ["dog","hollow_dog","bound_dog"]:
		assert(e.definitions[kind].ap == 7 and e.definitions[kind].normal_cost == 2)
	print("PASS enemy dogs: mage priority over surround, shortest detour, repeated bites, insufficient AP, blocked route")
	quit()
