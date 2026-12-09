extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
var checks := 0
var failures := 0

func check(condition: bool, message: String):
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func fixture():
	var e = Rules.new(42,true,0)
	e.obstacles = []
	e.unit("guard").position = [4,4]
	e.unit("hook_a").position = [5,4]
	e.unit("hook_b").position = [4,5]
	e.unit("shield").position = [3,3]
	e.execute({"kind":"END_TURN"})
	e.human_order = ["hook_a","hook_b","shield"]
	return e

func play_humans(e) -> Array:
	var played: Array = []
	while e.phase == "human" and e.winner == "" and played.size() < 45:
		var id: String = e.human_order[e.human_index]
		var a := Policy.choose_action(e.observation(), e.actions(id))
		check(e.validate(a),"planned action remains legal")
		e.execute(a)
		played.append(a)
	check(played.size() < 45,"bounded turn, no movement oscillation")
	return played

func _initialize():
	var e = fixture()
	var before := JSON.stringify(e.observation())
	var planner = Planner.new()
	var start := Time.get_ticks_msec()
	var result: Dictionary = planner.plan(e.observation())
	print("Plan time ms: ",Time.get_ticks_msec()-start," simulations: ",planner.explored)
	check(JSON.stringify(e.observation()) == before,"planning leaves live state untouched")
	check(e.history.size() == 1,"planning leaves action history untouched")
	var simulated = Planner.restore(e.observation())
	for a in result.actions:
		check(e.validate(a) and simulated.validate(a),"plan obeys fixed turn order")
		e.execute(a)
		simulated.execute(a)
	check(JSON.stringify(e.observation()) == JSON.stringify(simulated.observation()),"simulation and execution match")
	check(result.actions.all(func(a): return a.actor == "hook_a"),"detailed plan only covers current unit")
	var whole_turn: Array = result.actions + play_humans(e)
	print("Surround plan: ",JSON.stringify(whole_turn))
	check(whole_turn.any(func(a): return a.kind == "BASH"),"team creates surround and shield uses advantage")
	check(e.unit("guard").stunned or e.winner == "human","surround delivers actual control")
	check(e.units.filter(func(u): return u.team == "human" and u.alive and not u.corpse).size() == 3,"cooperation keeps humans alive")
	# 最后一名盾兵独立补第三面：必须移动后仍能使用5AP盾击。
	e = fixture()
	e.human_index = 2
	var actions := play_humans(e)
	print("Shield finish: ",JSON.stringify(actions))
	check(actions.any(func(a): return a.kind == "MOVE") and actions.any(func(a): return a.kind == "BASH"),"shield completes third side and attacks")
	# AP不足以补位+控制时，不把站进横扫当成成功的优势动作。
	e = fixture()
	e.human_index = 2
	e.unit("shield").ap = 5
	actions = play_humans(e)
	print("Low AP: ",JSON.stringify(actions))
	check(not actions.any(func(a): return a.kind == "BASH"),"cannot invent AP for move plus bash")
	# 只评价当前局势；玩家剩余资源不会引入下一回合反击推演。
	e = fixture()
	e.phase = "undead"
	e.unit("shield").position = [5,5]
	e.unit("shield").protecting = true
	var current_score: float = planner.evaluate(e)
	var changed = Planner.fork(e)
	changed.domination = 0
	check(planner.evaluate(changed) == current_score,"does not predict player's next-turn AP spending")
	# 计划缓存保留意图；外部状态变化必须重规划。
	e = fixture()
	Policy.cached_steps.clear()
	var action := Policy.choose_action(e.observation(), e.actions("hook_a"))
	var serial: int = Policy.plan_serial
	e.execute(action)
	var id: String = e.human_order[e.human_index]
	var next_action := Policy.choose_action(e.observation(),e.actions(id))
	check(Policy.plan_serial == serial,"matching state continues committed team plan")
	e.execute(next_action)
	e.unit("shield").stunned = true
	id = e.human_order[e.human_index]
	Policy.choose_action(e.observation(),e.actions(id))
	check(Policy.plan_serial > serial,"changed state invalidates plan")
	# 尸体挡住预定包围格，模型不得穿越或占据。
	e = fixture()
	var corpse: Dictionary = e.unit("hook_a").duplicate(true)
	corpse.merge({"id":"obstruction","corpse":true,"team":"neutral","position":[3,4],"hp":10,"max_hp":10},true)
	e.units.append(corpse)
	actions = play_humans(e)
	check(not actions.any(func(a): return a.kind == "MOVE" and a.cell == [3,4]),"corpse blocks planned slot")
	print("Tactical AI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
