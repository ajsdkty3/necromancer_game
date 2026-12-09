extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Human = preload("res://scripts/HumanPolicy.gd")
var failures := 0
func check(ok: bool,label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func fixture(kind: String):
	return Rules.new(42,true,1,{"name":"test","width":16,"height":12,"seed":42,"obstacles":[],"units":[
		{"id":"ranged","name":"ranged","type":kind,"team":"human","faction":"bandit","position":[7,5]},
		{"id":"player","name":"player","type":"pale_knight","team":"undead","position":[6,5]}]})
func _initialize(): call_deferred("run")
func run():
	for kind in ["ambusher","vagrant","headhunter"]:
		var e = fixture(kind)
		e.phase = "human"
		e.unit("player").hp = 100
		e.unit("player").max_hp = 100
		for round_index in 3:
			e.phase = "human"
			e.human_index = 0
			e.begin_phase("human")
			var start: Array = e.unit("ranged").position.duplicate()
			var hp: int = e.unit("player").hp
			var steps := 0
			var shots := 0
			var calls := 0
			while e.phase == "human" and e.winner == "" and calls < 10:
				var a: Dictionary = Human.choose_action(e.observation(),e.actions("ranged"))
				check(e.validate(a),"legal ranged action")
				for event in e.execute(a):
					if event.kind == "move" and event.actor == "ranged": steps += 1
					if event.kind == "attack" and event.actor == "ranged": shots += 1
				calls += 1
			check(calls < 10 and shots >= 1 and e.unit("player").hp < hp,kind+" retreats AND fires")
			check(steps <= 2,kind+" limited reposition")
			check(not Rules.adjacent4(Rules.cell(e.unit("ranged").position),Rules.cell(e.unit("player").position)),kind+" leaves melee before firing")
			# Reproduce a pursuer closing to adjacency on the following round.
			var p: Vector2i = Rules.cell(e.unit("ranged").position)
			e.unit("player").position = [p.x-1,p.y]
		# At two cells with a clear firing lane, stay in place.
		e = fixture(kind)
		e.phase = "human"
		e.unit("player").position = [5,5]
		var plan: Dictionary = Planner.new().plan(e.observation())
		check(plan.actions.all(func(a): return a.kind != "MOVE"),kind+" holds two-cell firing position")
		# A diagonal adjacent tile is already a valid firing angle, not four-way melee.
		e = fixture(kind)
		e.phase = "human"
		e.unit("player").position = [6,4]
		plan = Planner.new().plan(e.observation())
		check(plan.actions.all(func(a): return a.kind != "MOVE"),kind+" diagonal angle stays put")
		# No AP for a shot: do not spend the remainder running away.
		e.unit("player").position = [6,5]
		e.unit("ranged").ap = 1
		plan = Planner.new().plan(e.observation())
		check(plan.actions.all(func(a): return a.kind != "MOVE"),kind+" no pointless fleeing without attack AP")
		# If no reposition can retain attack AP, fire from the current tile.
		e.unit("player").position = [6,5]
		e.unit("ranged").ap = int(e.definitions[kind].normal_cost)
		plan = Planner.new().plan(e.observation())
		check(plan.actions[0].kind == e.definitions[kind].normal,kind+" does not sacrifice affordable shot")
		# Two melee allies must not entice a shooter to stay as the third
		# surrounding unit for the team's positional bonus.
		e = Rules.new(42,true,1,{"name":"ranged support","width":16,"height":12,"seed":42,"obstacles":[],"units":[
			{"id":"ranged","name":"ranged","type":kind,"team":"human","faction":"bandit","position":[7,5]},
			{"id":"melee_a","name":"melee","type":"raider","team":"human","faction":"bandit","position":[5,5]},
			{"id":"melee_b","name":"melee","type":"raider","team":"human","faction":"bandit","position":[6,4]},
			{"id":"player","name":"player","type":"pale_knight","team":"undead","position":[6,5]}]})
		e.phase = "human"
		e.human_order = ["ranged"]
		e.human_index = 0
		e.unit("player").hp = 100
		e.unit("player").max_hp = 100
		plan = Planner.new().plan(e.observation())
		check(plan.actions[0].kind == "MOVE",kind+" disengages instead of completing surround")
		for a in plan.actions: e.execute(a)
		check(e.unit("player").hp < 100,kind+" still fires with melee allies nearby")
		check(not Rules.adjacent4(Rules.cell(e.unit("ranged").position),Rules.cell(e.unit("player").position)),kind+" ranged support stays out of melee")
	print("Ranged retreat: ",failures," failures")
	quit(1 if failures else 0)
