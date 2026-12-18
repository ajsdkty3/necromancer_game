extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func fixture(archetype: String, target: Array):
	return Rules.new(42,true,1,{"name":"test","width":18,"height":12,"seed":42,"domination":20,"cap":20,"regen":10,"obstacles":[],"units":[
		{"id":"hollow","name":"hollow","type":archetype,"team":"undead","autonomous":true,"position":[2,2]},
		{"id":"target","name":"target","type":"brute","team":"human","faction":"bandit","position":target}]})
func _initialize():
	for archetype in ["hollow_vagrant","hollow_ambusher","hollow_headhunter"]:
		var e = fixture(archetype,[9,2])
		var reach: int = e.definitions[archetype].ranged_range
		var steps := 0
		while e.active_hollow() != "" and steps < 15:
			var a: Dictionary = Hollow.choose_action(e)
			assert(e.validate(a))
			e.execute(a)
			steps += 1
		assert(steps < 15 and e.unit("hollow").position == [9-reach,2])
		assert(e.resource(e.unit("hollow")) == e.unit("hollow").ap)
		# AP exhausted for shooting does not justify moving closer.
		e = fixture(archetype,[2+reach,2+reach])
		e.unit("hollow").ap = 1
		assert(Hollow.choose_action(e).kind == "END_AUTO")
		e.unit("hollow").ap = 6
		assert(Hollow.choose_action(e).kind == e.definitions[archetype].normal)
		e.execute(Hollow.choose_action(e))
		assert(Hollow.choose_action(e).kind == "END_AUTO")
		assert(e.unit("hollow").position == [2,2])
		# An off-axis nearer enemy must not distract from an available shot.
		var other: Dictionary = e.unit("target").duplicate(true)
		other.id = "near"
		other.position = [3,4]
		e.units.append(other)
		e.unit("hollow").ap = 6
		assert(Hollow.choose_action(e).target == "target")
	# Blocked shots seek a firing angle instead of attacking a friend or obstacle.
	for obstacle in [true,false]:
		var e = fixture("hollow_ambusher",[6,2])
		if obstacle: e.obstacles = [[4,2]]
		else:
			var friend: Dictionary = e.unit("hollow").duplicate(true)
			friend.id = "friend"
			friend.position = [4,2]
			e.units.append(friend)
		var a: Dictionary = Hollow.choose_action(e)
		assert(a.kind == "MOVE" and e.validate(a))
	for commanded in [false,true]:
		var e = fixture("hollow_ambusher",[7,2])
		e.unit("hollow").position = [6,2]
		e.unit("hollow").ap = 9
		if commanded:
			var leader: Dictionary = e.unit("hollow").duplicate(true)
			leader.merge({"id":"lady","type":"pale_lady","autonomous":false,"position":[0,0]},true)
			e.units.append(leader)
			e.hollow_command = {"actor":"lady","kind":"ORDER_ATTACK","cell":[12,2]}
		var retreat := Hollow.choose_action(e)
		if commanded:
			assert(retreat == {"actor":"hollow","kind":"SHOOT","target":"target"})
			continue
		assert(retreat == {"actor":"hollow","kind":"MOVE","cell":[2,2]})
		e.execute(retreat)
		var shot := Hollow.choose_action(e)
		assert(shot == {"actor":"hollow","kind":"SHOOT","target":"target"})
		e.execute(shot)
		assert(Hollow.choose_action(e).kind == "END_AUTO","after shooting, do not advance while still in range")
	print("Ranged hollow: range stopping, diagonal shots, AP reserve, target selection and blockers passed")
	quit()
