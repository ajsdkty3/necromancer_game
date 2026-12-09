extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func _initialize():
	var e = Rules.new(42,true,1,{"width":8,"height":6,"obstacles":[],"units":[
		{"id":"bandit","type":"brute","team":"human","faction":"bandit","position":[4,3]},
		{"id":"attacker","type":"revenant","team":"undead","position":[3,3]}]})
	var target: Dictionary = e.unit("bandit")
	for amount in [1,3,8]:
		target.hp = 15
		target.morale = 10
		e.hit(e.unit("attacker"),target,amount,"test")
		assert(target.morale == 9,"each damaging hit loses exactly one morale")
	target.morale = 10
	e.hit(e.unit("attacker"),target,0,"test")
	assert(target.morale == 10,"zero damage is not an injury")
	target.wounds = 3
	e.finish_unit(target)
	assert(target.morale == 10 and target.wounds == 1,"wound damage does not reduce morale")
	print("Morale injury: fixed one point, zero damage and wound exemption passed")
	quit()
