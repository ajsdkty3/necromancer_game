extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func _initialize():
	var e = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	assert(e.player_turn() and e.active_undead() == "guard")
	e.execute({"actor":"guard","kind":"END_UNDEAD"})
	assert(e.active_hollow() == "hollow_hook")
	assert(e.unit("hollow_hook").ap == 10)
	assert(not e.validate({"kind":"END_TURN"}))
	assert(e.actions("guard").is_empty())
	var steps := 0
	while e.active_hollow() != "" and steps < 40:
		var a: Dictionary = Hollow.choose_action(e)
		assert(e.validate(a))
		e.execute(a)
		steps += 1
	assert(steps < 40 and e.phase == "human")
	assert(e.domination == 0, "automatic movement must not spend domination")
	assert(e.unit("hollow_hook").ap < 10)
	assert(e.unit("hollow_hook").position != [3,6])
	assert(e.actions("hollow_hook").is_empty())
	assert(e.actions("guard").is_empty())
	e.execute({"kind":"END_TURN"})
	while e.phase == "human": e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	assert(e.player_turn() and e.active_undead() == "guard")
	e.execute({"actor":"guard","kind":"END_UNDEAD"})
	assert(e.active_hollow() == "hollow_hook")
	assert(e.unit("hollow_hook").ap == 10, "AP resets each undead turn")
	e.obstacles.clear()
	e.unit("hollow_hook").position = [5,5]
	e.unit("raider_0").position = [6,5]
	e.domination = 0
	var cast := {"actor":"hollow_hook","kind":"BRACE","target":"raider_0"}
	assert(e.validate(cast), "zero domination does not prevent AP skill")
	e.execute(cast)
	assert(e.unit("hollow_hook").ap == 0 and e.domination == 0)
	assert(e.paths("hollow_hook").is_empty())
	assert(not e.validate(cast))
	e.unit("hollow_hook").stunned = true
	e.execute(Hollow.choose_action(e))
	assert(e.phase == "human")
	e.unit("hollow_hook").auto_done = false
	e.unit("hollow_hook").alive = false
	assert(e.phase == "human")
	print("Hollow: automatic first, player lock, round reset, stun and death passed")
	quit()
