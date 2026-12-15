extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize():
	var route_two = Campaign.new(2)
	route_two.start_new(42)
	assert(route_two.choose_followers(0))
	route_two.advance()
	assert(route_two.battle.height == 15)
	assert(route_two.battle.unit("pale_lady").position == [3,7])
	for u in route_two.battle.units:
		if u.team == "undead" and u.id != "pale_lady":
			assert(u.position[1] in [6,8])
	var servant: String = route_two.roster[1].id
	assert(route_two.move_formation_member(servant,0,11))
	assert(route_two.formation_positions()[servant] == [5,12])
	for choice in [0,1]:
		var initial = Campaign.new()
		initial.start_new(42)
		assert(initial.choose_followers(choice))
		var positions: Dictionary = initial.formation_positions()
		for id in positions:
			if id != "pale_lady": assert(positions[id][1] != positions.pale_lady[1])
	var c = Campaign.new()
	var e = preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	assert(e.height == 10)
	assert(e.unit("pale_lady").position == [3,5])
	assert(e.unit("zombie_0").position == [5,4])
	assert(e.unit("zombie_1").position == [5,6])
	assert(e.unit("zombie_2").position == [5,3])
	assert(c.formation_slots()[0].size() == 12)
	assert(c.move_formation_member("zombie_0",0,11))
	c.state = "camp"
	e = c.launch()
	assert(e.height == 12 and e.unit("zombie_0").position == [5,11])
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
