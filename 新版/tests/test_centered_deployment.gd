extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize():
	var c = Campaign.new()
	var e = preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	assert(e.height == 10)
	assert(e.unit("pale_lady").position == [3,5])
	assert(e.unit("zombie_0").position == [5,5])
	assert(e.unit("zombie_1").position == [5,4])
	assert(e.unit("zombie_2").position == [5,6])
	assert(c.formation_slots()[0].size() == 16)
	assert(c.move_formation_member("zombie_0",0,15))
	c.state = "camp"
	e = c.launch()
	assert(e.height == 16 and e.unit("zombie_0").position == [5,15])
	assert(e.unit("pale_lady").position == [3,5])
	# Default larger armies remain within the board without overlapping.
	c.formation.clear()
	for i in 28:
		c.roster.append({"id":"extra_%d" % i,"type":"hollow_zombie","hp":10,"max_hp":10})
	c.state = "camp"
	e = c.launch()
	var occupied := {}
	for u in e.units:
		assert(e.inside(Campaign.Rules.cell(u.position)))
		assert(not occupied.has(str(u.position)))
		occupied[str(u.position)] = true
	print("Default deployment centered; manual slots and large armies preserved")
	quit()
