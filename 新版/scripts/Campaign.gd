extends RefCounted
## 路线与队伍状态；战斗UI只提交结算、收编、前进请求。
const ELITE_SACRIFICE_COST := 5
const FORMATION_COLUMNS := 12
const DEPLOYMENT_LIMITS := [9,3]
const LAST_STAGE := 11
const CEMETERY_STAGES := [] # Retired; no cemetery nodes on this route.
const Traits = preload("res://scripts/SacrificeTraits.gd")
const ELITE_TYPES = ["revenant","vlad","kane","hans","lucas","elizabeth","silas"]
const Rules = preload("res://scripts/Rules.gd")
var route_id := 1
var route_name := "路线一"
var last_stage := LAST_STAGE
var stage := 1
var completed := 0
var roster: Array = []
var formation: Dictionary = {}
var reserve_placement: Dictionary = {}
var state := "idle" # choice / relic / shop / camp / battle / reward / complete / defeated
var nodes: Dictionary
var relic_definitions: Dictionary
var relics: Array = []
var resurrection_limit := 0
var resurrection_progress := 0
var pending_relic := ""
var shop_bought: Array = []
var reward_serial := 0
var last_reward: Dictionary = {}
var last_evolutions: Array = []
var checkpoint: Array = []
var elite_sacrifice_progress := 0
var elite_summon_serial := 0
var definitions: Dictionary
var battle
var encounter_pools: Array
var encounters: Dictionary = {}
var battle_seeds: Dictionary = {}
var route_rng := RandomNumberGenerator.new()
const TIER_ONE = ["zombie","ghoul","bloodkin","wraith","skeleton","skull","abomination","maggot"]

func _init(selected_route := 1):
	route_id = selected_route
	route_name = "路线二" if route_id == 2 else "路线一"
	nodes = JSON.parse_string(FileAccess.get_file_as_string("res://data/route_two.json" if route_id == 2 else "res://data/route_one.json"))
	last_stage = nodes.size()
	relic_definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/relics.json"))
	encounter_pools = []
	for key in nodes:
		if nodes[key].kind == "battle": encounter_pools.append({"from":int(key),"to":int(key),"encounters":nodes[key].encounters})
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))

func start_new(seed_value: int = -1):
	if seed_value < 0: route_rng.randomize()
	else: route_rng.seed = seed_value
	if route_id == 2:
		for key in nodes:
			if nodes[key].get("random_tier_one",false):
				nodes[key].offers = []
				while nodes[key].offers.size() < (2 if int(key) == 1 else 3):
					var bundle := {}
					for i in 2:
						var kind: String = TIER_ONE[route_rng.randi_range(0,TIER_ONE.size()-1)]
						bundle[kind] = int(bundle.get(kind,0))+1
					if bundle not in nodes[key].offers: nodes[key].offers.append(bundle)
	formation.clear()
	reserve_placement.clear()
	encounters.clear()
	battle_seeds.clear()
	stage = 1
	completed = 0
	relics.clear()
	resurrection_limit = 0
	resurrection_progress = 0
	pending_relic = ""
	shop_bought.clear()
	reward_serial = 0
	last_reward.clear()
	last_evolutions.clear()
	elite_sacrifice_progress = 0
	elite_summon_serial = 0
	var lady_hp := int(definitions.pale_lady.hp)
	roster = [{"id":"pale_lady","type":"pale_lady","hp":lady_hp,"max_hp":lady_hp}]
	state = "camp"
	return launch()

func pool_for(node: int) -> Array:
	for pool in encounter_pools:
		if node >= int(pool.from) and node <= int(pool.to): return pool.encounters
	return []

func current_encounter() -> Dictionary:
	return encounters.get(stage,{})

func encounter_label(encounter: Dictionary) -> String:
	var parts: Array = []
	for archetype in encounter.get("enemies",{}):
		parts.append("%d%s" % [encounter.enemies[archetype],definitions[archetype].name])
	return "、".join(parts)

func deployment_cells(front: int, rows: int, toward: int, count: int) -> Array:
	var slots: Array = []
	var order: Array = range(rows)
	order.sort_custom(func(a,b): return absi(a-rows/2) < absi(b-rows/2) if absi(a-rows/2) != absi(b-rows/2) else a < b)
	for column in range(ceili(float(count)/rows)):
		for y in order:
			slots.append([front+column*toward,y])
	return slots

static func formation_row(member: Dictionary) -> int:
	return 0 if str(member.type).begins_with("hollow_") else 1

func formation_slots() -> Array:
	var rows := [[],[]]
	# Reserve slots are not the board height. Center default deployments on
	# the actual battlefield, expanding only for large armies or manual slots.
	var board_rows := FORMATION_COLUMNS
	for member in roster:
		board_rows = maxi(board_rows,int(formation.get(member.id,-1))+1)
	var default_slots := deployment_cells(0,board_rows,0,1)
	for column in range(board_rows,FORMATION_COLUMNS): default_slots.append([0,column])
	for row in rows:
		row.resize(FORMATION_COLUMNS)
		row.fill("")
	# Reserve the protagonist's place before filling other elite slots.
	for member in roster:
		if member.type != "pale_lady": continue
		var column: int = int(formation.get(member.id,-1))
		if column < 0 or column >= FORMATION_COLUMNS: column = int(default_slots[0][1])
		rows[1][column] = member.id
	for member in roster:
		var row := formation_row(member)
		var column := int(formation.get(member.id,-1))
		if row >= 0 and column >= 0 and column < FORMATION_COLUMNS and rows[row][column] == "" and rows[row].count("") > FORMATION_COLUMNS-DEPLOYMENT_LIMITS[row]:
			rows[row][column] = member.id
	# Automatic servants fill both outer wings, leaving a three-slot corridor.
	# Explicit player placements above remain authoritative.
	var center := int(default_slots[0][1])
	var servant_slots: Array = []
	for offset in range(ceili(FORMATION_COLUMNS/2.0)):
		for column in [offset,FORMATION_COLUMNS-1-offset]:
			if absi(column-center) > 1: servant_slots.append([0,column])
	for row in [1,0]:
		for member in roster:
			if formation_row(member) != row or formation.has(member.id) or member.id in rows[row]: continue
			if rows[row].count("") <= FORMATION_COLUMNS-DEPLOYMENT_LIMITS[row]: continue
			for slot in (servant_slots if row == 0 else default_slots):
				if slot[1] >= FORMATION_COLUMNS: continue
				if rows[row][slot[1]] == "":
					rows[row][slot[1]] = member.id
					break
	return rows

func formation_positions() -> Dictionary:
	var positions := {}
	var slots := formation_slots()
	for row in 2:
		for column in FORMATION_COLUMNS:
			var id: String = slots[row][column]
			if id != "": positions[id] = [5 if row == 0 else 3,column + (1 if route_id >= 2 else 0)]
	return positions

func can_edit_formation() -> bool:
	return state in ["camp","choice","relic","shop","map","event"] or (state == "battle" and battle != null and battle.history.is_empty() and battle.round_number == 1 and battle.winner == "")

func save_formation_slots(slots: Array):
	formation.clear()
	for member in roster: formation[member.id] = -1
	for row in 2:
		for i in FORMATION_COLUMNS:
			if slots[row][i] != "": formation[slots[row][i]] = i

func move_formation_member(id: String, row: int, column: int) -> bool:
	if not can_edit_formation() or row < 0 or row >= 2 or column < 0 or column >= FORMATION_COLUMNS: return false
	var member := trait_member(id)
	if member.is_empty() or formation_row(member) != row: return false
	var slots := formation_slots()
	var previous: int = slots[row].find(id)
	if previous == column: return false
	if previous < 0 and trait_member(str(slots[row][column])).get("type","") == "pale_lady": return false
	if previous < 0 and slots[row][column] == "" and slots[row].count("") <= FORMATION_COLUMNS-DEPLOYMENT_LIMITS[row]: return false
	if previous >= 0:
		slots[row][previous] = slots[row][column]
	else:
		var reserves := reserve_slots()
		var reserve_index := reserves.find(id)
		reserves[reserve_index] = slots[row][column]
		save_reserve_slots(reserves)
	slots[row][column] = id
	save_formation_slots(slots)
	return true

func reserve_slots() -> Array:
	var members := reserve_members()
	var slots := []
	slots.resize(maxi(16,members.size()+1))
	slots.fill("")
	var unplaced := []
	for member in members:
		var index: int = reserve_placement.get(member.id,-1)
		if index < 0:
			unplaced.append(member.id)
			continue
		while index >= slots.size(): slots.append("")
		slots[index] = member.id
	var next := 0
	for id in unplaced:
		while slots[next] != "": next += 1
		slots[next] = id
	return slots

func save_reserve_slots(slots: Array):
	reserve_placement.clear()
	for index in slots.size():
		if slots[index] != "": reserve_placement[slots[index]] = index

func bench_member(id: String, target := -1) -> bool:
	if trait_member(id).get("type","") == "pale_lady": return false
	if not can_edit_formation(): return false
	var member := trait_member(id)
	if member.is_empty(): return false
	var reserves := reserve_slots()
	if target == -1: target = reserves.find("")
	if target < 0 or target >= reserves.size(): return false
	var displaced: String = reserves[target]
	var previous_reserve := reserves.find(id)
	if previous_reserve == target: return false
	if previous_reserve >= 0:
		reserves[previous_reserve] = displaced
	else:
		var slots := formation_slots()
		var row := formation_row(member)
		var previous: int = slots[row].find(id)
		if previous < 0: return false
		if displaced != "" and formation_row(trait_member(displaced)) != row: return false
		if displaced == "" and formation_positions().size() <= 1: return false
		slots[row][previous] = displaced
		save_formation_slots(slots)
	reserves[target] = id
	save_reserve_slots(reserves)
	return true

func reserve_members() -> Array:
	var deployed := formation_positions()
	return roster.filter(func(member): return not deployed.has(member.id))

func scattered_bandit_deployment(enemies: Dictionary, rows: int, seed_value: int) -> Array:
	var deployment_rng := RandomNumberGenerator.new()
	deployment_rng.seed = seed_value
	var groups: Array = [[],[]]
	for archetype in enemies:
		var group := 1 if int(definitions[archetype].get("ranged_range",0)) > 0 else 0
		for number in int(enemies[archetype]):
			groups[group].append({"id":"%s_%d" % [archetype,number],"name":definitions[archetype].name,"type":archetype,"team":"human","faction":"bandit"})
	var deployed: Array = []
	for group in 2:
		var members: Array = groups[group]
		# 独立部署随机源：重试站位固定，不影响战斗与奖励随机数。
		for i in range(members.size()-1,0,-1):
			var other := deployment_rng.randi_range(0,i)
			var saved = members[i]
			members[i] = members[other]
			members[other] = saved
		var columns := [0,1,2]
		for i in range(2,0,-1):
			var other := deployment_rng.randi_range(0,i)
			var saved = columns[i]
			columns[i] = columns[other]
		var available: Array = [[],[],[]]
		for column in 3:
			for y in rows:
				available[column].append({"y":y,"score":absf(y-(rows-1)*0.5)*0.6+deployment_rng.randf_range(0,2.5)})
			available[column].sort_custom(func(a,b): return a.score < b.score)
		for i in members.size():
			var column: int = columns[i%3]
			var slot: Dictionary = available[column].pop_front()
			members[i].position = [13+group*3+column,int(slot.y)]
			deployed.append(members[i])
	return deployed

func launch():
	if state != "camp" or stage > last_stage or roster.is_empty(): return null
	if node().kind != "battle":
		battle = null
		state = node().kind
		return null
	if not encounters.has(stage):
		var pool := pool_for(stage)
		encounters[stage] = pool[route_rng.randi_range(0,pool.size()-1)].duplicate(true)
	if not battle_seeds.has(stage): battle_seeds[stage] = route_rng.randi()
	checkpoint = roster.duplicate(true)
	var encounter := current_encounter()
	var positions_by_id := formation_positions()
	if positions_by_id.is_empty():
		# A payment can consume all deployed followers while the Lady is benched.
		var fallback: Dictionary = trait_member("pale_lady")
		if fallback.is_empty(): fallback = roster[0]
		formation.erase(fallback.id)
		positions_by_id = formation_positions()
	var rows := 15 if route_id >= 2 else 10
	for position in positions_by_id.values():
		rows = maxi(rows,int(position[1])+1)
	var entries: Array = []
	for member in roster:
		if not positions_by_id.has(member.id): continue
		var is_automatic := formation_row(member) != 1
		entries.append({"id":member.id,"name":definitions[member.type].name,"type":member.type,"team":"undead","position":positions_by_id[member.id],"autonomous":is_automatic,"growth_hits":int(member.get("growth_hits",0)),"damage_bonus":int(member.get("damage_bonus",0)),"sacrifice_traits":member.get("sacrifice_traits",[]).duplicate()})
	if route_id >= 2:
		entries.append_array(scattered_bandit_deployment(encounter.enemies,rows,int(battle_seeds[stage])))
	else:
		var enemy_count := 0
		for value in encounter.enemies.values(): enemy_count += int(value)
		var positions := deployment_cells(13,rows,1,enemy_count)
		var index := 0
		for archetype in encounter.enemies:
			for number in int(encounter.enemies[archetype]):
				entries.append({"id":"%s_%d" % [archetype,number],"name":definitions[archetype].name,"type":archetype,"team":"human","faction":"bandit","position":positions[index]})
				index += 1
	var setup := {"name":"%s · 第%d节点 · %s" % [route_name,stage,encounter_label(encounter)],"width":20 if route_id >= 2 else 24,"height":rows,"seed":battle_seeds[stage],"obstacles":[],"units":entries,"relics":relics.duplicate(),"resurrection_limit":resurrection_limit}
	battle = Rules.new(int(battle_seeds[stage]),true,1,setup)
	for member in roster:
		var unit: Dictionary = battle.unit(member.id)
		if unit.is_empty(): continue
		unit.hp = member.max_hp
		unit.max_hp = member.max_hp
	state = "battle"
	return battle

func resolve(result) -> bool:
	if state != "battle" or result != battle or result.winner == "": return false
	# Battle casualties never remove roster members; corpses are not extra followers.
	# Retain reserves; only update the members who actually participated.
	for u in result.units:
		if not u.corpse and u.team == "undead" and not u.get("temporary",false):
			var permanent_hp := int(u.max_hp)-int(u.get("blessing",0))-int(u.get("devour_growth",0))
			var updated := {"id":u.id,"type":u.type,"hp":permanent_hp,"max_hp":permanent_hp,"growth_hits":int(u.get("growth_hits",0)),"damage_bonus":int(u.get("damage_bonus",0)),"sacrifice_traits":u.get("sacrifice_traits",[]).duplicate()}
			var member := trait_member(str(u.id))
			if member.is_empty(): roster.append(updated)
			else: member.merge(updated,true)
	if result.winner != "undead":
		state = "defeated"
		return true
	last_evolutions.clear()
	for member in roster:
		var d: Dictionary = definitions[member.type]
		if d.has("evolve_to") and int(member.get("growth_hits",0)) >= int(d.evolve_hits):
			last_evolutions.append("%s → %s" % [d.name,definitions[d.evolve_to].name])
			member.type = d.evolve_to
			member.growth_hits = 0
			member.max_hp = int(definitions[member.type].hp)+Traits.hp_bonus(member.get("sacrifice_traits",[]))
			member.hp = member.max_hp
	last_reward = current_encounter().get("reward",{}).duplicate(true)
	if int(node().get("random_recruits",0)) > 0:
		last_reward = {}
		var candidates: Array = result.setup.units.filter(func(u): return u.team == "human" and definitions.has("hollow_"+str(u.type)))
		for i in mini(int(node().random_recruits),candidates.size()):
			var index := route_rng.randi_range(0,candidates.size()-1)
			if route_id == 3 and i == 0 and stage >= 9:
				var guaranteed: Array = []
				for j in candidates.size():
					if (candidates[j].type == "gor" if stage == 12 else candidates[j].type in ["brute","executioner","headhunter"]): guaranteed.append(j)
				if not guaranteed.is_empty(): index = guaranteed[route_rng.randi_range(0,guaranteed.size()-1)]
			var kind: String = candidates[index].type
			candidates.remove_at(index)
			last_reward[kind] = int(last_reward.get(kind,0))+1
	if node().get("no_rewards",false): last_reward.clear()
	elif "soul_talisman" in relics: last_reward.zombie = int(last_reward.get("zombie",0))+1
	grant_followers(last_reward)
	completed = stage
	state = "reward"
	return true

func confirm_rewards() -> bool:
	if state != "reward": return false
	state = "complete" if stage == last_stage else "camp"
	return true

func member_definition(member: Dictionary) -> Dictionary:
	return Rules.effective_definition(definitions,member)

func advance():
	if state == "shop": completed = stage
	if pending_relic != "" or state not in ["camp","shop"] or completed != stage or stage >= last_stage: return null
	stage += 1
	state = "camp"
	return launch()

func retry():
	if state not in ["battle","defeated"]: return null
	roster = checkpoint.duplicate(true)
	state = "camp"
	return launch()

func trait_member(id: String) -> Dictionary:
	for member in roster:
		if member.id == id: return member
	return {}

func can_attribute() -> bool:
	return state in ["camp","choice","relic","shop","map","event"] and pending_relic == ""

func resurrection_upgrade_cost() -> int:
	return resurrection_limit + 1 - resurrection_progress

func can_upgrade_resurrection(ids: Array) -> bool:
	if not can_attribute() or not valid_payment(ids,resurrection_upgrade_cost()): return false
	return ids.all(func(id): return formation_row(trait_member(id)) == 0)

func upgrade_resurrection(ids: Array) -> bool:
	if not can_upgrade_resurrection(ids): return false
	consume_payment(ids)
	add_resurrection_progress(ids.size())
	return true

func sacrifice_for_elite(id: String) -> bool:
	return sacrifice_batch_for_elite([id])

func can_sacrifice_for_elite(ids: Array, kind := "revenant") -> bool:
	if route_id == 3 and (elite_sacrifice_progress >= 5 or ids.size() > 5-elite_sacrifice_progress): return false
	if kind not in ELITE_TYPES or roster.any(func(m): return m.type == kind): return false
	return can_attribute() and ids.size() in range(1,ELITE_SACRIFICE_COST+1) and valid_payment(ids,ids.size())

func sacrifice_batch_for_elite(ids: Array, kind := "revenant") -> bool:
	if not can_sacrifice_for_elite(ids,kind): return false
	consume_payment(ids)
	elite_sacrifice_progress += ids.size()
	if elite_sacrifice_progress >= ELITE_SACRIFICE_COST:
		elite_sacrifice_progress -= ELITE_SACRIFICE_COST
		elite_summon_serial += 1
		var summoned_id := "summoned_%s_%d" % [kind,elite_summon_serial]
		while not trait_member(summoned_id).is_empty():
			elite_summon_serial += 1
			summoned_id = "summoned_%s_%d" % [kind,elite_summon_serial]
		var health := int(definitions[kind].hp)
		roster.append({"id":summoned_id,"type":kind,"hp":health,"max_hp":health,"sacrifice_traits":[]})
	return true

func attribute(donor_id: String, recipient_id: String, replace_slot := -1) -> bool:
	if not can_attribute() or donor_id == recipient_id: return false
	var donor := trait_member(donor_id)
	var recipient := trait_member(recipient_id)
	if donor.is_empty() or recipient.is_empty() or donor.type == "pale_lady": return false
	var source := Traits.source(str(donor.type))
	if not Traits.EFFECTS.has(source): return false
	var slots: Array = recipient.get("sacrifice_traits",[]).duplicate()
	if replace_slot < -1 or replace_slot >= slots.size(): return false
	if replace_slot == -1 and slots.size() >= Traits.capacity(recipient): return false
	var previous_hp := Traits.hp_bonus(slots)
	if replace_slot >= 0: slots[replace_slot] = source
	else: slots.append(source)
	var delta := Traits.hp_bonus(slots)-previous_hp
	recipient.sacrifice_traits = slots
	recipient.max_hp = maxi(1,int(recipient.max_hp)+delta)
	recipient.hp = clampi(int(recipient.hp)+delta,1,int(recipient.max_hp))
	roster = roster.filter(func(member): return member.id != donor_id)
	formation.erase(donor_id)
	return true

func node() -> Dictionary:
	return nodes.get(str(stage),{})

func bundle_label(bundle: Dictionary) -> String:
	var parts: Array = []
	for kind in bundle:
		var d: Dictionary = definitions.get("hollow_"+kind,definitions.get(kind,{}))
		parts.append("%d%s" % [bundle[kind],d.get("name",kind)])
	return "、".join(parts)

func grant_followers(bundle: Dictionary):
	for kind in bundle:
		var type: String = "hollow_"+str(kind)
		var d: Dictionary = definitions[type]
		for i in int(bundle[kind]):
			reward_serial += 1
			roster.append({"id":"reward_%d" % reward_serial,"type":type,"hp":int(d.hp),"max_hp":int(d.hp),"sacrifice_traits":[]})

func choose_followers(index: int) -> bool:
	if state not in ["choice","relic"] or pending_relic != "": return false
	var offers: Array = node().get("offers",[])
	if index < 0 or index >= offers.size(): return false
	grant_followers(offers[index])
	completed = stage
	state = "camp"
	return true

func valid_payment(ids: Array, count: int = 3) -> bool:
	if ids.size() != count: return false
	var seen := {}
	for id in ids:
		var member := trait_member(str(id))
		if member.is_empty() or member.type == "pale_lady" or seen.has(id): return false
		seen[id] = true
	return true

func consume_payment(ids: Array):
	roster = roster.filter(func(m): return m.id not in ids)
	for id in ids: formation.erase(id)

func buy(kind: String, ids: Array) -> bool:
	if state != "shop" or kind not in node().goods or kind in shop_bought or not valid_payment(ids): return false
	consume_payment(ids)
	shop_bought.append(kind)
	grant_followers({kind:1})
	return true

func sacrifice_for_relic(ids: Array) -> bool:
	if state != "relic" or pending_relic != "" or not valid_payment(ids): return false
	var pool: Array = relic_definitions.keys().filter(func(key): return key not in relics)
	if pool.is_empty(): pool = relic_definitions.keys()
	consume_payment(ids)
	pending_relic = pool[route_rng.randi_range(0,pool.size()-1)]
	if relics.size() < 3: accept_relic()
	return true

func accept_relic(discard := "") -> bool:
	if state != "relic" or pending_relic == "": return false
	if relics.size() >= 3:
		if discard == "incoming":
			pending_relic = ""
		elif discard in relics:
			if pending_relic in relics and pending_relic != discard: return false
			relics.erase(discard)
		else: return false
	if pending_relic != "" and pending_relic not in relics: relics.append(pending_relic)
	pending_relic = ""
	completed = stage
	state = "camp"
	return true

func add_resurrection_progress(amount: int):
	resurrection_progress += maxi(0,amount)
	while resurrection_progress >= resurrection_limit+1:
		resurrection_progress -= resurrection_limit+1
		resurrection_limit += 1

func claim_ready_elite(kind: String) -> bool:
	if not can_attribute() or elite_sacrifice_progress < 5 or kind not in ELITE_TYPES or roster.any(func(m): return m.type == kind): return false
	elite_sacrifice_progress = 0
	elite_summon_serial += 1
	var health := int(definitions[kind].hp)
	roster.append({"id":"summoned_%s_%d" % [kind,elite_summon_serial],"type":kind,"hp":health,"max_hp":health,"sacrifice_traits":[]})
	return true
