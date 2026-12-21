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
		assert(c.state == "choice")
		var visited_states := {}
		check_paths(c,1,c.locations[1][0],[0,0,0,0,0],visited_states)
		assert(c.locations[1][0].next == [1] and c.locations[2][0].next.size() == 3)
		var shops := 0
		for depth in range(2,12):
			for place in c.locations[depth]:
				if place.kind == "battle":
					assert(place.map_label == "战斗" if depth == 2 else place.map_label in ["战斗","树林","墓穴"])
				elif place.kind == "shop":
					shops += 1
					assert(place.map_label == "商店" and place.goods.size() == 3)
					for tier in 3: assert(place.goods[tier] in Route.ENEMY_POOLS[tier])
				elif place.event < 5:
					assert(place.title.ends_with("宝箱") and place.map_label in ["树林","宝箱"])
				else:
					assert(place.map_label == "墓穴")
		assert(shops in [1,2])
		assert(c.locations[12].size() == 1)
		for window_start in [3,6]:
			var counts := [0,0,0]
			for depth in range(window_start,window_start+3):
				for place in c.locations[depth]:
					if place.kind == "battle": counts[place.lane] += 1
			var minimum := 0 if window_start == 3 else 1
			assert(minimum in counts and minimum+1 in counts)
		assert(c.node().offers.size() == 5)
		for system in c.node().offers.size():
			var bundle: Dictionary = c.node().offers[system]
			assert(bundle.keys().all(func(kind): return kind in Route.SYSTEM_POOLS[system]))
			var count := 0
			for n in bundle.values(): count += int(n)
			assert(count == 2)
		var system := seed_value%5
		assert(c.choose_followers(system) and c.selected_system == system)
		for depth in range(3,12):
			for place in c.locations[depth]:
				if place.has("recruit_reward"):
					assert(place.recruit_reward.keys().all(func(kind): return kind in Route.SYSTEM_POOLS[system]))
		c.advance()
		while c.state == "map":
			assert(c.stage <= 12)
			var lanes: Array = c.available_lanes()
			for lane in 3:
				if lane not in lanes: assert(not c.choose_location(lane))
			assert(c.choose_location(lanes[seed_value%lanes.size()]))
			assert(not c.choose_location(1))
			if c.state == "battle":
				var setup: Dictionary = c.battle.setup
				assert(setup.terrain == "wasteland" and setup.obstacles.size() in [6,7,8,9])
				assert(setup.scenery.size() == setup.obstacles.size())
				for prop in setup.scenery:
					assert(int(prop.position[0]) not in [3,4,5,13,14,15,16,17,18])
					assert(not setup.units.any(func(u): return u.position == prop.position))
					assert(prop.position in setup.obstacles and c.battle.blocked(Rules.cell(prop.position)))
					for obstacle in setup.obstacles:
						if prop.position == obstacle: continue
						var delta := Rules.cell(prop.position)-Rules.cell(obstacle)
						assert(absi(delta.x)+absi(delta.y) >= 3)
				var retried = c.retry()
				assert(retried.setup.scenery == setup.scenery and retried.obstacles == setup.obstacles)
				var counts := [0,0,0,0]
				for u in c.battle.setup.units:
					if u.team != "human": continue
					if u.type == "butcher": assert(int(u.position[0]) == 14)
					var tier := 3 if u.type == "gor" else (0 if u.type in Route.ENEMY_POOLS[0] else (1 if u.type in Route.ENEMY_POOLS[1] else 2))
					counts[tier] += 1
				var expected: Array = [2,0,0,0] if c.stage == 2 else ([3,1,0,0] if c.stage <= 5 else ([3,3,0,0] if c.stage <= 8 else ([4,3,2,0] if c.stage < 12 else [0,6,3,1])))
				assert(counts == expected,str(counts))
				if c.stage == 12: assert(c.current_encounter().enemies == Route.BOSS_ENEMIES)
				# Fixture completion tests rewards only, never counted as difficulty wins.
				for u in c.battle.units.duplicate():
					if u.team == "human": c.battle.die(u)
				var expected_remains := 0
				for unit in c.battle.units.duplicate():
					if unit.corpse:
						c.battle.die(unit)
						continue
					if unit.team != "human" or unit.get("fled",false): continue
					var tier := int(c.definitions[unit.type].tier)
					if tier <= 3: expected_remains += tier
				var roster_before_battle: int = c.roster.size()
				var previous: int = c.corpse_remains
				assert(c.resolve(c.battle))
				assert(c.last_corpse_remains == expected_remains and c.corpse_remains == previous+expected_remains)
				assert(not c.resolve(c.battle) and c.corpse_remains == previous+expected_remains)
				assert(c.roster.size() == roster_before_battle)
				assert(c.confirm_rewards())
			elif c.state == "shop":
				for tier in 3:
					var good: String = c.node().goods[tier]
					assert(c.shop_price(good) == (tier+1)*5)
				var good: String = c.node().goods[0]
				c.corpse_remains = 4
				assert(not c.buy(good))
				c.corpse_remains = 5
				assert(c.buy(good) and c.corpse_remains == 0)
				assert(not c.buy(good))
			else:
				assert(c.state == "event")
				assert(c.node().event in [1,5,6,7,8,9])
				if c.node().event == 8: assert(c.resolve_binding_grave())
				elif c.node().event == 9: assert(c.resolve_corpse_grave(true))
				else: assert(c.apply_event())
				assert(not c.apply_event())
			if c.state != "complete": c.advance()
		assert(c.state == "complete")
	var c = Route.new()
	c.start_new(4)
	c.state = "camp"
	c.corpse_remains = 3
	assert(c.buy_skeleton_summon() and c.corpse_remains == 0 and c.skeleton_summons == 1)
	c.elite_sacrifice_progress = c.ELITE_SACRIFICE_COST
	assert(c.claim_ready_elite("revenant") and c.elite_sacrifice_progress == 0)
	assert(not c.claim_ready_elite("revenant"))
	c.state = "event"
	c.nodes[str(c.stage)] = {"event":9}
	var lady: Dictionary = c.trait_member("pale_lady")
	var confidant: Dictionary = c.roster.filter(c.is_confidant)[0]
	c.roster = [lady]
	assert(not c.apply_event())
	assert(not c.resolve_corpse_grave(false))
	c.roster.append(confidant)
	var original_hp: int = confidant.max_hp
	var original_traits: Array = confidant.get("sacrifice_traits",[]).duplicate()
	assert(c.resolve_corpse_grave(false))
	assert(confidant.max_hp == original_hp+1 and confidant.get("sacrifice_traits",[]) == original_traits)
	assert(not c.resolve_corpse_grave(true))
	c.state = "event"
	c.nodes[str(c.stage)] = {"event":8,"recruit_reward":{"skeleton":2}}
	c.grant_followers({"zombie":1})
	var donor: Dictionary = c.roster.back()
	assert(not c.resolve_binding_grave("pale_lady"))
	assert(c.resolve_binding_grave(donor.id))
	assert(c.trait_member(donor.id).is_empty())
	assert(c.roster.filter(func(member): return member.type == "hollow_skeleton").size() == 2)
	assert(not c.resolve_binding_grave())
	test_gor()
	print("PASS route three: 30 generated maps, all layer counts, events, corpse-only rewards, charging, boss")
	quit()

func check_paths(c, depth: int, location: Dictionary, battles: Array, visited: Dictionary):
	if location.kind == "battle":
		var section := 0 if depth == 2 else (4 if depth == 12 else 1+floori(float(depth-3)/3.0))
		battles[section] += 1
	var key := str([depth,location.lane,battles])
	if visited.has(key): return
	visited[key] = true
	if depth == 12:
		assert(battles[0] == 1 and battles[3] == 1 and battles[4] == 1)
		assert(battles[1] in [0,1] and battles[2] in [1,2])
		return
	assert(not location.next.is_empty())
	for lane in location.next:
		var destination: Array = c.locations[depth+1].filter(func(n): return n.lane == lane)
		assert(destination.size() == 1)
		check_paths(c,depth+1,destination[0],battles.duplicate(),visited)

func fixture(extra := []):
	return Rules.new(1,true,1,{"name":"gor test","width":12,"height":10,"obstacles":[],"seed":1,"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[2,5]},
		{"id":"z","type":"hollow_zombie","team":"undead","autonomous":true,"position":[3,5]},
		{"id":"gor","type":"gor","team":"human","faction":"bandit","position":[7,5]}]+extra})
func test_gor():
	var e = fixture()
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z"})
	assert(e.unit("z").position == [6,5] and e.unit("z").hp == 11 and e.unit("gor").ap == 2)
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
	assert(not e.unit("z").alive and e.unit("z_corpse").is_empty())
	# Corpses intercept and can be pulled. AI must not aim through a friendly unit.
	e = fixture()
	e.unit("z").team = "human"
	e.die(e.unit("z"))
	e.execute({"actor":"lady","kind":"END_ALL"})
	e.execute({"actor":"gor","kind":"BLOOD_HOOK","target":"z_corpse"})
	assert(e.unit("z_corpse").position == [6,5] and e.unit("z_corpse").hp == 6)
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
