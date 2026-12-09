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
	assert(e.validate({"actor":actor.id,"kind":"SLASH","target":target.id}))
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
	# Hollow units use the same faction advantage check and upgrade their normal attack.
	corpse.alive = true
	actor.type = "hollow_raider"
	actor.autonomous = true
	actor.ap = 6
	assert(Hollow.choose_action(e).kind == "CHOP")
	# Neither autonomous nor bound undead return domination on death.
	e.domination = 3
	var reserve: Dictionary = actor.duplicate(true)
	reserve.id = "reserve"
	reserve.position = [0,0]
	reserve.autonomous = false
	e.units.append(reserve)
	e.die(actor)
	var friendly_corpse: Dictionary = e.unit(actor.id+"_corpse")
	assert(e.domination == 3 and friendly_corpse.corpse and friendly_corpse.alive)
	assert(friendly_corpse.hp == 10 and friendly_corpse.max_hp == 10 and friendly_corpse.position == actor.position)
	assert(friendly_corpse.name == "尸体" and friendly_corpse.team == "neutral")
	assert(not friendly_corpse.autonomous and not e.can_act(friendly_corpse))
	assert(e.surrounded(reserve,target))
	var corpse_count: int = e.units.filter(func(u): return u.corpse).size()
	e.hit(target,friendly_corpse,100,"测试",true)
	assert(not friendly_corpse.alive and e.units.filter(func(u): return u.corpse).size() == corpse_count)
	assert(not e.surrounded(reserve,target))
	e.die(reserve)
	assert(e.domination == 3 and e.unit("reserve_corpse").alive and e.winner == "human")
	assert(not e.events.any(func(event): return event.message.contains("魂归主宰")))
	print("Corpse formation: undead-only surround, corpse removal, hollow advantage and no death refund passed")
	quit()
