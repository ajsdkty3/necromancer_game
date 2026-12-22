extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Tactics = preload("res://scripts/SurroundTargets.gd")
const Traits = preload("res://scripts/SacrificeTraits.gd")

func fixture(team: String):
	var enemy := "undead" if team == "human" else "human"
	return Rules.new(42,true,1,{"width":10,"height":8,"seed":42,"obstacles":[],"units":[
		{"id":"actor","type":"raider","faction":"bandit","team":team,"position":[3,4]},
		{"id":"target","type":"brute","faction":"bandit","team":enemy,"position":[4,4]},
		{"id":"ally1","type":"scavenger","faction":"bandit","team":team,"position":[4,3]},
		{"id":"ally2","type":"scavenger","faction":"bandit","team":team,"position":[5,4]}]})

func _initialize():
	for team in ["human","undead"]:
		var e = fixture(team)
		var actor: Dictionary = e.unit("actor")
		var target: Dictionary = e.unit("target")
		assert(Tactics.clustered(e,actor,target))
		var base := int(e.unit_definition(actor).damage)
		assert(e.attack_base(actor,target) == base)
		actor.sacrifice_traits = ["raider","whipper","brute"]
		var before := int(target.hp)
		e.hit(actor,target,base,"test")
		assert(before-int(target.hp) == base, "Surround and obsolete traits must grant no damage")
		assert(target.position == [4,4], "Obsolete brute trait must not push")
		# Corpses no longer contribute even to tactical target concentration.
		e.unit("ally1").corpse = true
		assert(not Tactics.clustered(e,actor,target))
		assert(e.attack_base(actor,target) == base)
		# An attack multiplier applies only to ordinary base damage.
		before = int(target.hp)
		e.hit(actor,target,base*2,"test",false,0,2)
		assert(before-int(target.hp) == base*2)
	for key in ["raider","whipper","brute"]: assert(not Traits.EFFECTS.has(key))
	print("PASS no encirclement: both factions, damage multipliers, corpses, obsolete traits; tactical clustering retained")
	quit()
