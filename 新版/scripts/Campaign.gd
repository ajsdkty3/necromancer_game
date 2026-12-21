extends RefCounted
## 路线与队伍状态；战斗UI只提交结算、收编、前进请求。
const ELITE_SACRIFICE_COST := 10
const ACTIVE_FOLLOWER_LIMIT := 6
const CORPSE_UPGRADES := {"hp":[10,10,10],"damage":[10,10,10],"ap":[15,15]}
const FORMATION_COLUMNS := 13
var formation_columns := 8
var unified_formation := true
const DEPLOYMENT_LIMITS := [9,3]
var formation_limits: Array = DEPLOYMENT_LIMITS.duplicate()
const ALLY_REAR_COLUMN := 3
const ALLY_FRONT_COLUMN := 5
const BANDIT_FRONT_COLUMN := 13
const BANDIT_GROUP_WIDTH := 3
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
var skeleton_summons := 0
var battle_summon_type := "hollow_skeleton_sword"
var corpse_summon_type := "hollow_skeleton_sword"
var unequipped_parts: Array = []
var part_placement: Dictionary = {}
var starting_summon_pool: Array = []
var pending_relic := ""
var shop_bought: Array = []
var reward_serial := 0
var corpse_remains := 0
var last_corpse_remains := 0
var last_evolutions: Array = []
var elite_sacrifice_progress := 0
var elite_summon_serial := 0
var definitions: Dictionary
var battle
var encounter_pools: Array
var encounters: Dictionary = {}
var battle_seeds: Dictionary = {}
var route_rng := RandomNumberGenerator.new()
const TIER_ONE = ["zombie","ghoul","bloodkin","wraith","skeleton","skeleton_bow","skeleton_spear","skeleton_sword","skeleton_hammer","skeleton_chain","skull","abomination","maggot"]

var uses_branching_map := false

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
	skeleton_summons = 0
	battle_summon_type = "hollow_skeleton_sword"
	corpse_summon_type = "hollow_skeleton_sword"
	unequipped_parts.clear()
	part_placement.clear()
	starting_summon_pool.clear()
	pending_relic = ""
	shop_bought.clear()
	reward_serial = 0
	corpse_remains = 0
	last_corpse_remains = 0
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

static func is_confidant(member: Dictionary) -> bool:
	return member.get("type","") != "pale_lady" and formation_row(member) == 1

func deployment_limit(row: int) -> int:
	return int(formation_limits[row]) + int(row == 1 and roster.any(func(m): return m.type == "pale_lady"))

static func formation_row(member: Dictionary) -> int:
	return int(member.get("formation_rank",0 if str(member.type).begins_with("hollow_") else 1))

func formation_slots() -> Array:
	if unified_formation: return unified_formation_slots()
	var rows := [[],[]]
	# Reserve slots are not the board height. Center default deployments on
	# the actual battlefield, expanding only for large armies or manual slots.
	var board_rows := formation_columns
	for member in roster:
		board_rows = maxi(board_rows,int(formation.get(member.id,-1))+1)
	var default_slots := deployment_cells(0,board_rows,0,1)
	for column in range(board_rows,formation_columns): default_slots.append([0,column])
	for row in rows:
		row.resize(formation_columns)
		row.fill("")
	# Reserve the protagonist's place before filling other elite slots.
	for member in roster:
		if member.type != "pale_lady": continue
		var column: int = int(formation.get(member.id,-1))
		if column < 0 or column >= formation_columns: column = int(default_slots[0][1])
		rows[1][column] = member.id
	for member in roster:
		var row := formation_row(member)
		var column := int(formation.get(member.id,-1))
		if row >= 0 and column >= 0 and column < formation_columns and rows[row][column] == "" and rows[row].count("") > formation_columns-deployment_limit(row):
			rows[row][column] = member.id
	# Alternate from the inside of the wings outward, reserving slots 6–8.
	var servant_slots: Array = []
	for offset in 5:
		servant_slots.append([0,4-offset])
		servant_slots.append([0,8+offset])
	for row in [1,0]:
		for member in roster:
			if formation_row(member) != row or formation.has(member.id) or member.id in rows[row]: continue
			if rows[row].count("") <= formation_columns-deployment_limit(row): continue
			for slot in (servant_slots if row == 0 else default_slots):
				if slot[1] >= formation_columns: continue
				if rows[row][slot[1]] == "":
					rows[row][slot[1]] = member.id
					break
	return rows

func formation_row_order() -> Array:
	return [0,2,1] if route_id == 2 and unified_formation else [0,1]

func formation_row_label(row: int) -> String:
	return ["前排","后排","中排"][row]

func unified_formation_slots() -> Array:
	var rows := [[],[],[]] if route_id == 2 else [[],[]]
	for row in rows:
		row.resize(formation_columns)
		row.fill("")
	var protagonist := trait_member("pale_lady")
	if not protagonist.is_empty():
		var place := clampi(int(formation.get("pale_lady",formation_columns+3)),0,rows.size()*formation_columns-1)
		rows[place/formation_columns][place%formation_columns] = "pale_lady"
	var deployed := 0
	for member in roster:
		if member.type == "pale_lady" or deployed >= ACTIVE_FOLLOWER_LIMIT: continue
		var place := int(formation.get(member.id,-1))
		if place < 0 or place >= rows.size()*formation_columns: continue
		var row := place/formation_columns
		var column := place%formation_columns
		if rows[row][column] != "": continue
		rows[row][column] = member.id
		deployed += 1
	for member in roster:
		if deployed >= ACTIVE_FOLLOWER_LIMIT: break
		if member.type == "pale_lady" or formation.has(member.id): continue
		var row := formation_row(member)
		for column in [3,4,2,5,1,6,0,7]:
			if rows[row][column] != "": continue
			rows[row][column] = member.id
			deployed += 1
			break
	return rows

func formation_positions() -> Dictionary:
	var positions := {}
	var slots := formation_slots()
	for row in slots.size():
		for column in formation_columns:
			var id: String = slots[row][column]
			if id != "":
				var x: int = [3,1,2][row] if route_id == 2 else (ALLY_FRONT_COLUMN if row == 0 else ALLY_REAR_COLUMN)
				positions[id] = [x,column + (1 if route_id >= 2 else 0)]
	return positions

func can_edit_formation() -> bool:
	return state in ["camp","choice","relic","shop","map","event"] or (state == "battle" and battle != null and battle.history.is_empty() and battle.round_number == 1 and battle.winner == "")

func save_formation_slots(slots: Array):
	formation.clear()
	for member in roster: formation[member.id] = -1
	for row in slots.size():
		for i in formation_columns:
			if slots[row][i] != "": formation[slots[row][i]] = i+row*formation_columns if unified_formation else i

func move_formation_member(id: String, row: int, column: int) -> bool:
	if not can_edit_formation() or row < 0 or row >= formation_row_order().size() or column < 0 or column >= formation_columns: return false
	var member := trait_member(id)
	if member.is_empty() or (not unified_formation and formation_row(member) != row): return false
	var slots := formation_slots()
	var from_row := row
	for candidate in slots.size():
		if id in slots[candidate]: from_row = candidate
	var previous: int = slots[from_row].find(id)
	if from_row == row and previous == column: return false
	if previous < 0 and trait_member(str(slots[row][column])).get("type","") == "pale_lady": return false
	if previous < 0 and slots[row][column] == "":
		if unified_formation:
			if formation_positions().size()-int(not trait_member("pale_lady").is_empty()) >= ACTIVE_FOLLOWER_LIMIT: return false
		elif slots[row].count("") <= formation_columns-deployment_limit(row): return false
	if previous >= 0:
		slots[from_row][previous] = slots[row][column]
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
		for candidate in slots.size():
			if id in slots[candidate]: row = candidate
		var previous: int = slots[row].find(id)
		if previous < 0: return false
		if not unified_formation and displaced != "" and formation_row(trait_member(displaced)) != row: return false
		if displaced == "" and formation_positions().size() <= 1: return false
		slots[row][previous] = displaced
		save_formation_slots(slots)
	reserves[target] = id
	save_reserve_slots(reserves)
	return true

func reserve_members() -> Array:
	var deployed := formation_positions()
	return roster.filter(func(member): return not deployed.has(member.id))

func bandit_front_column() -> int:
	return 10 if route_id == 2 else BANDIT_FRONT_COLUMN

func scattered_bandit_deployment(enemies: Dictionary, rows: int, seed_value: int) -> Array:
	if route_id == 2: return compact_bandit_deployment(enemies,rows,seed_value)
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
			if members[i].type == "butcher" and not available[1].is_empty(): column = 1
			if available[column].is_empty():
				for candidate in columns:
					if available[candidate].is_empty(): continue
					column = candidate
					break
			var slot: Dictionary = available[column].pop_front()
			members[i].position = [bandit_front_column()+group*BANDIT_GROUP_WIDTH+column,int(slot.y)]
			deployed.append(members[i])
	return deployed

func configure_battle_terrain(_setup: Dictionary):
	pass

func launch():
	if state != "camp" or stage > last_stage or trait_member("pale_lady").is_empty(): return null
	if node().kind != "battle":
		battle = null
		state = node().kind
		return null
	if not encounters.has(stage):
		var pool := pool_for(stage)
		encounters[stage] = pool[route_rng.randi_range(0,pool.size()-1)].duplicate(true)
	if not battle_seeds.has(stage): battle_seeds[stage] = route_rng.randi()
	var encounter := current_encounter()
	var positions_by_id := formation_positions()
	var rows := 15 if route_id >= 3 else 10
	for position in positions_by_id.values():
		rows = maxi(rows,int(position[1])+1)
	var entries: Array = []
	for member in roster:
		if not positions_by_id.has(member.id): continue
		var entry := {"id":member.id,"name":definitions[member.type].name,"type":member.type,"team":"undead","position":positions_by_id[member.id],"autonomous":false,"growth_hits":int(member.get("growth_hits",0)),"damage_bonus":int(member.get("damage_bonus",0)),"ap_bonus":int(member.get("ap_bonus",0)),"sacrifice_traits":equipped_parts(member).filter(func(part): return part != null)}
		if member.type == "pale_lady":
			entry.skeleton_summons_left = skeleton_summons
			entry.battle_summon_type = battle_summon_type
			entry.corpse_summon_type = corpse_summon_type
		entries.append(entry)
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
	var setup := {"name":"%s · 第%d节点 · %s" % [route_name,stage,encounter_label(encounter)],"width":14 if route_id == 2 else (20 if route_id >= 3 else 24),"height":rows,"seed":battle_seeds[stage],"obstacles":[],"units":entries,"relics":relics.duplicate()}
	configure_battle_terrain(setup)
	battle = Rules.new(int(battle_seeds[stage]),true,1,setup)
	for member in roster:
		var unit: Dictionary = battle.unit(member.id)
		if unit.is_empty(): continue
		unit.hp = member.max_hp
		unit.max_hp = member.max_hp
	state = "battle"
	return battle

func remove_battle_casualties(result):
	var casualties: Array = []
	for u in result.units:
		if u.team == "undead" and not u.alive and not u.corpse and not u.get("temporary",false):
			casualties.append(u.id)
	consume_payment(casualties)

func resolve(result) -> bool:
	if state != "battle" or result != battle or result.winner == "": return false
	sync_summons(result)
	remove_battle_casualties(result)
	for u in result.units:
		if u.alive and not u.corpse and u.team == "undead" and not u.get("temporary",false):
			var permanent_hp := int(u.max_hp)-int(u.get("blessing",0))-int(u.get("devour_growth",0))
			var updated := {"id":u.id,"type":u.type,"hp":permanent_hp,"max_hp":permanent_hp,"growth_hits":int(u.get("growth_hits",0)),"damage_bonus":int(u.get("damage_bonus",0)),"sacrifice_traits":u.get("sacrifice_traits",[]).duplicate()}
			var member := trait_member(str(u.id))
			if member.is_empty(): roster.append(updated)
			else: member.merge(updated,true)
	last_corpse_remains = 0
	if result.winner != "undead":
		state = "defeated"
		return true
	last_corpse_remains = result.earned_corpse_remains()
	corpse_remains += last_corpse_remains
	last_evolutions.clear()
	for member in roster:
		var d: Dictionary = definitions[member.type]
		if d.has("evolve_to") and int(member.get("growth_hits",0)) >= int(d.evolve_hits):
			last_evolutions.append("%s → %s" % [d.name,definitions[d.evolve_to].name])
			member.type = d.evolve_to
			member.growth_hits = 0
			member.max_hp = int(definitions[member.type].hp)+Traits.hp_bonus(equipped_parts(member))
			member.hp = member.max_hp
	completed = stage
	state = "reward"
	return true

func confirm_rewards() -> bool:
	if state != "reward": return false
	state = "complete" if stage == last_stage else "camp"
	return true

func member_definition(member: Dictionary) -> Dictionary:
	var effective := member.duplicate()
	if member.type == "pale_lady":
		effective.skeleton_summons_left = skeleton_summons
		effective.battle_summon_type = battle_summon_type
		effective.corpse_summon_type = corpse_summon_type
	effective.sacrifice_traits = equipped_parts(member).filter(func(part): return part != null)
	return Rules.effective_definition(definitions,effective)

func advance():
	if state == "shop": completed = stage
	if pending_relic != "" or state not in ["camp","shop"] or completed != stage or stage >= last_stage: return null
	stage += 1
	state = "camp"
	return launch()

func retry():
	if state not in ["battle","defeated"]: return null
	if state == "battle":
		sync_summons(battle)
		remove_battle_casualties(battle)
	if trait_member("pale_lady").is_empty():
		state = "defeated"
		return null
	state = "camp"
	return launch()

func trait_member(id: String) -> Dictionary:
	for member in roster:
		if member.id == id: return member
	return {}

func can_attribute() -> bool:
	return state in ["camp","choice","relic","shop","map","event"] and pending_relic == ""

func equipped_parts(member: Dictionary) -> Array:
	return member.get("parts",member.get("sacrifice_traits",[]))

func part_capacity(member: Dictionary) -> int:
	if member.is_empty() or member.type == "pale_lady": return 0
	return Traits.capacity(member)

func change_part(id: String, slot: int, inventory_index := -1) -> bool:
	var member := trait_member(id)
	if not can_attribute() or slot < 0 or slot >= part_capacity(member): return false
	var parts := equipped_parts(member).duplicate()
	parts.resize(part_capacity(member))
	var previous = parts[slot]
	if inventory_index == -1 and previous == null: return false
	if inventory_index < -1 or inventory_index >= unequipped_parts.size(): return false
	var hp_before := Traits.hp_bonus(parts)
	parts[slot] = null if inventory_index < 0 else take_inventory_part(inventory_index)
	if previous != null: unequipped_parts.append(previous)
	member.parts = parts
	member.erase("sacrifice_traits")
	member.max_hp += Traits.hp_bonus(parts)-hp_before
	member.hp = member.max_hp
	return true

func upgrade_cost(id: String, kind: String) -> int:
	var member := trait_member(id)
	if member.is_empty() or not CORPSE_UPGRADES.has(kind): return 0
	if not is_confidant(member): return 0
	var count := int(member.get("corpse_upgrades",{}).get(kind,0))
	var prices: Array = CORPSE_UPGRADES[kind]
	return int(prices[count]) if count < prices.size() else 0

func upgrade_with_remains(id: String, kind: String) -> bool:
	var price := upgrade_cost(id,kind)
	if not can_attribute() or price == 0 or corpse_remains < price: return false
	var member := trait_member(id)
	corpse_remains -= price
	if not member.has("corpse_upgrades"): member.corpse_upgrades = {}
	member.corpse_upgrades[kind] = int(member.corpse_upgrades.get(kind,0))+1
	match kind:
		"hp":
			member.max_hp += 5
			member.hp += 5
		"damage": member.damage_bonus = int(member.get("damage_bonus",0))+1
		"ap": member.ap_bonus = int(member.get("ap_bonus",0))+1
	return true

func buy_skeleton_summon() -> bool:
	if not can_attribute() or corpse_remains < 3 or trait_member("pale_lady").is_empty(): return false
	corpse_remains -= 3
	skeleton_summons += 1
	return true

func sync_summons(result):
	if result != battle: return
	var hero: Dictionary = result.unit("pale_lady")
	skeleton_summons = mini(skeleton_summons,int(hero.get("skeleton_summons_left",skeleton_summons)))

func summon_pool() -> Array:
	return starting_summon_pool

func recruit_with_remains() -> bool:
	var pool := summon_pool()
	if not can_attribute() or corpse_remains < 5 or pool.is_empty(): return false
	corpse_remains -= 5
	var kind: String = pool[route_rng.randi_range(0,pool.size()-1)]
	grant_followers({kind:1})
	return true

func sacrifice_for_elite(id: String) -> bool:
	return sacrifice_batch_for_elite([id])

func can_sacrifice_for_elite(ids: Array, kind := "revenant") -> bool:
	if elite_sacrifice_progress+ids.size() > ELITE_SACRIFICE_COST: return false
	if not ids.all(func(id): return str(trait_member(id).get("type","")).begins_with("hollow_")): return false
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
	if stage == 1: starting_summon_pool = offers[index].keys()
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

func corpse_return_value(id: String) -> int:
	var member := trait_member(id)
	if member.is_empty() or not str(member.type).begins_with("hollow_"): return 0
	var tier := int(definitions[member.type].get("tier",0))
	return int({1:3,2:6,3:8}.get(tier,0))

func return_servant_to_remains(id: String) -> bool:
	if not can_attribute(): return false
	var value := corpse_return_value(id)
	if value <= 0: return false
	consume_payment([id])
	corpse_remains += value
	return true

func consume_payment(ids: Array):
	for id in ids:
		var member := trait_member(id)
		unequipped_parts.append_array(member.get("parts",[]).filter(func(part): return part != null))
	roster = roster.filter(func(m): return m.id not in ids)
	for id in ids:
		formation.erase(id)
		reserve_placement.erase(id)

func shop_price(kind: String) -> int:
	return int(definitions.get(kind,{}).get("tier",0))*5

func buy(kind: String) -> bool:
	if state != "shop" or kind not in node().goods or kind in shop_bought: return false
	var price := shop_price(kind)
	if price <= 0 or corpse_remains < price: return false
	corpse_remains -= price
	shop_bought.append(kind)
	grant_followers({kind:1})
	return true

func sacrifice_for_relic(ids: Array) -> bool:
	if state != "relic" or pending_relic != "" or not valid_payment(ids): return false
	var pool: Array = relic_definitions.keys().filter(func(key): return key not in relics)
	if pool.is_empty(): return false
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

func claim_ready_elite(kind: String) -> bool:
	if not can_attribute() or elite_sacrifice_progress < ELITE_SACRIFICE_COST or kind not in ELITE_TYPES or roster.any(func(m): return m.type == kind): return false
	elite_sacrifice_progress = 0
	elite_summon_serial += 1
	var health := int(definitions[kind].hp)
	roster.append({"id":"summoned_%s_%d" % [kind,elite_summon_serial],"type":kind,"hp":health,"max_hp":health,"sacrifice_traits":[]})
	return true

func compact_bandit_deployment(enemies: Dictionary, rows: int, seed_value: int) -> Array:
	var deployment_rng := RandomNumberGenerator.new()
	deployment_rng.seed = seed_value
	var groups: Array = [[],[]]
	for kind in enemies:
		var ranged := int(definitions[kind].get("ranged_range",0)) > 0
		for number in int(enemies[kind]):
			groups[int(ranged)].append({"id":"%s_%d" % [kind,number],"name":definitions[kind].name,"type":kind,"team":"human","faction":"bandit"})
	var available: Array = [[],[],[]]
	for column in 3:
		for y in rows:
			available[column].append({"y":y,"score":absf(y-(rows-1)*0.5)+deployment_rng.randf_range(0,3)})
		available[column].sort_custom(func(a,b): return a.score < b.score)
	var result: Array = []
	for group in 2:
		var preference := [0,1,2] if group == 0 else [2,1,0]
		for i in groups[group].size():
			var column: int = preference[i%2]
			if available[column].is_empty():
				for candidate in preference:
					if not available[candidate].is_empty():
						column = candidate
						break
			assert(not available[column].is_empty(),"Enemy deployment exceeds three-column capacity")
			var slot: Dictionary = available[column].pop_front()
			var member: Dictionary = groups[group][i]
			member.position = [bandit_front_column()+column,int(slot.y)]
			result.append(member)
	return result

func free_part_slot(id: String) -> int:
	var member := trait_member(id)
	if member.is_empty(): return -1
	var parts := equipped_parts(member)
	for slot in part_capacity(member):
		if slot >= parts.size() or parts[slot] == null: return slot
	return -1

func equip_inventory_part(id: String, index: int) -> bool:
	var slot := free_part_slot(id)
	return slot >= 0 and change_part(id,slot,index)

func return_part(index: int) -> bool:
	if not can_attribute() or index < 0 or index >= unequipped_parts.size(): return false
	take_inventory_part(index)
	corpse_remains += 1
	return true

func inventory_slots() -> Array:
	var count := maxi(24,unequipped_parts.size()+4)
	for index in part_placement:
		if int(index) < unequipped_parts.size(): count = maxi(count,int(part_placement[index])+1)
	count = ceili(count/4.0)*4
	var slots: Array = []
	slots.resize(count)
	slots.fill(-1)
	for index in unequipped_parts.size():
		var place := int(part_placement.get(index,-1))
		if place >= 0 and place < slots.size() and slots[place] == -1: slots[place] = index
	for index in unequipped_parts.size():
		if index in slots: continue
		var place := slots.find(-1)
		slots[place] = index
		part_placement[index] = place
	return slots

func move_inventory_part(index: int, destination: int) -> bool:
	if not can_attribute() or index < 0 or index >= unequipped_parts.size(): return false
	var slots := inventory_slots()
	if destination < 0 or destination >= slots.size(): return false
	var source := slots.find(index)
	if source == destination: return false
	var other: int = slots[destination]
	part_placement[index] = destination
	if other >= 0: part_placement[other] = source
	return true

func take_inventory_part(index: int):
	inventory_slots()
	var value = unequipped_parts.pop_at(index)
	var updated := {}
	for old_index in part_placement:
		if int(old_index) == index: continue
		updated[int(old_index)-int(int(old_index)>index)] = part_placement[old_index]
	part_placement = updated
	return value

func unload_part_to_inventory(id: String, equipment_slot: int, destination: int) -> bool:
	var slots := inventory_slots()
	if destination < 0 or destination >= slots.size() or slots[destination] != -1: return false
	if not change_part(id,equipment_slot): return false
	part_placement[unequipped_parts.size()-1] = destination
	return true

func configure_mage_summon(kind: String, from_corpse: bool = false) -> bool:
	if not can_attribute() or not kind.begins_with("hollow_") or kind.trim_prefix("hollow_") not in TIER_ONE: return false
	if from_corpse: corpse_summon_type = kind
	else: battle_summon_type = kind
	return true
