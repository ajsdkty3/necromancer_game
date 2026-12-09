extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
var checks := 0
var failures := 0

func check(value: bool, message: String):
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + message)

func fixture():
	var e = Rules.new(-1,true,0)
	e.obstacles = []
	e.unit("guard").position = [3,4]
	e.unit("hook_a").position = [5,4]
	e.unit("hook_b").position = [13,8]
	e.unit("shield").position = [14,8]
	return e

func count_events(events: Array, kind: String) -> int:
	return events.filter(func(event): return event.kind == kind).size()

func end_humans(e):
	var limit := 0
	while e.phase == "human" and e.winner == "" and limit < 5:
		e.execute({"kind":"END_UNIT","actor":e.human_order[e.human_index]})
		limit += 1

func _initialize():
	initial_and_paths()
	brace_steps()
	brace_opening()
	guard_and_corpses()
	advantages_and_status()
	turns_and_ai()
	print("Rules: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func initial_and_paths():
	var e = Rules.new(99,true,0)
	check(e.unit("guard").max_ap == 6,"independent AP configuration")
	check(e.units.size() == 4 and e.unit("guard").hp == 20,"deployment")
	check(e.unit("hook_a").hp == 20 and e.unit("hook_a").ap == 10,"hook stats")
	check(e.unit("shield").hp == 30 and e.unit("shield").ap == 10,"shield stats")
	check(e.human_order[2] == "shield","speed ordering")
	check(e.obstacles.has([6,2]) and e.blocked(Vector2i(6,2)),"JSON obstacle coordinates normalized and blocked")
	var same = Rules.new(99,true,0)
	check(e.human_order == same.human_order,"seed reproducibility")
	var orders: Dictionary = {}
	for seed_value in 20:
		var seeded = Rules.new(seed_value,true,0)
		orders[seeded.human_order[0]] = true
	check(orders.size() == 1,"position-based ties do not change across seeds")
	check(not Rules.adjacent4(Vector2i(0,0),Vector2i(1,1)),"no diagonal movement")
	check(Rules.adjacent8(Vector2i(0,0),Vector2i(1,1)),"eight-cell attack exception")
	e = fixture()
	e.unit("guard").ap = 1
	check(e.paths("guard").size() == 4,"one AP reaches four cells")
	check(not e.validate({"actor":"guard","kind":"MOVE","cell":[4,5]}),"no diagonal shortcut with one AP")
	e.obstacles = [[4,4]]
	check(not e.paths("guard").has(Vector2i(4,4)),"obstacle blocked")
	var hp_before: int = e.unit("guard").hp
	e.execute({"actor":"guard","kind":"MOVE","cell":[4,4]})
	check(e.unit("guard").ap == 1 and e.unit("guard").hp == hp_before,"invalid action has no cost")

func brace_steps():
	var e = fixture()
	e.unit("hook_a").braced = true
	var events: Array = e.execute({"actor":"guard","kind":"MOVE","cell":[4,4]})
	check(e.unit("guard").hp == 17 and e.unit("guard").ap == 5,"enter brace costs one and damage three")
	var damage_event: Dictionary = events.filter(func(x): return x.kind == "damage")[0]
	check(damage_event.state.units[0].position == [4,4],"entry damage at destination")
	events = e.execute({"actor":"guard","kind":"MOVE","cell":[4,5]})
	check(e.unit("guard").hp == 14 and count_events(events,"damage") == 1,"inside move only one hit per bracer")
	damage_event = events.filter(func(x): return x.kind == "damage")[0]
	check(damage_event.state.units[0].position == [4,4],"inside damage before leaving")
	e.execute({"actor":"guard","kind":"MOVE","cell":[3,5]})
	check(e.unit("guard").hp == 11 and e.unit("hook_a").ap == 10,"leaving triggers unlimited free brace")
	check(e.unit("hook_a").braced,"brace not consumed")
	e = fixture()
	e.unit("guard").position = [4,4]
	e.unit("guard").hp = 3
	e.unit("hook_a").braced = true
	e.execute({"actor":"guard","kind":"MOVE","cell":[2,4]})
	check(not e.unit("guard").alive and e.unit("guard").position == [4,4],"lethal leaving stays old cell")
	check(e.unit("guard").ap == 5,"only attempted step charged, no death refund")
	check(e.winner == "human","last undead defeat")
	e = fixture()
	e.unit("guard").hp = 3
	e.unit("hook_a").braced = true
	e.execute({"actor":"guard","kind":"MOVE","cell":[4,4]})
	check(e.unit("guard").position == [4,4] and e.unit("guard").ap == 5,"lethal entry pays step and dies at new cell")
	e = fixture()
	e.unit("guard").position = [4,4]
	e.unit("hook_b").position = [5,5]
	e.unit("hook_a").braced = true
	e.unit("hook_b").braced = true
	events = e.execute({"actor":"guard","kind":"MOVE","cell":[3,4]})
	check(count_events(events,"attack") == 2,"multiple bracers trigger in deployment order")
	check(e.unit("guard").hp == 12,"human adjacent ally damage bonus retained")
	# 没有控制区：未架镰的相邻敌人不会触发任何反击。
	e = fixture()
	e.unit("guard").position = [4,4]
	events = e.execute({"actor":"guard","kind":"MOVE","cell":[3,4]})
	check(count_events(events,"damage") == 0,"no old zone reactions")

func brace_opening():
	var e = fixture()
	e.phase = "human"
	e.human_order = ["hook_a","hook_b","shield"]
	var stance := {"actor":"hook_a","kind":"BRACE"}
	check(e.validate(stance),"brace can be activated without a target")
	var events: Array = e.execute(stance)
	check(e.unit("hook_a").ap == 0 and e.unit("hook_a").braced,"brace costs ten AP")
	check(count_events(events,"attack") == 0 and count_events(events,"damage") == 0,"activation is not an attack")
	e = fixture()
	e.phase = "human"
	e.human_order = ["hook_a","hook_b","shield"]
	e.unit("guard").position = [4,5]
	e.unit("shield").position = [5,5]
	check(e.bonus(e.unit("hook_a")) == 1,"human damage trait fixture")
	var attack := {"actor":"hook_a","kind":"BRACE","target":"guard"}
	check(e.validate(attack),"opening strike can target diagonal enemy")
	events = e.execute(attack)
	check(e.unit("guard").hp == 18,"opening strike includes kingdom trait")
	check(count_events(events,"damage") == 1,"activation causes exactly one opening hit")
	var opening: Dictionary = events.filter(func(x): return x.kind == "damage")[0]
	check(opening.base_damage == 1 and opening.message.contains("架镰先击"),"opening log and base damage explicit")
	check(not events.any(func(x): return x.message.contains("架镰移动触发")),"stationary target never triggers movement damage")
	e.phase = "undead"
	events = e.execute({"actor":"guard","kind":"MOVE","cell":[3,5]})
	check(e.unit("guard").hp == 14,"movement triggers base three plus one human trait")
	var triggered: Dictionary = events.filter(func(x): return x.kind == "damage")[0]
	check(triggered.base_damage == 3 and triggered.message.contains("架镰移动触发"),"movement log distinct from opening")
	check(e.unit("hook_a").ap == 0 and e.unit("hook_a").braced,"trigger remains free and repeatable")
	e = fixture()
	e.phase = "human"
	e.human_order = ["hook_a","hook_b","shield"]
	e.unit("hook_a").ap = 9
	check(not e.validate(stance),"nine AP insufficient")
	e.unit("hook_a").ap = 10
	e.unit("guard").position = [4,4]
	e.unit("guard").hp = 1
	e.execute(stance)
	check(e.unit("guard").hp == 1 and e.winner == "","activation cannot kill even one HP adjacent enemy")
	e.unit("hook_a").braced = false
	e.unit("hook_a").ap = 10
	events = e.execute(attack)
	check(e.winner == "human" and e.unit("hook_a").ap == 0,"opening hit can finish battle and costs ten")
	check(count_events(events,"stance") == 0,"terminal opening stops subsequent stance event")
	check(e.definitions.hook.normal_name == "架镰","correct display name")

func guard_and_corpses():
	var e = fixture()
	e.unit("guard").position = [4,4]
	e.unit("shield").position = [5,5]
	e.unit("shield").protecting = true
	e.hit(e.unit("guard"),e.unit("hook_a"),10,"test")
	check(e.unit("hook_a").hp == 20 and e.unit("shield").hp == 20,"guard transfers full damage")
	e.hit(e.unit("guard"),e.unit("shield"),20,"test")
	check(not e.unit("shield").alive and e.unit("shield_corpse").hp == 10,"human death produces ten HP corpse")
	check(e.blocked(Vector2i(5,5)),"corpse blocks movement")
	check(e.protector(e.unit("shield_corpse")).is_empty(),"corpse cannot be guarded")
	e.hit(e.unit("guard"),e.unit("shield_corpse"),10,"test")
	check(e.occupant(Vector2i(5,5)).is_empty(),"corpse destruction frees cell")
	check(e.unit("shield_corpse_corpse").is_empty(),"no corpse recursion")
	e = fixture()
	e.unit("guard").position = [4,4]
	e.unit("shield").position = [5,5]
	e.unit("shield").protecting = true
	e.unit("guard").ap = 8
	e.unit("shield").hp = 10
	var events: Array = e.execute({"actor":"guard","kind":"SWEEP"})
	check(e.unit("guard").ap == 0 and count_events(events,"damage") == 2,"sweep pays 8 AP and both AoE hits resolve")
	check(e.unit("hook_a").hp == 20 and not e.unit("shield").alive,"shield takes its own and transferred AoE hit")
	check(e.unit("shield_corpse").hp == 10,"new corpse not hit again by same sweep")
	check(e.winner == "","corpses do not end fight while humans live")
	e = fixture()
	e.phase = "human"
	e.human_index = 2
	e.unit("shield").protecting = true
	e.execute({"actor":"shield","kind":"MOVE","cell":[14,7]})
	check(not e.unit("shield").protecting and e.unit("shield").ap == 9,"moving clears shield stance")

func advantages_and_status():
	var e = fixture()
	check(e.special_targets("guard").is_empty(),"lone guard has no advantage")
	e.unit("guard").position = [4,4]
	e.unit("hook_a").position = [5,4]
	e.unit("hook_b").position = [4,5]
	e.phase = "human"
	e.human_order = ["hook_a","hook_b","shield"]
	e.human_index = 0
	check(e.special_targets("hook_a").is_empty(),"two orthogonal allies no longer unlock surround")
	e.unit("shield").position = [3,3]
	check(e.special_targets("hook_a").is_empty(),"third diagonal ally does not count")
	e.unit("shield").position = [3,4]
	check(e.special_targets("hook_a").has("guard"),"three orthogonal allies unlock surround, including attacker")
	e.execute({"actor":"hook_a","kind":"DISARM","target":"guard"})
	check(e.unit("guard").hp == 17 and e.unit("guard").disarmed,"disarm hit and status")
	end_humans(e)
	check(e.unit("guard").disarmed,"disarm persists through next own phase")
	check(not e.paths("guard").is_empty(),"disarmed can move")
	check(e.actions("guard").all(func(a): return a.kind == "MOVE"),"disarmed cannot attack")
	e.execute({"kind":"END_TURN"})
	check(not e.unit("guard").disarmed,"disarm ends after skipped attacking phase")
	e = fixture()
	e.unit("guard").position = [4,4]
	e.unit("shield").position = [4,5]
	e.unit("hook_b").position = [3,4]
	e.phase = "human"
	e.human_order = ["hook_a","hook_b","shield"]
	e.human_index = 2
	e.execute({"actor":"shield","kind":"BASH","target":"guard"})
	check(e.unit("guard").stunned,"shield bash applies stun")
	end_humans(e)
	check(e.actions("guard").is_empty(),"stunned unit cannot act next phase")
	e.execute({"kind":"END_TURN"})
	check(not e.unit("guard").stunned,"stun clears after own phase")
	e = fixture()
	e.unit("guard").position = [4,4]
	e.unit("hook_b").position = [4,5]
	e.unit("hook_b").corpse = true
	e.unit("shield").position = [3,4]
	e.phase = "human"
	e.human_order = ["hook_a","hook_b","shield"]
	check(e.special_targets("hook_a").is_empty(),"corpse does not count toward surround")

func turns_and_ai():
	var e = Rules.new(-1,true,0)
	var order: Array = e.human_order.duplicate()
	e.unit("guard").ap = 1
	e.execute({"kind":"END_TURN"})
	end_humans(e)
	check(e.unit("guard").ap == 6 and e.round_number == 2,"AP resets to the unit maximum")
	check(e.human_order == order,"tie order remains fixed")
	# 集成模拟：AI 只能提交合法动作，必须在有限步内交还回合。
	e = Rules.new(77,true,0)
	for turn in 3:
		if e.winner != "": break
		e.execute({"kind":"END_TURN"})
		var calls := 0
		while e.phase == "human" and e.winner == "" and calls < 80:
			var id: String = e.human_order[e.human_index]
			var a: Dictionary = Policy.choose_action(e.observation(),e.actions(id))
			check(e.validate(a),"AI emits legal action")
			e.execute(a)
			calls += 1
		check(calls < 80 and e.phase == "undead","AI terminates phase")
	check(e.unit("shield").protecting,"shield ends with protection active")
	check(Policy.distance(Rules.cell(e.unit("hook_a").position),Rules.cell(e.unit("guard").position)) < 8,"team advances instead of repeatedly bracing far away")
	var state_text := JSON.stringify(e.observation())
	check(JSON.parse_string(state_text) is Dictionary,"observation JSON serialization")
	var replay = Rules.new(int(e.observation().rng_seed),true,0)
	for action in JSON.parse_string(JSON.stringify(e.history)): replay.execute(action)
	check(JSON.stringify(replay.observation()) == state_text,"seed and action history replay")
