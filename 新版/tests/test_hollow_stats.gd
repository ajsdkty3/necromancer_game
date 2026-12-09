extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize():
	var c = Campaign.new()
	var checked := 0
	for kind in c.definitions:
		if not kind.begins_with("hollow_") or kind == "hollow_ghoul": continue
		var source: String = kind.trim_prefix("hollow_")
		var base: Dictionary = c.definitions.get(source,c.definitions.get("bound_"+source,{}))
		var hollow: Dictionary = c.definitions[kind]
		assert(hollow.hp == (ceili(base.hp/5.0) if kind == "hollow_hook" else base.hp),kind+" HP")
		assert(hollow.damage == (3 if kind == "hollow_zombie" else (ceili(base.damage/5.0) if kind == "hollow_hook" else base.damage)),kind+" damage")
		checked += 1
	preload("res://tests/fixtures/StartingBattle.gd").start(c,42)
	c.encounters[1] = c.encounter_pools[0].encounters[1].duplicate(true)
	c.state = "camp"
	var e = c.launch()
	for u in e.units.duplicate():
		if u.team == "human" and u.alive: e.die(u)
	c.resolve(e)
	assert(c.confirm_rewards())
	for m in c.roster.filter(func(m): return m.type.begins_with("hollow_")): assert(m.hp == 10 and m.max_hp == 10)
	e = preload("res://tests/fixtures/StartingBattle.gd").next_battle(c)
	for m in c.roster.filter(func(m): return m.type.begins_with("hollow_")):
		assert(e.unit(m.id).hp == 10 and e.unit(m.id).max_hp == 10)
		assert(e.unit_definition(e.unit(m.id)).damage == 3)
	print("Hollow stats: ",checked," types use original stats; deployment passed")
	quit()
