extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize():
	var c = Campaign.new()
	var checked := 0
	for kind in c.definitions:
		if not kind.begins_with("hollow_"): continue
		var source: String = kind.trim_prefix("hollow_")
		var base: Dictionary = c.definitions.get(source,c.definitions.get("bound_"+source,{}))
		var hollow: Dictionary = c.definitions[kind]
		assert(hollow.hp == maxi(1,ceili(float(base.hp)/2.0)),kind+" HP")
		assert(hollow.damage == maxi(1,ceili(float(base.damage)/2.0)),kind+" damage")
		checked += 1
	c.start_new(42)
	c.encounters[1] = c.encounter_pools[0].encounters[1].duplicate(true)
	c.state = "camp"
	var e = c.launch()
	for u in e.units.duplicate():
		if u.team == "human" and u.alive: e.die(u)
	c.resolve(e)
	assert(c.confirm_rewards())
	for m in c.roster.filter(func(m): return m.type.begins_with("hollow_")): assert(m.hp == 5 and m.max_hp == 5)
	e = c.advance()
	for m in c.roster.filter(func(m): return m.type.begins_with("hollow_")):
		assert(e.unit(m.id).hp == 5 and e.unit(m.id).max_hp == 5)
		assert(e.unit_definition(e.unit(m.id)).damage == 2)
	print("Hollow stats: ",checked," types use half rounded up; revival and deployment passed")
	quit()
