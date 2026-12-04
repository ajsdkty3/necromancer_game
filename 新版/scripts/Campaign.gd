extends RefCounted
## 路线经济与队伍状态；战斗UI只提交奖励、收编、前进请求。
const LAST_STAGE := 10
const Rules = preload("res://scripts/Rules.gd")
var souls := 0
var stage := 1
var completed := 0
var roster: Array = []
var state := "idle" # battle / reward / camp / defeated
var claimed: Dictionary = {}
var awarded_souls: Dictionary = {}
var serial := 0
var checkpoint: Array = []
var economy: Dictionary
var definitions: Dictionary
var battle
var encounter_pools: Array
var encounters: Dictionary = {}
var battle_seeds: Dictionary = {}
var route_rng := RandomNumberGenerator.new()

func _init():
	encounter_pools = JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters.json"))
	economy = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_economy.json"))
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))

func start_new(seed_value: int = -1):
	if seed_value < 0: route_rng.randomize()
	else: route_rng.seed = seed_value
	encounters.clear()
	battle_seeds.clear()
	souls = 0
	stage = 1
	completed = 0
	serial = 0
	claimed.clear()
	awarded_souls.clear()
	roster = [{"id":"pale_knight","type":"pale_knight","hp":int(definitions.pale_knight.hp),"max_hp":int(definitions.pale_knight.hp)}]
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

func launch():
	if state != "camp" or stage > LAST_STAGE or roster.is_empty(): return null
	if not encounters.has(stage):
		var pool := pool_for(stage)
		encounters[stage] = pool[route_rng.randi_range(0,pool.size()-1)].duplicate(true)
	if not battle_seeds.has(stage): battle_seeds[stage] = route_rng.randi()
	checkpoint = roster.duplicate(true)
	var encounter := current_encounter()
	var rows := maxi(10,ceili(float(roster.size())/4))
	var entries: Array = []
	var positions := deployment_cells(3,rows,-1,roster.size())
	for i in roster.size():
		var member: Dictionary = roster[i]
		entries.append({"id":member.id,"name":definitions[member.type].name,"type":member.type,"team":"undead","position":positions[i],"autonomous":member.type.begins_with("hollow_")})
	var enemy_count := 0
	for value in encounter.enemies.values(): enemy_count += int(value)
	positions = deployment_cells(13,rows,1,enemy_count)
	var index := 0
	for archetype in encounter.enemies:
		for number in int(encounter.enemies[archetype]):
			entries.append({"id":"%s_%d" % [archetype,number],"name":definitions[archetype].name,"type":archetype,"team":"human","faction":"bandit","position":positions[index]})
			index += 1
	var setup := {"name":"路线一 · 第%d节点 · %s" % [stage,encounter_label(encounter)],"width":24,"height":rows,"seed":battle_seeds[stage],"domination":20,"cap":20,"regen":10,"obstacles":[],"units":entries}
	battle = Rules.new(int(battle_seeds[stage]),true,1,setup)
	for member in roster:
		var unit: Dictionary = battle.unit(member.id)
		unit.hp = member.max_hp
		unit.max_hp = member.max_hp
	state = "battle"
	return battle

func resolve(result) -> bool:
	if state != "battle" or result != battle or result.winner == "": return false
	if result.winner != "undead":
		state = "defeated"
		return true
	roster.clear()
	for u in result.units:
		if u.alive and not u.corpse and u.team == "undead":
			roster.append({"id":u.id,"type":u.type,"hp":u.hp,"max_hp":u.max_hp})
	if not awarded_souls.has(stage):
		awarded_souls[stage] = harvest_amount()
		souls += int(awarded_souls[stage])
	completed = stage
	state = "reward" if not claimed.has(stage) else "camp"
	return true

func revival_options() -> Dictionary:
	var options: Dictionary = {}
	var rewards: Array = current_encounter().get("revivals",[])
	for i in rewards.size():
		var members: Array = []
		for archetype in rewards[i]:
			for number in int(rewards[i][archetype]): members.append(archetype)
		options["raise_%d" % i] = members
	return options

func harvest_breakdown() -> Array:
	var counts: Dictionary = {}
	if battle == null: return []
	for u in battle.units:
		if u.team == "human" and not u.corpse and not u.alive and economy.has(u.type):
			counts[u.type] = int(counts.get(u.type,0)) + 1
	var result: Array = []
	for unit_type in counts:
		var entry: Dictionary = economy[unit_type]
		result.append({"name":entry.name,"count":counts[unit_type],"each":int(entry.soul_drop)})
	return result

func harvest_amount() -> int:
	var total := 0
	for entry in harvest_breakdown(): total += entry.count * entry.each
	return total

func binding_cost(unit_type: String) -> int:
	if not unit_type.begins_with("hollow_"): return -1
	return int(economy.get(unit_type.trim_prefix("hollow_"),{}).get("bind_cost",-1))

func choose_reward(kind: String) -> bool:
	if state != "reward" or current_encounter().is_empty() or claimed.has(stage) or (kind != "harvest" and not revival_options().has(kind)): return false
	claimed[stage] = kind
	if kind == "harvest": souls += int(awarded_souls.get(stage,0))
	else:
		for archetype in revival_options()[kind]:
			serial += 1
			var unit_type: String = "hollow_"+archetype
			var health := int(definitions[unit_type].hp)
			roster.append({"id":"revived_%s_%d" % [archetype,serial],"type":unit_type,"hp":health,"max_hp":health})
	state = "camp"
	return true

func bind(id: String) -> bool:
	if state != "camp": return false
	for member in roster:
		if member.id == id and binding_cost(member.type) >= 0 and definitions.has(member.type.replace("hollow_","bound_")) and souls >= binding_cost(member.type):
			souls -= binding_cost(member.type)
			member.type = member.type.replace("hollow_","bound_")
			member.hp = int(definitions[member.type].hp)
			member.max_hp = member.hp
			return true
	return false

func advance():
	if state != "camp" or completed != stage or stage >= LAST_STAGE: return null
	stage += 1
	return launch()

func retry():
	if state not in ["battle","defeated"]: return null
	roster = checkpoint.duplicate(true)
	state = "camp"
	return launch()
