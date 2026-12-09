extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Human = preload("res://scripts/HumanPolicy.gd")
const Targets = preload("res://scripts/SurroundTargets.gd")

func _initialize(): call_deferred("run")
func run():
	for kind in ["butcher","dog","raider"]:
		var e = Rules.new(42,true,1,{"width":14,"height":10,"obstacles":[],"units":[
			{"id":"actor","type":kind,"team":"human","faction":"bandit","position":[7,5]},
			{"id":"a","type":"raider","team":"human","faction":"bandit","position":[4,5]},
			{"id":"b","type":"raider","team":"human","faction":"bandit","position":[5,4]},
			{"id":"c","type":"raider","team":"human","faction":"bandit","position":[5,6]},
			{"id":"full","type":"bound_ambusher","team":"undead","position":[5,5]},
			{"id":"open","type":"bound_zombie","team":"undead","position":[9,5]}]})
		e.phase = "human"
		e.human_order = ["actor"]
		e.human_index = 0
		assert(Targets.filled(e,e.unit("actor"),e.unit("full")))
		assert(not Targets.filled(e,e.unit("a"),e.unit("full")),"existing surround participants stay")
		var action: Dictionary = Human.choose_action(e.observation(),e.actions("actor"))
		assert(action.kind == "MOVE" and action.cell != [6,5],"reinforcements do not occupy fourth surround slot")
		if kind == "dog":
			var attacked := false
			for step in 9:
				if action.kind == "BITE":
					assert(action.target == "open","flanking dog switches to unfilled target")
					attacked = true
					break
				e.execute(action)
				action = Human.choose_action(e.observation(),e.actions("actor"))
			assert(attacked)
		else:
			assert(action.cell[0] > 7,"melee advances to unfilled target")
		e.unit("open").alive = false
		assert(Targets.available(e,e.unit("actor")).size() == 1,"last target remains attackable")
	print("Surround distribution: three slots, alternate targets, existing attackers and last target passed")
	quit()
