extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func fixture():
	var c = Campaign.new()
	c.start_new(42)
	c.roster = c.roster.slice(0,1)
	c.stage = 3
	c.completed = 3
	c.state = "cemetery"
	for i in 5:
		c.roster.append({"id":"h%d"%i,"type":"hollow_scavenger","hp":5,"max_hp":5})
	return c
func _initialize(): call_deferred("run")
func run():
	var c = fixture()
	check(c.begin_ritual("damage","h0"),"damage sacrifice")
	check(c.roster.all(func(m): return m.id != "h0"),"sacrificed unit removed")
	check(c.cemetery_pending.offers.size() == 3,"three unique offers")
	check(not c.begin_ritual("bind","h1") and c.advance() == null,"pending selection locks progression")
	check(not c.finish_ritual("missing"),"unoffered target rejected")
	var upgraded: String = c.cemetery_pending.offers[0]
	check(c.finish_ritual(upgraded),"damage selection")
	check(not c.begin_ritual("damage","h1"),"damage once per cemetery")
	var member: Dictionary = c.roster.filter(func(m): return m.id == upgraded)[0]
	check(member.damage_bonus == 1,"per-unit permanent bonus")
	var sacrifice: String = c.roster.filter(func(m): return m.id != upgraded)[0].id
	check(c.begin_ritual("bind",sacrifice),"independent bind use")
	var bound_id: String = c.cemetery_pending.offers[0]
	check(c.bind(bound_id),"free binding after sacrifice")
	check(not c.bind(bound_id) and not c.begin_ritual("bind","h1"),"no double use")
	var e = c.advance()
	e.execute({"kind":"SKIP_DEATH_PACT"})
	check(e.unit(sacrifice).is_empty() and e.unit("h0").is_empty(),"sacrifice persists into next battle")
	check(e.unit(upgraded).damage_bonus == 1,"upgrade deployed")
	var u: Dictionary = e.unit(upgraded)
	check(e.unit_definition(u).damage == int(e.definitions[u.type].damage)+1,"effective base damage")
	check(Planner.restore(e.observation()).unit_definition(u).damage == e.unit_definition(u).damage,"AI observation preserves upgrade")
	# Basic hit, multipliers and independent wound damage.
	u.autonomous = false
	u.position = [5,5]
	var enemy: Dictionary = e.units.filter(func(t): return t.team == "human" and not t.corpse)[0]
	enemy.position = [6,5]
	enemy.hp = 100
	enemy.max_hp = 100
	var base: int = e.unit_definition(u).damage
	e.hit(u,enemy,base,"割肉")
	check(enemy.hp == 100-base,"normal upgraded hit")
	u.bruises = 1
	e.hit(u,enemy,base,"割肉")
	check(enemy.hp == 100-base-(base-1),"bruise after upgrade")
	var before: int = enemy.hp
	e.hit(u,enemy,3,"创伤",true)
	check(enemy.hp == before-3,"wounds not upgraded")
	c.retry()
	check(c.battle.unit(upgraded).damage_bonus == 1,"retry preserves bonus")
	for t in c.battle.units.duplicate():
		if t.alive and t.team == "human": c.battle.hit(c.battle.unit(upgraded),t,1000,"test",true)
	c.resolve(c.battle)
	check(c.roster.filter(func(m): return m.id == upgraded)[0].damage_bonus == 1,"settlement retains bonus")
	c.confirm_rewards()
	c.stage = 6
	c.completed = 6
	c.state = "cemetery"
	check(not c.ritual_used("bind") and not c.ritual_used("damage"),"new cemetery resets both uses")
	# A hollow retains its upgrade when later bound; duplicate types stay unchanged.
	c = fixture()
	c.roster = c.roster.slice(0,3)
	check(c.begin_ritual("damage","pale_knight") and c.finish_ritual("h0"),"upgrade hollow")
	check(c.member_definition(c.roster[0]).damage == 2 and c.member_definition(c.roster[1]).damage == 1,"same-type isolation")
	check(c.begin_ritual("bind","h1") and c.finish_ritual("h0"),"bind upgraded hollow")
	check(c.member_definition(c.roster[0]).damage == 3,"binding keeps permanent bonus")
	var upgraded_battle = c.advance()
	upgraded_battle.execute({"kind":"SKIP_DEATH_PACT"})
	var upgraded_unit: Dictionary = upgraded_battle.unit("h0")
	upgraded_unit.position = [5,5]
	var victim: Dictionary = upgraded_battle.units.filter(func(t): return t.team == "human" and not t.corpse)[0]
	victim.position = [6,5]
	var health: int = victim.hp
	upgraded_battle.execute({"actor":"h0","kind":"CARVE","target":victim.id})
	check(victim.hp == health-3 and victim.wounds == 1,"real attack uses upgraded base")
	# All members may be sacrificed, including the starting knight.
	c = fixture()
	check(c.can_sacrifice("bind","pale_knight"),"player can sacrifice any follower")
	c.roster = c.roster.slice(0,2)
	check(not c.can_sacrifice("bind","h0"),"cannot sacrifice only eligible receiver")
	check(c.begin_ritual("bind","pale_knight") and c.cemetery_pending.offers == ["h0"],"fewer than three shows all")
	check(c.finish_ritual("h0") and c.roster[0].type == "bound_scavenger","single offered recruit")
	check(not c.can_sacrifice("damage","h0"),"last follower cannot be sacrificed without beneficiary")
	# Offers survive leaving and reopening the UI; no rerolls or extra sacrifices.
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.campaign = fixture()
	scene.campaign_mode = true
	scene.show_cemetery()
	scene.flow.buttons.ritual_damage.pressed.emit()
	scene.flow.buttons.sacrifice_h0.pressed.emit()
	scene.flow.buttons.confirm.pressed.emit()
	var offers: Array = scene.campaign.cemetery_pending.offers.duplicate()
	scene.show_main_menu()
	scene.resume_campaign()
	check(scene.campaign.cemetery_pending.offers == offers,"reopening keeps offers")
	scene.flow.buttons["offer_"+offers[0]].pressed.emit()
	check(scene.flow.buttons.ritual_damage.disabled and not scene.flow.buttons.ritual_bind.disabled,"independent UI limits")
	scene.queue_free()
	await process_frame
	print("Cemetery rituals: ",failures," failures")
	quit(1 if failures else 0)
