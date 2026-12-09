extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Dogs = preload("res://scripts/DogPolicy.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func _initialize():
	for direction in Rules.DIRS:
		var start := Vector2i(5,5)
		var e = Rules.new(42,true,1,{"width":12,"height":12,"obstacles":[],"units":[
			{"id":"dog","type":"hollow_dog","team":"undead","autonomous":true,"position":Rules.packed(start)},
			{"id":"front","type":"ambusher","team":"human","position":Rules.packed(start+direction)},
			{"id":"rear","type":"raider","team":"human","position":Rules.packed(start+direction*3)}]})
		e.hollow_command = {"kind":"ORDER_ATTACK","cell":Rules.packed(start+direction*4),"origin":Rules.packed(start)}
		var attacked := false
		for step in 10:
			assert(Dogs.advance_direction(e,e.unit("dog")) == Vector2(direction),"advance direction stays stable while flanking")
			var action: Dictionary = Hollow.follow_command(e,e.unit("dog"),{"actor":"dog","kind":"END_AUTO"})
			assert(e.validate(action))
			if action.kind == "BITE":
				assert(action.target == "rear","farther melee target takes priority over nearer ranged unit")
				attacked = true
				break
			e.execute(action)
		assert(attacked)
	print("Dog direction: left/right/up/down orders select spatial rear, independent of archetype")
	quit()
