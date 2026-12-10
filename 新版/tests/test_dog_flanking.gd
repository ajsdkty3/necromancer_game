extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Dogs = preload("res://scripts/DogPolicy.gd")
const Human = preload("res://scripts/HumanPolicy.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize(): call_deferred("run")
func run():
	for undead in [false,true]:
		var team := "undead" if undead else "human"
		var enemy_team := "human" if undead else "undead"
		var e = Rules.new(42,true,1,{"width":12,"height":9,"obstacles":[],"units":[
			{"id":"dog","type":"hollow_dog" if undead else "dog","team":team,"faction":"bandit","autonomous":undead,"position":[3,4]},
			{"id":"front","type":"bound_zombie" if not undead else "raider","team":enemy_team,"position":[4,4]},
			{"id":"rear","type":"bound_ambusher" if not undead else "ambusher","team":enemy_team,"position":[6,4]}]})
		e.phase = team
		if undead:
			e.undead_order = ["dog"]
			e.undead_base_order = ["dog"]
			e.undead_index = 0
		else:
			e.human_order = ["dog"]
			e.human_index = 0
		var attack := false
		for step in 10:
			var a: Dictionary = Hollow.choose_action(e) if undead else Human.choose_action(e.observation(),e.actions("dog"))
			if not e.validate(a):
				printerr(str([undead,a,e.active_undead(),e.active_hollow(),e.unit("dog")]))
				quit(1)
				return
			if step == 0:
				assert(a.kind == "MOVE" and a.cell[1] != 4,"dog bypasses adjacent frontliner")
			if a.kind == "BITE":
				assert(a.target == "rear","rear target priority for both factions")
				attack = true
				break
			e.execute(a)
			assert(e.unit("dog").get("dog_target","") == "rear")
		assert(attack,"flanking must lead to an attack, not endless movement")
		e.unit("dog").ap = 9
		e.unit("front").position = [10,4] # A newly deeper target must not distract it.
		var persistent: Dictionary = Dogs.choose(e,e.unit("dog"))
		assert(persistent.kind == "BITE" and persistent.target == "rear")
	var first = Rules.new(42,true,1)
	var second = Rules.new(42,true,2)
	var allies: Array = first.units.filter(func(u): return u.team == "undead")
	for u in allies:
		assert(second.unit(u.id).type == u.type and second.unit(u.id).position == u.position)
		if str(u.type).begins_with("hollow_"): assert(u.position[1] not in [4,5])
	for pair in [["executioner",2],["dog",8],["butcher",6]]:
		assert(second.units.filter(func(u): return u.team == "human" and u.type == pair[0]).size() == pair[1])
	print("Dog flanking: both factions, rear priority, attack completion and test deployment passed")
	quit()
