extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func fixture(kind:String, target_position:Array = [4,4]):
	var e = Rules.new(17,true,1,{"name":"召唤范围攻击","width":8,"height":8,"seed":17,"obstacles":[],"units":[
		{"id":"mage","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"enemy","type":"brute","team":"human","faction":"bandit","position":target_position},
		{"id":"ally","type":"hollow_zombie","team":"undead","position":[2,3]}]})
	e.summon_battle_unit(kind,"summoned",[3,3],true,[])
	e.unit("summoned").hunt_nearest = true
	e.undead_order = ["summoned","mage","ally"]
	e.undead_index = 0
	return e

func _initialize():
	for kind in ["hollow_wraith","hollow_skull","hollow_flydemon"]:
		var e = fixture(kind)
		var expected: String = e.definitions[kind].normal
		var action: Dictionary = Hollow.choose_action(e)
		assert(action.kind == expected and not action.has("target"))
		assert(e.validate(action))
		var hp: int = e.unit("enemy").hp
		var ally_hp: int = e.unit("ally").hp
		var morale: int = e.unit("enemy").morale
		e.execute(action)
		assert(e.unit("enemy").hp < hp)
		assert(e.unit("ally").hp == ally_hp)
		if kind == "hollow_wraith":
			assert(e.unit("summoned").ap == 0)
			assert(e.unit("enemy").morale < morale)
		if kind == "hollow_skull": assert(not e.unit("summoned").alive)
	var e = fixture("hollow_wraith")
	e.unit("summoned").ap = 3
	assert(Hollow.choose_action(e).kind != "SCREAM")
	e.unit("summoned").ap = 4
	e.unit("summoned").disarmed = true
	assert(Hollow.choose_action(e).kind != "SCREAM")
	var distant = fixture("hollow_wraith",[6,6])
	assert(Hollow.choose_action(distant).kind == "MOVE")
	print("PASS summoned area AI: adjacent/diagonal enemies, no friendly damage, AP and disarm, no empty casts")
	quit()
