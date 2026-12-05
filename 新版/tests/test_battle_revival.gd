extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func fixture(limit := 2):
	var c = Campaign.new()
	c.start_new(42)
	c.encounters[1] = {"id":"revival_test","enemies":{"scavenger":2,"vagrant":1},"revival_limit":limit}
	c.state = "camp"
	c.launch()
	c.battle.execute({"kind":"SKIP_DEATH_PACT"})
	return c
func seed_for(success: bool) -> int:
	var r := RandomNumberGenerator.new()
	for value in 100:
		r.seed = value
		if (r.randf() < 0.3) == success: return value
	return 0
func next_round(e):
	e.phase = "human"
	e.human_index = e.human_order.size()
	e.skip_dead()
func win(e):
	for u in e.units.duplicate():
		if u.alive and not u.corpse and u.team == "human": e.die(u)
func run():
	var c = fixture()
	var e = c.battle
	var original_position: Array = e.unit("scavenger_0").position.duplicate()
	e.unit("scavenger_0").wounds = 5
	e.unit("scavenger_0").stunned = true
	e.die(e.unit("scavenger_0"))
	check(e.revival_count == 0,"death itself does not roll")
	e.unit("scavenger_0_corpse").hp = 1
	e.rng.seed = seed_for(false)
	next_round(e)
	check(e.revival_count == 0 and e.unit("scavenger_0_corpse").alive,"failed roll leaves corpse")
	e.rng.seed = seed_for(true)
	e.revive_corpses()
	check(e.revival_count == 0,"same round cannot roll again")
	next_round(e)
	check(e.revival_count == 1,"next round can revive")
	var raised: Dictionary = e.unit("raised_stage_1_1")
	if raised.is_empty():
		quit(1)
		return
	check(not e.unit("scavenger_0_corpse").alive and raised.position == original_position,"corpse replaced in place")
	check(raised.type == "hollow_scavenger" and raised.hp == 5 and e.unit_definition(raised).damage == 1 and raised.autonomous,"prototype half stats regardless of corpse HP")
	check(raised.wounds == 0 and not raised.stunned and not raised.get("faction","") == "bandit","no inherited enemy statuses or traits")
	check(e.undead_order.has(raised.id) and e.undead_base_order.has(raised.id) and raised.ap == raised.max_ap,"new follower included this turn")
	e.undead_index = e.undead_order.find(raised.id)
	var action: Dictionary = Hollow.choose_action(e)
	check(not action.is_empty(),"new hollow can choose autonomous action")
	e.die(raised)
	check(raised.soul_remnant and not raised.get("vanished",false) and e.unit(raised.id+"_corpse").is_empty(),"first death marks remnant without corpse")
	e.die(e.unit("scavenger_1"))
	e.die(e.unit("scavenger_1_corpse"))
	e.rng.seed = seed_for(true)
	next_round(e)
	check(e.revival_count == 1,"destroyed corpse never revives")
	win(e)
	check(c.resolve(e),"settle victory")
	check(c.zombies_added == 1 and c.battle_recruits.size() == 2,"dead returning recruit counts; fill only one vacancy")
	check(c.roster.any(func(m): return m.id == raised.id and m.soul_remnant and m.revived_follower),"dead recruit retained")
	var count: int = c.roster.size()
	check(not c.resolve(e) and c.roster.size() == count,"settlement idempotent")
	c.confirm_rewards()
	e = c.advance()
	raised = e.unit("raised_stage_1_1")
	check(raised.hp == 3 and raised.soul_remnant and raised.revived_follower,"next battle full HP with permanent marker")
	e.die(raised)
	check(raised.vanished and e.unit(raised.id+"_corpse").is_empty(),"second death vanishes, still no corpse")
	win(e)
	c.resolve(e)
	check(c.roster.all(func(m): return m.id != raised.id),"vanished recruit removed")
	# Upper limit does not reset when the newly revived follower dies.
	c = fixture(1)
	e = c.battle
	e.die(e.unit("scavenger_0"))
	e.rng.seed = seed_for(true)
	next_round(e)
	e.die(e.unit("raised_stage_1_1"))
	e.die(e.unit("scavenger_1"))
	e.rng.seed = seed_for(true)
	next_round(e)
	check(e.revival_count == 1 and e.unit("scavenger_1_corpse").alive,"cap counts all successful revivals, including dead")
	# Own original corpses are not candidates.
	c = fixture()
	e = c.battle
	e.die(e.unit("zombie_0"))
	e.rng.seed = seed_for(true)
	next_round(e)
	check(e.revival_count == 0 and e.unit("zombie_0_corpse").alive,"only enemy corpses eligible")
	# Exactly one independent 30% draw per eligible corpse; seeded replay and AI copy agree.
	var order_before: Array = e.undead_base_order.duplicate()
	for turn in 5: next_round(e)
	check(e.undead_base_order == order_before,"round changes preserve fixed equal-speed order")
	var successes := 0
	for seed_value in 300:
		c = fixture()
		e = c.battle
		e.die(e.unit("scavenger_0"))
		e.die(e.unit("scavenger_1"))
		e.rng.seed = seed_value
		var mirror := RandomNumberGenerator.new()
		mirror.seed = seed_value
		var expected := 0
		for i in 2:
			if mirror.randf() < 0.3: expected += 1
		var copy = Planner.restore(e.observation())
		next_round(copy)
		next_round(e)
		check(e.revival_count == expected and copy.revival_count == expected,"30 percent independent rolls and replay")
		check(copy.rng.state == e.rng.state,"planner preserves random state")
		successes += expected
	check(successes > 120 and successes < 240,"both success and failure across seeds")
	# Binding does not remove the no-corpse property.
	c = fixture()
	e = c.battle
	win(e)
	c.resolve(e)
	var id: String = c.battle_recruits[0].id
	c.confirm_rewards()
	c.stage = 3
	c.completed = 3
	c.state = "cemetery"
	c.roster = c.roster.filter(func(member): return member.id in ["pale_lady",id])
	check(c.begin_ritual("bind","pale_lady") and c.finish_ritual(id),"bind filler zombie")
	e = c.advance()
	check(e.unit(id).type == "bound_zombie" and e.unit(id).revived_follower,"binding preserves revival origin")
	e.die(e.unit(id))
	check(e.unit(id+"_corpse").is_empty(),"bound revived follower also leaves no corpse")
	print("Battle revival: ",failures," failures")
	quit(1 if failures else 0)
