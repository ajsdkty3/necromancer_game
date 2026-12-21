extends "res://scripts/RouteThree.gd"
## Linear twelve-node run; generated once so revisiting UI never rerolls rewards.
const PART_POOL = ["ghost_head","soul_particle","blood_fang","ghoul_stomach","wooden_shield"]
var confidants_purchased := 0
var pending_servant_summon := false

func _init():
	super(2)
	uses_branching_map = false
	route_name = "路线二 · 荒野旅途"

func start_new(seed_value: int = -1):
	super.start_new(seed_value)
	confidants_purchased = 0
	pending_servant_summon = false
	locations.clear()
	visited.clear()
	nodes.clear()
	var depths: Array = range(4,13)
	shuffle_pool(depths)
	var battles := depths.slice(0,route_rng.randi_range(3,4))
	for depth in range(1,13):
		var n := {"kind":"choice","title":"仆从召集","depth":depth}
		if depth in battles:
			n.kind = "battle"
			n.title = "强盗遭遇"
			n.encounters = [{"enemies":generate_enemies(depth)}]
		elif depth <= 3 or route_rng.randf() < 0.6:
			n.offers = follower_offers(2 if depth <= 3 else 1)
			n.title = "双生召集" if depth <= 3 else "仆从召集"
		else:
			n.kind = "event"
			if route_rng.randf() < 0.5:
				n.event = "parts"
				n.title = "亡灵部件"
				var pool: Array = PART_POOL.duplicate()
				shuffle_pool(pool)
				n.part_offers = pool.slice(0,3)
			else:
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

func follower_offers(count: int) -> Array:
	var pool: Array = TIER_ONE.duplicate()
	shuffle_pool(pool)
	return [{pool[0]:count},{pool[1]:count},{pool[2]:count}]

func generate_enemies(depth: int) -> Dictionary:
	var lower := depth+2-floori(depth/2.0)
	var upper := depth+2+floori(depth/2.0)
	var totals: Array = []
	for count in range(6,11):
		for power in range(maxi(count,lower),mini(3*count,upper)+1):
			totals.append([count,power])
	var selected: Array = totals[route_rng.randi_range(0,totals.size()-1)]
	var tiers: Array = []
	tiers.resize(selected[0])
	tiers.fill(1)
	for extra in int(selected[1])-int(selected[0]):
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

func choose_part(index: int) -> bool:
	if state != "event" or node().event != "parts" or index < 0 or index >= node().part_offers.size(): return false
	var part: String = node().part_offers[index]
	unequipped_parts.append(part)
	event_result = "获得"+str(Traits.EFFECTS[part].name)
	finish_node()
	return true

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
	confidants_purchased += 1
	elite_summon_serial += 1
	var hp: int = definitions[kind].hp
	roster.append({"id":"summoned_%s_%d" % [kind,elite_summon_serial],"type":kind,"hp":hp,"max_hp":hp,"parts":[]})
	return true

func corpse_return_value(id: String) -> int:
	var member := trait_member(id)
	if member.is_empty() or member.type == "pale_lady": return 0
	return 5 if is_confidant(member) else int(definitions[member.type].get("tier",1))+1

func sacrifice_batch_for_elite(_ids: Array, _kind := "revenant") -> bool:
	return false

func claim_ready_elite(_kind: String) -> bool:
	return false
