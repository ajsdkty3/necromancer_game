extends SceneTree
const Route = preload("res://scripts/RouteThree.gd")
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	for seed_value in 30:
		var c = Route.new()
		c.start_new(seed_value)
		var same = Route.new()
		same.start_new(seed_value)
		assert(c.locations == same.locations)
		assert(c.combat_depths.size() == 5 and c.state == "choice")
		assert(c.node().offers.size() == 2)
		for bundle in c.node().offers:
			var count := 0
			for n in bundle.values(): count += int(n)
			assert(count == 2)
		assert(c.choose_followers(0))
		while c.stage < 12:
			c.advance()
			assert(c.state == "map")
			assert(c.choose_location(seed_value%3))
			assert(not c.choose_location(1))
			if c.state == "battle":
				var counts := [0,0,0,0]
				for u in c.battle.setup.units:
					if u.team != "human": continue
					var tier := 3 if u.type == "gor" else (0 if u.type in Route.ENEMY_POOLS[0] else (1 if u.type in Route.ENEMY_POOLS[1] else 2))
					counts[tier] += 1
				var expected: Array = [2,0,0,0] if c.stage == 2 else ([4,1,0,0] if c.stage <= 5 else ([5,4,0,0] if c.stage <= 8 else ([6,4,2,0] if c.stage < 12 else [0,6,3,1])))
				assert(counts == expected,str(counts))
				if c.stage == 12: assert(c.current_encounter().enemies == Route.BOSS_ENEMIES)
				# Fixture completion tests rewards only, never counted as difficulty wins.
				for u in c.battle.units.duplicate():
					if u.team == "human": c.battle.die(u)
				assert(c.resolve(c.battle))
				var reward_count := 0
				for n in c.last_reward.values(): reward_count += int(n)
				assert(reward_count == 2)
				if c.stage == 12: assert(c.last_reward.get("gor",0) == 1)
				elif c.stage >= 9: assert(c.last_reward.keys().any(func(k): return k in Route.ENEMY_POOLS[2]))
				assert(c.confirm_rewards())
			else:
				assert(c.state == "event")
				if c.node().event in [0,4]:
					var row := 1 if c.node().event == 0 else 0
					var recipients: Array = c.roster.filter(func(m): return c.formation_row(m) == row)
					if recipients.is_empty(): assert(c.abandon_event())
					else:
						var m: Dictionary = recipients[0]
						assert(c.apply_event(m.id,0 if m.get("sacrifice_traits",[]).size() >= c.Traits.capacity(m) else -1))
				else: assert(c.apply_event())
				assert(not c.apply_event())
		assert(c.state == "complete")
	var c = Route.new()
	c.start_new(4)
	c.add_resurrection_progress(2)
	assert(c.resurrection_limit == 1 and c.resurrection_progress == 1 and c.resurrection_upgrade_cost() == 1)
	c.add_resurrection_progress(2)
	assert(c.resurrection_limit == 2 and c.resurrection_progress == 1 and c.resurrection_upgrade_cost() == 2)
	c.state = "camp"
	c.elite_sacrifice_progress = 5
	assert(c.claim_ready_elite("revenant") and c.elite_sacrifice_progress == 0)
	assert(not c.claim_ready_elite("revenant"))
	test_gor()
	print("PASS route three: 30 generated maps, all layer counts, events, guaranteed rewards, charging, boss")
	quit()

func fixture(extra := []):
	return Rules.new(1,true,1,{"name":"gor test","width":12,"height":10,"obstacles":[],"seed":1,"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[2,5]},
		{"id":"z","type":"hollow_zombie","team":"undead","autonomous":true,"position":[3,5]},
		{"id":"gor","type":"gor","team":"human","faction":"bandit","position":[7,5]}]+extra})
func test_gor():
	var e = fixture()
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z"})
	assert(e.unit("z").position == [6,5] and e.unit("z").hp == 12 and e.unit("gor").ap == 2)
	e.unit("gor").ap = 8
	e.execute({"actor":"gor","kind":"SHACKLE","target":"z"})
	assert(e.unit("z").rooted)
	e.execute({"actor":"gor","kind":"END_UNIT"})
	e.execute({"actor":"lady","kind":"END_UNDEAD"})
	assert(e.paths("z").is_empty())
	assert(e.validate({"actor":"z","kind":"SCRATCH","target":"gor"}))
	e.force_move(e.unit("z"),Vector2i(5,5),"test force")
	assert(e.unit("z").rooted)
	e.execute({"actor":"z","kind":"END_AUTO"})
	assert(not e.unit("z").rooted)
	e = fixture()
	e.obstacles = [[5,5]]
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z"})
	assert(e.unit("z").position == [3,5] and e.unit("z").hp == 15)
	e = fixture([{"id":"block","type":"scavenger","team":"human","position":[6,5]}])
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z"})
	assert(e.unit("block").position == [6,5] and e.unit("z").hp == 15)
	# Blocked front landing extends outward; a killed victim is not pulled as a corpse.
	e = fixture()
	e.obstacles = [[6,5]]
	e.unit("z").position = [7,2]
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z"})
	assert(e.unit("z").position == [5,5])
	e = fixture()
	e.unit("z").hp = 1
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z"})
	assert(not e.unit("z").alive and e.unit("z_corpse").position == [3,5])
	# Corpses intercept and can be pulled. AI must not aim through a friendly unit.
	e = fixture()
	e.die(e.unit("z"))
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z_corpse"})
	assert(e.unit("z_corpse").position == [6,5] and e.unit("z_corpse").hp == 7)
	e = fixture([{"id":"block","type":"scavenger","team":"human","position":[6,5]}])
	e.execute({"actor":"lady","kind":"END_ALL"})
	var plan: Dictionary = preload("res://scripts/HumanPolicy.gd").plan_snapshot(e.observation())
	for a in plan.actions:
		if a.kind == "BLOOD_HOOK": assert(e.shot_target(e.unit("gor"),Rules.cell(e.unit(a.target).position)).team != "human")
		assert(e.validate(a))
		e.execute(a)
	var setup: Dictionary = fixture().setup.duplicate(true)
	setup.units[0].sacrifice_traits = ["gor","gor"]
	var boosted = Rules.new(1,true,1,setup)
	assert(boosted.unit("lady").max_ap == 10 and boosted.unit_definition(boosted.unit("lady")).ap == 10)
