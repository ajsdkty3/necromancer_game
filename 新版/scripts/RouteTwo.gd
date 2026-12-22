extends "res://scripts/RouteThree.gd"
## Linear eleven-node run; generated once so revisiting UI never rerolls rewards.
var confidants_purchased := 0
var pending_servant_summon := false

func _init():
	super(2)
	last_stage = 11
	uses_branching_map = false
	route_name = "路线二 · 荒野旅途"

func start_new(seed_value: int = -1):
	super.start_new(seed_value)
	confidants_purchased = 0
	pending_servant_summon = false
	locations.clear()
	visited.clear()
	nodes.clear()
	last_stage = 11
	for depth in range(1,last_stage+1):
		var n := {"kind":"choice","title":"仆从召集","depth":depth}
		if depth in [3,5,7,9,11]:
			n.kind = "battle"
			n.title = "强盗遭遇"
			n.encounters = [{"enemies":generate_enemies(depth)}]
		elif depth == 1:
			n.title = "选择初始种族"
			n.recruit_mode = "opening"
			n.systems = [3]
			var skeletons: Array = SYSTEM_POOLS[3].duplicate()
			shuffle_pool(skeletons)
			var bundle := {}
			for kind in skeletons.slice(0,3): bundle[kind] = 1
			n.offers = [bundle]
		elif depth == 2 or route_rng.randf() < 0.6:
			configure_recruit_node(n,depth == 2 or route_rng.randf() < 0.5)
		else:
			n.kind = "event"
			n.event = "remains"
			n.title = "尸体骰子"
			n.dice = route_rng.randi_range(1,6)
		nodes[str(depth)] = n
	starting_summon_pool = TIER_ONE.duplicate()
	state = "camp"
	battle = null
	return launch()

func shuffle_pool(pool: Array):
	for i in range(pool.size()-1,0,-1):
		var j := route_rng.randi_range(0,i)
		var saved = pool[i]
		pool[i] = pool[j]
		pool[j] = saved

func configure_recruit_node(n: Dictionary, choose_unit: bool):
	n.offers = []
	if choose_unit:
		n.recruit_mode = "choose_unit"
		n.system = route_rng.randi_range(0,SYSTEM_POOLS.size()-1)
		n.title = "随机种族 · 自选兵种"
		for kind in SYSTEM_POOLS[n.system]: n.offers.append({kind:1})
	else:
		n.recruit_mode = "choose_system"
		n.title = "自选种族 · 随机兵种"
		n.systems = range(SYSTEM_POOLS.size())
		for system in n.systems: n.offers.append(system_recruits(system,1))

func encounter_power(depth: int) -> int:
	return depth+(1 if depth <= 5 else (2 if depth <= 9 else 4))

func generate_enemies(depth: int) -> Dictionary:
	var power := encounter_power(depth)
	var count := route_rng.randi_range(maxi(4,ceili(power/3.0)),mini(10,power))
	var tiers: Array = []
	tiers.resize(count)
	tiers.fill(1)
	for extra in power-count:
		var eligible: Array = range(tiers.size()).filter(func(i): return tiers[i] < 3)
		tiers[eligible[route_rng.randi_range(0,eligible.size()-1)]] += 1
	var enemies := {}
	for tier in tiers:
		var pool: Array = ENEMY_POOLS[tier-1]
		var kind: String = pool[route_rng.randi_range(0,pool.size()-1)]
		enemies[kind] = int(enemies.get(kind,0))+1
	return enemies

func choose_followers(index: int) -> bool:
	if state != "choice" or index < 0 or index >= node().offers.size(): return false
	grant_followers(node().offers[index])
	finish_node()
	return true

func finish_node():
	completed = stage
	state = "complete" if stage == last_stage else "camp"

func roll_remains() -> int:
	if state != "event" or node().event != "remains": return 0
	var value: int = node().dice
	corpse_remains += value
	event_result = "掷出%d点，获得%d尸体" % [value,value]
	finish_node()
	return value

func advance():
	if state != "camp" or completed != stage or stage >= last_stage: return null
	stage += 1
	event_result = ""
	return launch()

func summon_pool() -> Array:
	return TIER_ONE.duplicate()

func recruit_with_remains() -> bool:
	if not can_attribute() or pending_servant_summon or corpse_remains < 3: return false
	corpse_remains -= 3
	pending_servant_summon = true
	return true

func choose_recruit_system(system: int) -> bool:
	if not can_attribute() or not pending_servant_summon or system < 0 or system >= SYSTEM_POOLS.size(): return false
	var pool: Array = SYSTEM_POOLS[system]
	var kind: String = pool[route_rng.randi_range(0,pool.size()-1)]
	grant_followers({kind:1})
	pending_servant_summon = false
	return true

func confidant_price() -> int:
	return (confidants_purchased+1)*5

func buy_confidant(kind: String) -> bool:
	if not can_attribute() or kind not in ELITE_TYPES or roster.any(func(m): return m.type == kind) or corpse_remains < confidant_price(): return false
	corpse_remains -= confidant_price()
	pending_acquisitions[kind] = int(pending_acquisitions.get(kind,0))+1
	confidants_purchased += 1
	elite_summon_serial += 1
	var hp: int = definitions[kind].hp
	roster.append({"id":"summoned_%s_%d" % [kind,elite_summon_serial],"type":kind,"hp":hp,"max_hp":hp})
	return true

func corpse_return_value(id: String) -> int:
	var member := trait_member(id)
	if member.is_empty() or member.type == "pale_lady": return 0
	return 5 if is_confidant(member) else int(definitions[member.type].get("tier",1))

func sacrifice_batch_for_elite(_ids: Array, _kind := "revenant") -> bool:
	return false

func claim_ready_elite(_kind: String) -> bool:
	return false
