extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Game = preload("res://scripts/Battle.gd")
func _initialize():
	var e = Rules.new(42,true,1,{"name":"AI movement","width":14,"height":10,"obstacles":[],"units":[
		{"id":"mage","type":"pale_lady","team":"undead","position":[2,3]},
		{"id":"dog","type":"dog","faction":"bandit","team":"human","position":[7,3]}]})
	e.phase = "human"
	e.human_order = ["dog"]
	e.human_index = 0
	var game = Game.new()
	var plan := Game.compute_ai(e.observation(),false)
	assert(plan.steps.size() >= 5)
	var moves := 0
	var events: Array = []
	for step in plan.steps:
		assert(step.key == JSON.stringify(e.observation()))
		assert(e.validate(step.action))
		if step.action.kind != "MOVE":
			assert(step.action.kind == "BITE")
			break
		moves += 1
		events.append_array(e.execute(step.action))
	assert(moves == 4 and e.unit("dog").ap == 3)
	var first := -1
	for i in events.size():
		if events[i].kind == "move":
			first = i
			break
	assert(first >= 0)
	var segment := game.walk_segment(events,first)
	assert(segment.path.size() == 5)
	assert(segment.path.front() == Vector2i(7,3) and segment.path.back() == Vector2i(3,3))
	assert(e.unit("mage").hp == e.unit("mage").max_hp)
	game.free()
	print("PASS AI walking batch: per-step decisions and validation, one transport, AP unchanged, attack stays separate")
	quit()
