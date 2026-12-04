extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func fixture(limit := 2):
	var c = Campaign.new()
	c.start_new(42)
	c.encounters[1] = {"id":"pact_test","enemies":{"scavenger":3,"vagrant":1},"revival_limit":limit}
	c.state = "camp"
	c.launch()
	return c
func next_round(e):
	e.phase = "human"
	e.human_index = e.human_order.size()
	e.skip_dead()
func run():
	var c = fixture()
	var e = c.battle
	var target := "scavenger_0"
	var cast := {"kind":"DEATH_PACT","target":target}
	check(e.death_pact_pending and not e.player_turn() and e.actions("pale_knight").is_empty(),"opening gate blocks unit actions")
	check(not e.validate({"kind":"END_ALL"}) and not e.validate({"kind":"END_AUTO","actor":"pale_knight"}),"cannot bypass opening with turn controls")
	check(not e.validate({"kind":"DEATH_PACT","target":"zombie_0"}) and not e.validate({"kind":"DEATH_PACT","target":"missing"}),"enemy targets only")
	var before: Array = e.units.map(func(u): return u.ap)
	e.execute(cast)
	check(not e.death_pact_pending and e.unit(target).death_pact and e.death_pact_reserved() == 1,"mark and reserve")
	check(e.available_revival_slots() == 1 and e.revival_count == 0,"reservation separate from successful revival count")
	check(e.units.map(func(u): return u.ap) == before,"spell costs no unit AP")
	check(not e.validate(cast) and not e.validate({"kind":"SKIP_DEATH_PACT"}),"choice cannot be changed or recast")
	e.die(e.unit("scavenger_1"))
	e.die(e.unit("scavenger_2"))
	for turn in 100:
		if e.revival_count == 1: break
		next_round(e)
	check(e.revival_count == 1,"unreserved slot can randomly revive")
	var remaining_bodies: int = e.units.filter(func(u): return u.alive and u.corpse).size()
	for turn in 20: next_round(e)
	check(e.revival_count == 1 and e.units.filter(func(u): return u.alive and u.corpse).size() == remaining_bodies,"random revival cannot steal reserved slot")
	check(not e.validate(cast),"later rounds do not reset usage")
	var copy = Planner.restore(e.observation())
	check(copy.death_pact_reserved() == 1 and copy.available_revival_slots() == 0,"AI snapshot preserves reservation")
	e.events.clear()
	e.die(e.unit(target))
	check(e.revival_count == 2 and e.death_pact_reserved() == 0 and not e.unit(target+"_corpse").alive,"immediate revival consumes reserved slot")
	var raised: Dictionary = e.unit("raised_stage_1_2")
	check(raised.type == "hollow_scavenger" and raised.autonomous and raised.hp == 5 and e.unit_definition(raised).damage == 1,"correct hollow prototype")
	check(e.undead_order.count(raised.id) == 1,"mid-turn recruit scheduled exactly once")
	e.die(raised)
	check(raised.soul_remnant and e.unit(raised.id+"_corpse").is_empty(),"pact recruit follows remnant and no-corpse rules")
	e.die(e.unit("vagrant_0"))
	c.resolve(e)
	check(c.zombies_added == 0 and c.battle_recruits.size() == 2,"pact counts toward postbattle quota")
	# A last-enemy kill must revive before victory, including the normal attack path.
	c = fixture(1)
	e = c.battle
	e.execute({"kind":"DEATH_PACT","target":"vagrant_0"})
	for u in e.units.duplicate():
		if u.team == "human" and u.type == "scavenger": e.die(u)
	e.unit("vagrant_0").position = [4,4]
	e.unit("vagrant_0").hp = 5
	e.unit("pale_knight").position = [3,4]
	var events: Array = e.execute({"actor":"pale_knight","kind":"SLASH","target":"vagrant_0"})
	var kinds: Array = events.map(func(event): return event.kind)
	check(e.winner == "undead" and e.revival_count == 1,"last enemy pact fulfilled")
	check(kinds.has("revival") and kinds.find("revival") < kinds.find("victory"),"revival before victory event")
	c.resolve(e)
	check(c.zombies_added == 0 and c.roster.any(func(m): return m.type == "hollow_vagrant"),"victory retains marked enemy type")
	# Skip is permanent for this battle; retry starts a fresh opening.
	c = fixture()
	e = c.battle
	e.execute({"kind":"SKIP_DEATH_PACT"})
	check(e.player_turn() and not e.validate(cast) and e.death_pact_reserved() == 0,"skip starts battle without reservation")
	next_round(e)
	check(not e.validate(cast),"skip not reversible next round")
	c.retry()
	check(c.battle.death_pact_pending and c.battle.death_pact_target == "","retry resets spell")
	# Real UI blocks auto actions, displays candidates, supports skip and resume.
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.campaign = fixture()
	scene.campaign_mode = true
	scene.install_battle(scene.campaign.battle)
	check(scene.pact_panel.visible and scene.mode == "DEATH_PACT" and scene.end_button.disabled,"mandatory opening UI")
	var history_count: int = scene.engine.history.size()
	scene._process(0.1)
	check(scene.engine.history.size() == history_count,"no automatic turn before pact choice")
	scene.request_action({"kind":"DEATH_PACT","target":"scavenger_0"})
	check(not scene.pact_panel.visible and scene.engine.death_pact_reserved() == 1,"UI target choice")
	scene.selected = "scavenger_0"
	scene.refresh()
	check(scene.detail.text.contains("死契"),"target detail identifies mark")
	scene.show_main_menu()
	scene.resume_campaign()
	check(not scene.pact_panel.visible and not scene.engine.death_pact_pending,"menu resume never grants another cast")
	scene.retry_current()
	check(scene.pact_panel.visible,"retry displays opening choice")
	scene.pact_skip.pressed.emit()
	check(not scene.pact_panel.visible and scene.engine.player_turn(),"UI skip starts normal turns")
	scene.queue_free()
	await process_frame
	print("Death pact: ",failures," failures")
	quit(1 if failures else 0)
