extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
func _initialize():
	var e = Rules.new(42,true,101)
	e.obstacles.clear()
	for u in e.units: u.position = [15+e.units.find(u),9]
	var actor: Dictionary = e.unit("pale_knight")
	var target: Dictionary = e.unit("scavenger_0")
	actor.position = [4,5]
	target.position = [5,5]
	e.unit("scavenger_1").position = [5,4]
	e.unit("vagrant").position = [6,5]
	e.die(e.unit("scavenger_1"))
	assert(not e.surrounded(actor,target))
	e.die(e.unit("vagrant"))
	assert(e.surrounded(actor,target))
	assert(e.validate({"actor":actor.id,"kind":"SOUL_DRAIN","target":target.id}))
	# Human actors cannot count corpses, even corpses of their own faction.
	var human: Dictionary = e.unit("scavenger_2")
	human.position = [4,4]
	assert(not e.surrounded(human,actor))
	# Diagonal corpses and destroyed corpses do not count.
	var corpse: Dictionary = e.unit("vagrant_corpse")
	corpse.position = [6,6]
	assert(not e.surrounded(actor,target))
	corpse.position = [6,5]
	e.die(corpse)
	assert(not e.surrounded(actor,target))
	# Hollow units use the same faction advantage check and choose their advantage.
	corpse.alive = true
	actor.type = "hollow_raider"
	actor.autonomous = true
	actor.ap = 6
	assert(Hollow.choose_action(e).kind == "FRENZY")
	# Neither autonomous nor bound undead return domination on death.
	e.domination = 3
	var reserve: Dictionary = actor.duplicate(true)
	reserve.id = "reserve"
	reserve.position = [0,0]
	reserve.autonomous = false
	e.units.append(reserve)
	e.die(actor)
	assert(e.domination == 3 and e.unit(actor.id+"_corpse").is_empty())
	e.die(reserve)
	assert(e.domination == 3)
	assert(not e.events.any(func(event): return event.message.contains("魂归主宰")))
	print("Corpse formation: undead-only surround, corpse removal, hollow advantage and no death refund passed")
	quit()
