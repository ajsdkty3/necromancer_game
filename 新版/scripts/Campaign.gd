extends RefCounted
## 路线与队伍状态；战斗UI只提交结算、收编、前进请求。
const LAST_STAGE := 10
const CEMETERY_STAGES := [3,6,9]
const Rules = preload("res://scripts/Rules.gd")
var stage := 1
var completed := 0
var roster: Array = []
var state := "idle" # battle / reward / camp / cemetery / defeated
var cemetery_used: Dictionary = {}
var cemetery_pending: Dictionary = {}
var battle_recruits: Array = []
var zombies_added := 0
var serial := 0
var checkpoint: Array = []
var definitions: Dictionary
var battle
var encounter_pools: Array
var encounters: Dictionary = {}
var battle_seeds: Dictionary = {}
var route_rng := RandomNumberGenerator.new()

func _init():
	encounter_pools = JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters.json"))
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))

func start_new(seed_value: int = -1):
	if seed_value < 0: route_rng.randomize()
	else: route_rng.seed = seed_value
	encounters.clear()
	battle_seeds.clear()
	stage = 1
	completed = 0
	serial = 0
	cemetery_used.clear()
	cemetery_pending.clear()
	var lady_hp := int(definitions.pale_lady.hp)
	roster = [{"id":"pale_lady","type":"pale_lady","hp":lady_hp,"max_hp":lady_hp}]
	var zombie_hp := int(definitions.hollow_zombie.hp)
	for i in 3:
		roster.append({"id":"zombie_%d" % i,"type":"hollow_zombie","hp":zombie_hp,"max_hp":zombie_hp})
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
	if stage in CEMETERY_STAGES:
		battle = null
		state = "cemetery"
		completed = stage
		return null
	if not encounters.has(stage):
		var pool := pool_for(stage)
		encounters[stage] = pool[route_rng.randi_range(0,pool.size()-1)].duplicate(true)
	if not battle_seeds.has(stage): battle_seeds[stage] = route_rng.randi()
	battle_recruits.clear()
	zombies_added = 0
	checkpoint = roster.duplicate(true)
	var encounter := current_encounter()
	var bound: Array = []
	var automatic: Array = []
	for member in roster:
		if member.get("soul_remnant",false) or member.type.begins_with("hollow_"):
			automatic.append(member)
		else:
			bound.append(member)
	var rows := maxi(10,ceili(float(maxi(bound.size(),automatic.size()))/3))
	var entries: Array = []
	for is_automatic in [false,true]:
		var group: Array = automatic if is_automatic else bound
		var slots := deployment_cells(5 if is_automatic else 2,rows,-1,group.size())
		for i in group.size():
			var member: Dictionary = group[i]
			entries.append({"id":member.id,"name":definitions[member.type].name,"type":member.type,"team":"undead","position":slots[i],"autonomous":is_automatic,"damage_bonus":int(member.get("damage_bonus",0)),"soul_remnant":bool(member.get("soul_remnant",false)),"revived_follower":bool(member.get("revived_follower",false))})
			if member.has("remnant_base_damage"): entries[-1]["remnant_base_damage"] = member.remnant_base_damage
	var enemy_count := 0
	for value in encounter.enemies.values(): enemy_count += int(value)
	var positions := deployment_cells(13,rows,1,enemy_count)
	var index := 0
	for archetype in encounter.enemies:
		for number in int(encounter.enemies[archetype]):
			entries.append({"id":"%s_%d" % [archetype,number],"name":definitions[archetype].name,"type":archetype,"team":"human","faction":"bandit","position":positions[index]})
			index += 1
	var setup := {"name":"路线一 · 第%d节点 · %s" % [stage,encounter_label(encounter)],"width":24,"height":rows,"seed":battle_seeds[stage],"obstacles":[],"units":entries,"revival_limit":int(encounter.get("revival_limit",0)),"revival_prefix":"raised_stage_%d" % stage}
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
		if not u.corpse and u.team == "undead" and not u.get("vanished",false):
			roster.append({"id":u.id,"type":u.type,"hp":u.hp,"max_hp":u.max_hp,"damage_bonus":int(u.get("damage_bonus",0)),"soul_remnant":bool(u.get("soul_remnant",false)),"revived_follower":bool(u.get("revived_follower",false))})
			if u.has("remnant_base_damage"): roster[-1]["remnant_base_damage"] = u.remnant_base_damage
	var previous_ids: Array = checkpoint.map(func(m): return m.id)
	battle_recruits = roster.filter(func(m): return m.id not in previous_ids).duplicate(true)
	zombies_added = maxi(0,result.revival_limit-battle_recruits.size())
	for i in zombies_added:
		serial += 1
		var health := int(definitions.hollow_zombie.hp)
		var member := {"id":"revived_zombie_%d" % serial,"type":"hollow_zombie","hp":health,"max_hp":health,"revived_follower":true}
		roster.append(member)
		battle_recruits.append(member.duplicate(true))
	completed = stage
	state = "reward"
	return true

func confirm_rewards() -> bool:
	if state != "reward": return false
	state = "camp"
	return true

func member_definition(member: Dictionary) -> Dictionary:
	return Rules.effective_definition(definitions,member)

func ritual_used(kind: String) -> bool:
	return bool(cemetery_used.get(stage,{}).get(kind,false))

func ritual_candidates(kind: String, sacrifice_id: String) -> Array:
	if kind not in ["bind","damage"]: return []
	return roster.filter(func(m): return m.id != sacrifice_id and (kind == "damage" or (not m.get("soul_remnant",false) and m.type.begins_with("hollow_") and definitions.has(m.type.replace("hollow_","bound_")))))

func can_sacrifice(kind: String, id: String) -> bool:
	return state == "cemetery" and stage in CEMETERY_STAGES and cemetery_pending.is_empty() and not ritual_used(kind) and roster.any(func(m): return m.id == id) and not ritual_candidates(kind,id).is_empty()

func begin_ritual(kind: String, sacrifice_id: String) -> bool:
	if not can_sacrifice(kind,sacrifice_id): return false
	var candidates := ritual_candidates(kind,sacrifice_id)
	# Seeded sampling without replacement. Store the offer so reopening cannot reroll.
	for i in range(candidates.size()-1,0,-1):
		var j := route_rng.randi_range(0,i)
		var swap = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var offers: Array = []
	for m in candidates.slice(0,3): offers.append(m.id)
	roster = roster.filter(func(m): return m.id != sacrifice_id)
	if not cemetery_used.has(stage): cemetery_used[stage] = {}
	cemetery_used[stage][kind] = true
	cemetery_pending = {"stage":stage,"kind":kind,"offers":offers}
	return true

func finish_ritual(id: String) -> bool:
	if state != "cemetery" or cemetery_pending.is_empty() or cemetery_pending.stage != stage or id not in cemetery_pending.offers: return false
	for member in roster:
		if member.id != id: continue
		if cemetery_pending.kind == "bind":
			member.type = member.type.replace("hollow_","bound_")
			member.hp = int(definitions[member.type].hp)
			member.max_hp = member.hp
		else:
			member.damage_bonus = int(member.get("damage_bonus",0))+1
		cemetery_pending.clear()
		return true
	return false

func bind(id: String) -> bool:
	if cemetery_pending.get("kind","") != "bind": return false
	return finish_ritual(id)

func advance():
	if not cemetery_pending.is_empty() or state not in ["camp","cemetery"] or completed != stage or stage >= LAST_STAGE: return null
	stage += 1
	state = "camp"
	return launch()

func retry():
	if state not in ["battle","defeated"]: return null
	roster = checkpoint.duplicate(true)
	state = "camp"
	return launch()
