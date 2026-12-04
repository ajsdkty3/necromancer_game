extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func win(e):
	for u in e.units.duplicate():
		if u.alive and not u.corpse and u.team == "human": e.die(u)
func _initialize(): call_deferred("run")
func run():
	var c = Campaign.new()
	c.start_new(42)
	c.encounters[1]["revival_limit"] = 0
	c.encounters[2] = c.encounter_pools[0].encounters[0].duplicate(true)
	c.encounters[2]["revival_limit"] = 0
	c.roster = c.roster.slice(0,1)
	for kind in ["hollow_scavenger","bound_scavenger"]:
		var d: Dictionary = c.definitions[kind]
		c.roster.append({"id":kind,"type":kind,"hp":d.hp,"max_hp":d.hp,"damage_bonus":2})
	c.state = "camp"
	var e = c.launch()
	for id in ["hollow_scavenger","bound_scavenger"]:
		var u: Dictionary = e.unit(id)
		var spot: Array = u.position.duplicate()
		e.die(u)
		check(u.name == "残魂－拾荒者" and e.unit_definition(u).damage == 2,"name and upgraded base damage replaced")
		check(not u.alive and u.soul_remnant and not u.get("vanished",false),"first death exits battle")
		var body: Dictionary = e.unit(id+"_corpse")
		check(body.alive and body.hp == 10 and body.position == spot and not body.soul_remnant,"ordinary corpse left")
		e.die(body)
		check(not u.get("vanished",false),"destroying corpse does not consume second life")
		var count: int = e.units.size()
		e.die(u)
		check(e.units.size() == count and not u.get("vanished",false),"duplicate death ignored")
	win(e)
	c.resolve(e)
	for id in ["hollow_scavenger","bound_scavenger"]:
		check(c.roster.any(func(m): return m.id == id and m.soul_remnant and m.remnant_base_damage == 2 and m.damage_bonus == 0),"dead follower preserved")
	c.confirm_rewards()
	e = c.advance()
	for id in ["hollow_scavenger","bound_scavenger"]:
		var u: Dictionary = e.unit(id)
		check(u.alive and u.hp == u.max_hp and u.hp == ceili(float(c.definitions[id].hp)/2.0) and u.soul_remnant,"full health next battle with permanent mark")
	check(e.unit("hollow_scavenger").autonomous and e.unit("bound_scavenger").autonomous,"both origins become autonomous remnants")
	e.die(e.unit("bound_scavenger"))
	check(e.unit("bound_scavenger").vanished and e.unit("bound_scavenger_corpse").alive,"second death permanent and leaves corpse")
	win(e)
	c.resolve(e)
	check(c.roster.all(func(m): return m.id != "bound_scavenger"),"second death removed from roster")
	c.confirm_rewards()
	c.advance()
	check(c.state == "cemetery","cemetery reached")
	check(not c.begin_ritual("bind","pale_knight"),"remnant is no longer a bindable hollow")
	check(c.begin_ritual("damage","pale_knight") and c.finish_ritual("hollow_scavenger"),"remnant may receive damage upgrade")
	var m: Dictionary = c.roster[0]
	check(m.soul_remnant and c.member_definition(m).damage == 3,"upgrade added after halving")
	e = c.advance()
	var final_unit: Dictionary = e.unit("hollow_scavenger")
	check(final_unit.hp == 3 and e.unit_definition(final_unit).damage == 3 and final_unit.autonomous,"cross-stage stats not halved repeatedly")
	check(e.active_hollow() == final_unit.id and not e.player_turn() and not e.can_wait(final_unit.id),"remnant uses automatic unit turn")
	var repeat = c.retry()
	check(repeat.unit(final_unit.id).hp == 3 and repeat.unit_definition(repeat.unit(final_unit.id)).damage == 3,"retry never halves again")
	e = repeat
	final_unit = e.unit("hollow_scavenger")
	e.die(final_unit)
	check(e.winner == "human" and final_unit.vanished,"marked last follower still loses battle")
	# Starting knight follows the same first-death rule; no in-battle resurrection.
	c = Campaign.new()
	c.start_new(17)
	c.roster = c.roster.slice(0,1)
	c.state = "camp"
	e = c.launch()
	e.die(e.unit("pale_knight"))
	check(e.unit("pale_knight").max_hp == 8 and e.unit_definition(e.unit("pale_knight")).damage == 3,"odd HP and damage round upwards")
	check(e.winner == "human" and e.unit("pale_knight").soul_remnant,"first death still ends battle if no active allies")
	c.resolve(e)
	check(c.state == "defeated","no automatic victory or progression on wipe")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.campaign = c
	scene.campaign_mode = true
	check(scene.follower_label({"type":"pale_knight","hp":0,"soul_remnant":true}) == "残魂－苍白骑士（下场归队）","remnant prefix replaces binding")
	scene.queue_free()
	await process_frame
	print("Soul remnant: ",failures," failures")
	quit(1 if failures else 0)
