extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func fixture(kind: String, position: Array = [3,2]):
	var e = Rules.new(9,true,1,{"name":"corpse displacement","width":8,"height":6,"obstacles":[],"units":[
		{"id":"source","type":kind,"team":"undead","position":[2,2]},
		{"id":"target","type":"scavenger","team":"human","position":position},
		{"id":"survivor","type":"scavenger","team":"human","position":[7,5]}]})
	e.die(e.unit("target"))
	e.events.clear()
	return e
func attack(e):
	var source: Dictionary = e.unit("source")
	var definition: Dictionary = e.unit_definition(source)
	assert(e.actions(source.id,false).any(func(a): return a.kind == definition.normal and a.get("target","") == "target_corpse"))
	e.resolve_attack(source,{"actor":source.id,"kind":definition.normal,"target":"target_corpse"},definition)
func _initialize():
	var e = fixture("hollow_skeleton_spear")
	attack(e)
	assert(e.unit("target_corpse").position == [4,2])
	assert(e.occupant(Vector2i(3,2)).is_empty())
	assert(e.events.any(func(v): return v.kind == "move" and v.actor == "target_corpse"))
	e = fixture("hollow_skeleton_hammer")
	attack(e)
	assert(e.unit("target_corpse").position == [4,2] and e.unit("source").position == [3,2])
	e = fixture("hollow_skeleton_chain",[4,2])
	attack(e)
	assert(e.unit("target_corpse").position == [3,2])
	e = fixture("hollow_skeleton_spear")
	e.obstacles.append([4,2])
	attack(e)
	assert(e.unit("target_corpse").position == [3,2])
	assert(e.events.any(func(v): return v.kind == "collision"))
	assert(not e.unit("target_corpse").stunned)
	e = fixture("hollow_skeleton_spear")
	e.unit("target_corpse").hp = 1
	attack(e)
	assert(not e.unit("target_corpse").alive)
	assert(not e.events.any(func(v): return v.kind == "move"))
	e = fixture("hollow_skeleton")
	attack(e)
	assert(not e.unit("target_corpse").get("entangled",false))
	assert(e.unit("source").get("entangled_targets",[]).is_empty())
	print("PASS corpse displacement: push, follow, pull, collision, destruction, status immunity")
	quit()
