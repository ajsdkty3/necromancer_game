extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize():
	var c = Campaign.new()
	preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	var expected_hp := int(c.definitions.hollow_zombie.hp)+1
	c.state = "camp"
	assert(c.attribute("zombie_2","zombie_0"))
	var e = c.launch()
	assert(e.unit("zombie_0").max_hp == expected_hp)
	e.unit("pale_lady").hp = 2
	e.unit("zombie_1").wounds = 3
	e.die(e.unit("zombie_0"))
	e.die(e.unit("zombie_0_corpse"))
	for u in e.units.duplicate():
		if u.team == "human" and not u.corpse: e.die(u)
	assert(c.resolve(e) and c.confirm_rewards())
	assert(c.roster.size() == 2 and c.trait_member("zombie_2").is_empty())
	assert(c.trait_member("zombie_0").is_empty())
	assert(c.roster.all(func(m): return m.hp == m.max_hp))
	var next = preload("res://tests/fixtures/StartingBattle.gd").next_battle(c)
	assert(next.unit("zombie_0").is_empty())
	assert(next.unit("zombie_1").wounds == 0 and next.unit("pale_lady").hp == 10)
	assert(next.units.all(func(u): return not u.corpse))
	for u in next.units.duplicate():
		if u.team == "undead": next.die(u)
	assert(c.resolve(next) and c.state == "defeated")
	assert(c.roster.is_empty() and c.retry() == null)
	print("Permanent casualties: victory, follow-up deployment and full defeat passed")
	quit()
