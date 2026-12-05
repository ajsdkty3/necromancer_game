extends RefCounted
## 独立规则模拟器。所有坐标为 [x,y]；动作与观测均可 JSON 序列化。
const DIRS = [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0), Vector2i(0,-1)]
var definitions: Dictionary
var setup: Dictionary
var units: Array = []
var obstacles: Array = []
var width: int
var height: int
## Deprecated zero-valued fields retained only for older test/observation consumers.
var domination: int
var cap: int
var regen: int
var round_number := 1
var phase := "undead"
var winner := ""
var human_order: Array = []
var human_index := 0
var undead_order: Array = []
var undead_base_order: Array = []
var undead_index := 0
var history: Array = []
var events: Array = []
var revival_limit := 0
var revival_count := 0
var revival_last_round := 0
var revival_prefix := "raised"
var death_pact_pending := false
var death_pact_target := ""
var simulation := false
var rng := RandomNumberGenerator.new()

func _init(seed_override: int = -1, load_setup: bool = true, level: int = 1, custom_setup: Dictionary = {}):
	if not load_setup: return
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
	setup = custom_setup.duplicate(true) if not custom_setup.is_empty() else JSON.parse_string(FileAccess.get_file_as_string("res://data/level_%02d.json" % level))
	if seed_override >= 0: rng.seed = seed_override
	elif setup.seed != null: rng.seed = int(setup.seed)
	else: rng.randomize()
	revival_limit = int(setup.get("revival_limit",0))
	revival_prefix = str(setup.get("revival_prefix","raised"))
	width = int(setup.width)
	height = int(setup.height)
	for p in setup.obstacles: obstacles.append(packed(cell(p)))
	domination = 0
	cap = 0
	regen = 0
	for entry in setup.units:
		var d: Dictionary = definitions[entry.type]
		var u: Dictionary = entry.duplicate(true)
		u.name = d.get("name",u.name)
		u.position = packed(cell(u.position))
		u.merge({"wounds":0,"bruises":0,"bruise_active":0,"auto_done":false,"waited":false, "hp":int(d.hp), "max_hp":int(d.hp), "ap":int(d.ap), "max_ap":int(d.ap), "speed":int(d.speed), "alive":true, "corpse":false, "braced":false, "protecting":false, "disarmed":false, "stunned":false, "disarm_active":false, "stun_active":false})
		if u.get("soul_remnant",false): make_remnant(u,d)
		units.append(u)
		if u.team == "human": human_order.append(u.id)
		elif u.team == "undead": undead_order.append(u.id)
	# 开局按速度降序，同速按位置从上到下、同行从左到右。之后沿用队列。
	var initial_order := func(a, b):
		var first := unit(a)
		var second := unit(b)
		if first.speed != second.speed: return first.speed > second.speed
		if first.position[1] != second.position[1]: return first.position[1] < second.position[1]
		return first.position[0] < second.position[0]
	human_order.sort_custom(initial_order)
	undead_order.sort_custom(func(a, b):
		var first_auto := bool(unit(a).get("autonomous",false))
		var second_auto := bool(unit(b).get("autonomous",false))
		return not first_auto if first_auto != second_auto else initial_order.call(a,b)
	)
	undead_base_order = undead_order.duplicate()
	death_pact_pending = revival_limit > 0


static func cell(v) -> Vector2i:
	return Vector2i(int(v[0]), int(v[1]))

static func packed(v: Vector2i) -> Array:
	return [v.x, v.y]

func unit(id: String) -> Dictionary:
	for u in units:
		if u.id == id: return u
	return {}

func occupant(p: Vector2i) -> Dictionary:
	for u in units:
		if u.alive and cell(u.position) == p: return u
	return {}

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height

func blocked(p: Vector2i) -> bool:
	return not inside(p) or obstacles.has(packed(p)) or not occupant(p).is_empty()

static func adjacent4(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x-b.x) + absi(a.y-b.y) == 1

static func adjacent8(a: Vector2i, b: Vector2i) -> bool:
	return a != b and maxi(absi(a.x-b.x), absi(a.y-b.y)) <= 1

func observation() -> Dictionary:
	return {"units":units.duplicate(true), "width":width, "height":height, "obstacles":obstacles.duplicate(true), "domination":domination, "cap":cap, "regen":regen, "round":round_number, "phase":phase, "winner":winner, "human_order":human_order.duplicate(), "human_index":human_index, "undead_order":undead_order.duplicate(), "undead_index":undead_index, "undead_base_order":undead_base_order.duplicate(), "definitions":definitions.duplicate(true), "rng_seed":str(rng.seed), "rng_state":str(rng.state), "revival_limit":revival_limit, "revival_count":revival_count, "revival_last_round":revival_last_round, "revival_prefix":revival_prefix, "death_pact_pending":death_pact_pending, "death_pact_target":death_pact_target, "death_pact_reserved":death_pact_reserved()}

static func log_unit(u: Dictionary) -> String:
	return "%s(%d,%d)" % [u.name,int(u.position[0]),int(u.position[1])]

func emit(kind: String, message: String, extra: Dictionary = {}):
	if simulation: return
	var e := {"kind":kind, "message":message, "state":observation()}
	e.merge(extra)
	events.append(e)

func uses_domination(_u: Dictionary) -> bool:
	return false

func resource(u: Dictionary) -> int:
	return int(u.ap)

func active_undead() -> String:
	if phase != "undead" or winner != "": return ""
	for i in range(undead_index,undead_order.size()):
		var u := unit(undead_order[i])
		if not u.is_empty() and u.alive and not u.corpse: return u.id
	return ""

func active_hollow() -> String:
	var id := active_undead()
	return id if id != "" and unit(id).get("autonomous",false) else ""

func can_wait(id: String) -> bool:
	var u := unit(id)
	return player_turn() and id == active_undead() and can_act(u) and not u.get("waited",false)

func player_turn() -> bool:
	if death_pact_pending: return false
	return active_undead() != "" and active_hollow() == ""


static func follower_prefix(u: Dictionary) -> String:
	if u.get("soul_remnant",false): return "残魂"
	return "空洞" if u.get("autonomous",false) or str(u.type).begins_with("hollow_") else "缚灵"

static func follower_name(u: Dictionary, original: String) -> String:
	if not u.get("soul_remnant",false): return original
	for prefix in ["缚灵－","空洞－","残魂－"]: original = original.trim_prefix(prefix)
	return "残魂－"+original

static func make_remnant(u: Dictionary, definition: Dictionary):
	# Snapshot the individual's permanent stats once, including prior upgrades.
	# Later rounds/launches must not halve them again.
	if not u.has("remnant_base_damage"):
		u.remnant_base_damage = maxi(1,ceili(float(int(definition.damage)+int(u.get("damage_bonus",0)))/2.0))
		u.max_hp = maxi(1,ceili(float(u.get("max_hp",definition.hp))/2.0))
		u.hp = mini(int(u.get("hp",0)),int(u.max_hp))
		u.damage_bonus = 0
	u.soul_remnant = true
	u.autonomous = true
	u.name = follower_name(u,str(definition.name))

static func effective_definition(defs: Dictionary, u: Dictionary) -> Dictionary:
	var d: Dictionary = defs[u.type].duplicate(true)
	d.damage = int(u.get("remnant_base_damage",d.damage))+int(u.get("damage_bonus",0))
	d.name = follower_name(u,str(d.name))
	if u.get("soul_remnant",false):
		d.hp = int(u.get("max_hp",d.hp))
		d.role = "残魂（自动行动）"
	return d

func unit_definition(u: Dictionary) -> Dictionary:
	return effective_definition(definitions,u)

func can_act(u: Dictionary) -> bool:
	if death_pact_pending: return false
	if u.is_empty() or winner != "" or not u.alive or u.corpse or u.stunned or u.team != phase: return false
	if phase == "undead":
		return u.id == active_undead()
	return (human_index < human_order.size() and human_order[human_index] == u.id)

func paths(id: String) -> Dictionary:
	var u := unit(id)
	if not can_act(u): return {}
	var start := cell(u.position)
	var found := {start: []}
	var queue := [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if found[p].size() >= resource(u): continue
		for dir in DIRS:
			var next: Vector2i = p + dir
			if blocked(next) or found.has(next): continue
			var path: Array = found[p].duplicate()
			path.append(packed(next))
			found[next] = path
			queue.append(next)
	found.erase(start)
	return found

func surrounded(actor: Dictionary, target: Dictionary) -> bool:
	if target.corpse or target.team == actor.team: return false
	var count := 0
	for u in units:
		if u.alive and adjacent4(cell(u.position), cell(target.position)) and ((not u.corpse and u.team == actor.team) or (actor.team == "undead" and u.corpse)):
			count += 1
	return count >= 3

func attack_range(u: Dictionary, p: Vector2i, special: bool = false, kind: String = "") -> bool:
	var origin := cell(u.position)
	if kind == "": kind = definitions[u.type].special if special else definitions[u.type].normal
	if kind in ["DEATH_EMBRACE","WITHER"]:
		var delta := (p-origin).abs()
		return (kind == "DEATH_EMBRACE" or p != origin) and maxi(delta.x,delta.y) <= (4 if kind == "WITHER" else 3)
	if int(definitions[u.type].get("ranged_range",0)) > 0:
		var delta := p - origin
		return delta != Vector2i.ZERO and maxi(absi(delta.x),absi(delta.y)) <= int(definitions[u.type].ranged_range) and (delta.x == 0 or delta.y == 0 or absi(delta.x) == absi(delta.y))
	if not special and definitions[u.type].normal in ["SWEEP","BRACE","PROTECT"]: return adjacent8(origin,p)
	return adjacent4(origin,p)

func shot_trace(actor: Dictionary, destination: Vector2i) -> Dictionary:
	if not attack_range(actor,destination): return {}
	var delta := destination - cell(actor.position)
	var direction := Vector2i(signi(delta.x),signi(delta.y))
	var p := cell(actor.position) + direction
	for step in range(maxi(absi(delta.x),absi(delta.y))):
		if obstacles.has(packed(p)): return {"cell":packed(p),"target":{},"blocked":true}
		var target := occupant(p)
		# 站位试算时忽略射手旧位置的占位。
		if not target.is_empty() and target.id != actor.id: return {"cell":packed(p),"target":target,"blocked":false}
		p += direction
	return {"cell":packed(destination),"target":{},"blocked":false}

func shot_target(actor: Dictionary, destination: Vector2i) -> Dictionary:
	return shot_trace(actor,destination).get("target",{})

func clear_shot(actor: Dictionary, target: Dictionary) -> bool:
	return shot_target(actor,cell(target.position)).get("id", "") == target.id

func special_targets(id: String) -> Array:
	var u := unit(id)
	var result: Array = []
	if not can_act(u) or u.disarmed or definitions[u.type].special == "": return result
	for target in units:
		if target.alive and target.id != id and attack_range(u,cell(target.position),true) and surrounded(u, target):
			if int(definitions[u.type].get("ranged_range",0)) > 0 and not clear_shot(u,target): continue
			result.append(target.id)
	return result

func actions(id: String, include_moves: bool = true) -> Array:
	var u := unit(id)
	var result: Array = []
	if not can_act(u): return result
	var d: Dictionary = unit_definition(u)
	if can_wait(id): result.append({"actor":id,"kind":"WAIT"})
	if include_moves:
		for p in paths(id): result.append({"actor":id, "kind":"MOVE", "cell":packed(p)})
	if resource(u) >= int(d.normal_cost):
		if d.normal == "PROTECT" and not u.protecting:
			result.append({"actor":id, "kind":"PROTECT"})
		elif d.normal == "BRACE" and not u.braced and not u.disarmed:
			result.append({"actor":id, "kind":"BRACE"})
			for target in units:
				if target.alive and not target.corpse and target.team != u.team and adjacent8(cell(u.position), cell(target.position)):
					result.append({"actor":id, "kind":"BRACE", "target":target.id})
		elif d.normal == "SWEEP" and not u.disarmed:
			for target in units:
				if target.alive and target.id != id and adjacent8(cell(u.position), cell(target.position)):
					result.append({"actor":id, "kind":"SWEEP"})
					break
		elif d.normal == "SLAUGHTER" and not u.disarmed:
			for direction in DIRS:
				var destination: Vector2i = cell(u.position)+direction
				if inside(destination): result.append({"actor":id,"kind":"SLAUGHTER","cell":packed(destination)})
		elif d.normal == "DEATH_EMBRACE" and not u.disarmed:
			for target in units:
				if target.alive and not target.corpse and target.team == u.team and attack_range(u,cell(target.position)):
					result.append({"actor":id,"kind":d.normal,"target":target.id})
		elif d.normal in ["CRUSH_ADVANCE","LACERATE","BITE","CHOP","SHOOT","SLASH","SCRATCH","CARVE","STONE","HAMSTRING","SNIPE"] and not u.disarmed:
			for target in units:
				if target.alive and target.id != id and attack_range(u,cell(target.position)):
					result.append({"actor":id,"kind":d.normal,"target":target.id})
	var secondary: String = d.get("secondary","")
	if secondary != "" and not u.disarmed and resource(u) >= int(d.secondary_cost):
		for target in units:
			if target.alive and not target.corpse and target.team != u.team and attack_range(u,cell(target.position),false,secondary):
				result.append({"actor":id,"kind":secondary,"target":target.id})
	if resource(u) >= int(d.special_cost):
		for target in special_targets(id): result.append({"actor":id, "kind":d.special, "target":target})
	return result

func death_pact_reserved() -> int:
	var target := unit(death_pact_target)
	return 1 if not target.is_empty() and target.alive else 0

func available_revival_slots() -> int:
	return maxi(0,revival_limit-revival_count-death_pact_reserved())

func death_pact_targets() -> Array:
	if not death_pact_pending or winner != "" or phase != "undead" or available_revival_slots() <= 0: return []
	return units.filter(func(u): return u.alive and not u.corpse and u.team == "human" and definitions.has("hollow_"+str(u.type))).map(func(u): return u.id)

func validate(a: Dictionary) -> bool:
	if winner != "": return false
	if a.get("kind") == "DEATH_PACT":
		return a == {"kind":"DEATH_PACT","target":a.get("target","")} and death_pact_targets().has(a.get("target",""))
	if a.get("kind") == "SKIP_DEATH_PACT": return death_pact_pending and phase == "undead" and a == {"kind":"SKIP_DEATH_PACT"}
	if death_pact_pending: return false
	if a.get("kind") in ["END_TURN","END_ALL"]: return player_turn()
	if a.get("kind") == "WAIT": return can_wait(str(a.get("actor","")))
	if a.get("kind") == "END_UNDEAD": return player_turn() and a.get("actor") == active_undead()
	if a.get("kind") == "END_AUTO": return active_hollow() != "" and a.get("actor") == active_hollow()
	if a.get("kind") == "END_UNIT": return phase == "human" and human_index < human_order.size() and a.get("actor") == human_order[human_index]
	var normalized := normalize_action(a)
	if a.get("kind") == "MOVE":
		if not (normalized.get("cell") is Array) or normalized.cell.size() != 2: return false
		var id := str(a.get("actor", ""))
		return normalized == {"actor":id,"kind":"MOVE","cell":normalized.cell} and paths(id).has(cell(normalized.cell))
	return actions(str(a.get("actor", "")),false).has(normalized)

func normalize_action(a: Dictionary) -> Dictionary:
	var normalized := a.duplicate(true)
	if a.get("cell") is Array and a.cell.size() == 2:
		normalized.cell = packed(cell(a.cell))
	return normalized

func spend(u: Dictionary, amount: int):
	u.ap -= amount
	emit("resource", "%s 花费%dAP，剩余%d/%dAP" % [log_unit(u), amount, u.ap, u.max_ap])

func execute(a: Dictionary) -> Array:
	events = []
	a = normalize_action(a)
	if not validate(a):
		emit("invalid", "动作不可用：检查回合、资源、目标和状态")
		return events.duplicate(true)
	if not simulation: history.append(a.duplicate(true))
	if a.kind == "DEATH_PACT":
		death_pact_target = a.target
		death_pact_pending = false
		unit(a.target).death_pact = true
		emit("death_pact","死契标记%s，不消耗AP，预留1个复生名额；目标死亡后立即复生为空洞（本场只能使用一次）" % log_unit(unit(a.target)),{"target":a.target})
	elif a.kind == "SKIP_DEATH_PACT":
		death_pact_pending = false
		emit("death_pact","跳过死契，本场不再施放。")
	elif a.kind == "WAIT":
		var u := unit(a.actor)
		u.waited = true
		undead_order.erase(u.id)
		var group_end := undead_index
		while group_end < undead_order.size() and not unit(undead_order[group_end]).get("autonomous",false):
			group_end += 1
		undead_order.insert(group_end,u.id)
		emit("turn","%s 等待，移至缚灵队尾，保留%d/%dAP（本回合已等待）" % [log_unit(u),u.ap,u.max_ap],{"actor":u.id})
	elif a.kind == "END_ALL":
		emit("turn","结束本轮所有剩余己方单位行动")
		while phase == "undead" and winner == "" and active_undead() != "":
			advance_undead()
	elif a.kind in ["END_TURN","END_UNDEAD"]:
		advance_undead()
	elif a.kind == "END_AUTO":
		advance_undead()
	elif a.kind == "END_UNIT":
		advance_human()
	else:
		var u := unit(a.actor)
		var d: Dictionary = unit_definition(u)
		match a.kind:
			"DEATH_EMBRACE", "WITHER":
				var target := unit(a.target)
				var is_wither: bool = a.kind == "WITHER"
				spend(u,int(d.secondary_cost if is_wither else d.normal_cost))
				emit("attack","%s 对 %s 施加%s" % [log_unit(u),log_unit(target),d.secondary_name if is_wither else d.normal_name],{"actor":u.id,"targets":[target.id]})
				if is_wither:
					target.wounds += 3
					emit("status","%s 凋零：创伤+3，当前%d层" % [log_unit(target),target.wounds],{"target":target.id})
				else:
					var restored := mini(int(d.damage),int(target.max_hp)-int(target.hp))
					target.hp += restored
					emit("heal","%s 死拥恢复%d生命，HP %d/%d" % [log_unit(target),restored,target.hp,target.max_hp],{"target":target.id,"amount":restored})
			"MOVE": walk(u, paths(u.id)[cell(a.cell)])
			"BRACE", "PROTECT":
				spend(u, int(d.normal_cost))
				if a.kind == "BRACE" and a.has("target"):
					var target := unit(a.target)
					emit("attack", "%s 架镰先击 %s（开启动作，非移动触发）" % [log_unit(u),log_unit(target)], {"actor":u.id,"targets":[target.id]})
					hit(u,target,int(d.opening_damage),"架镰先击")
					if winner != "": return events.duplicate(true)
				u.braced = a.kind == "BRACE"
				u.protecting = a.kind == "PROTECT"
				emit("stance", "%s 开启%s" % [log_unit(u), d.normal_name], {"actor":u.id})
			"SLAUGHTER":
				spend(u,int(d.normal_cost))
				var targets: Array = []
				for position in slaughter_cells(u,cell(a.cell)):
					var victim := occupant(position)
					if not victim.is_empty(): targets.append(victim.id)
				emit("attack", "%s 使用屠戮" % log_unit(u),{"actor":u.id,"targets":targets})
				for id in targets:
					if winner != "": break
					var victim := unit(id)
					if not victim.alive: continue
					hit(u,victim,int(d.damage),d.normal_name)
					if winner == "" and victim.alive and not victim.corpse:
						victim.wounds += 1
						emit("status", "%s 创伤+1，当前%d层" % [log_unit(victim),victim.wounds],{"target":victim.id})
			"SWEEP":
				spend(u, int(d.normal_cost))
				var targets: Array = []
				for target in units:
					if target.alive and target.id != u.id and adjacent8(cell(u.position), cell(target.position)): targets.append(target.id)
				emit("attack", "%s 使用横扫" % log_unit(u), {"actor":u.id, "targets":targets})
				for id in targets:
					if winner != "": break
					if unit(id).alive: hit(u, unit(id), int(d.damage), "横扫")
			"CHOP", "SHOOT", "FRENZY", "WEAK_SHOT", "SLASH", "SCRATCH", "GNAW", "THRUST", "CARVE", "STONE", "HAMSTRING", "SNIPE", "CRUSH_ADVANCE", "SMASH", "LACERATE", "BLOODLETTING", "BITE", "EXECUTION":
				var special: bool = a.kind == d.special
				spend(u,int(d.special_cost if special else d.normal_cost))
				var target := unit(a.target)
				var title: String = d.special_name if special else d.normal_name
				if a.kind in ["SHOOT","WEAK_SHOT","STONE","HAMSTRING","SNIPE"]:
					var trace := shot_trace(u,cell(target.position))
					if trace.get("blocked",false):
						emit("attack", "%s 使用%s，箭被障碍物(%d,%d)挡住，未造成伤害" % [log_unit(u),title,trace.cell[0],trace.cell[1]], {"actor":u.id,"targets":[],"impact_cell":trace.cell})
						return events.duplicate(true)
					var intercepted: Dictionary = trace.target
					if intercepted.id != target.id:
						emit("intercept", "%s 瞄准%s，弹道被%s遮挡，改为命中遮挡单位" % [log_unit(u),log_unit(target),log_unit(intercepted)])
					target = intercepted
				for strike in range(3 if a.kind == "FRENZY" else (2 if a.kind == "CHOP" else 1)):
					if not target.alive or winner != "": break
					emit("attack", "%s 使用%s（第%d击）" % [log_unit(u),title,strike+1], {"actor":u.id,"targets":[target.id]})
					var old_cell := cell(target.position)
					var healing_target: Dictionary = protector(target)
					if healing_target.is_empty(): healing_target = target
					var hp_before: int = healing_target.hp
					hit(u,target,int(d.damage) * (2 if a.kind in ["WEAK_SHOT","SMASH","EXECUTION","THRUST"] else 1),title,false,int(target.wounds) if a.kind == "EXECUTION" and not target.corpse else 0)
					if a.kind == "GNAW" and u.alive:
						var restored: int = mini(int(u.max_hp)-int(u.hp),maxi(0,hp_before-int(healing_target.hp)))
						u.hp += restored
						emit("heal","%s 啃咬恢复%d生命，HP %d/%d" % [log_unit(u),restored,u.hp,u.max_hp],{"target":u.id,"amount":restored})
					if a.kind == "CRUSH_ADVANCE" and target.alive and not target.corpse and winner == "":
						if knockback(u,target) and u.alive and winner == "" and not blocked(old_cell):
							force_move(u,old_cell,"碾进跟进")
					if winner == "" and target.alive and not target.corpse:
						if a.kind in ["CARVE","HAMSTRING","SNIPE","LACERATE","BLOODLETTING","BITE"]:
							var added := 5 if a.kind == "SNIPE" else (3 if a.kind == "BLOODLETTING" else 1)
							target.wounds += added
							emit("status", "%s 创伤+%d，当前%d层" % [log_unit(target),added,target.wounds], {"target":target.id})
						if a.kind == "STONE":
							target.bruises = 1
							target.bruise_active = 0
							emit("status", "%s 挫伤：基础伤害－1，不可叠加，刷新至下个所属阵营回合结束" % log_unit(target), {"target":target.id})
			_:
				spend(u, int(d.special_cost))
				var target := unit(a.target)
				emit("attack", "%s 使用%s" % [log_unit(u), d.special_name], {"actor":u.id, "targets":[target.id]})
				hit(u, target, int(d.damage) * (2 if a.kind == "CLEAVE" else 1), d.special_name)
				if target.alive and not target.corpse and winner == "":
					if a.kind == "DISARM": target.disarmed = true
					if a.kind == "BASH": target.stunned = true
					if a.kind in ["DISARM", "BASH"]:
						target.braced = false
						if a.kind == "BASH": target.protecting = false
						emit("status", "%s：%s（下个所属阵营回合无法%s）" % [log_unit(target), "缴械" if a.kind == "DISARM" else "眩晕", "攻击" if a.kind == "DISARM" else "行动"])
	if phase == "undead" and winner == "": skip_undead()
	return events.duplicate(true)

func slaughter_cells(actor: Dictionary, destination: Vector2i) -> Array:
	var direction := destination-cell(actor.position)
	if not DIRS.has(direction): return []
	var side := Vector2i(-direction.y,direction.x)
	var result: Array = []
	for p in [destination,destination+side,destination-side]:
		if inside(p): result.append(p)
	return result

func force_move(u: Dictionary, destination: Vector2i, reason: String):
	var origin: Array = u.position.duplicate()
	u.position = packed(destination)
	u.braced = false
	u.protecting = false
	emit("move","%s %s" % [log_unit(u),reason],{"actor":u.id,"from":origin,"to":u.position})

func knockback(source: Dictionary, target: Dictionary) -> bool:
	var direction := cell(target.position)-cell(source.position)
	var destination := cell(target.position)+direction
	if blocked(destination):
		target.stunned = true
		target.stun_active = false
		target.braced = false
		target.protecting = false
		emit("status","%s 击退受阻，碰撞眩晕（仅被击退者，下个所属阵营回合无法行动）" % log_unit(target),{"target":target.id})
		return false
	force_move(target,destination,"被击退")
	return true

func controllers(p: Vector2i, mover: Dictionary) -> Array:
	var result: Array = []
	for u in units:
		if u.alive and not u.corpse and u.team != mover.team and u.braced and not u.stunned and not u.disarmed and adjacent8(cell(u.position), p): result.append(u.id)
	return result

func walk(u: Dictionary, path: Array):
	for entry in path:
		if not u.alive or winner != "": break
		var from := cell(u.position)
		var to := cell(entry)
		if blocked(to) or not adjacent4(from, to) or resource(u) < 1: break
		# 无论死亡与否只扣已尝试的当前一步；后续路径不扣。
		spend(u, 1)
		if u.braced or u.protecting:
			u.braced = false
			u.protecting = false
			emit("stance", "%s 移动，解除架镰／护卫" % log_unit(u))
		var old_controllers := controllers(from, u)
		for id in old_controllers:
			if not u.alive or winner != "": break
			brace_hit(unit(id), u)
		if not u.alive or winner != "": break
		u.position = packed(to)
		emit("move", "%s(%d,%d) → (%d,%d)" % [u.name, from.x, from.y, to.x, to.y], {"actor":u.id, "from":packed(from), "to":packed(to)})
		for id in controllers(to, u):
			if not u.alive or winner != "": break
			if not old_controllers.has(id): brace_hit(unit(id), u)

func brace_hit(source: Dictionary, target: Dictionary):
	if not source.alive or not source.braced or source.stunned or source.disarmed: return
	emit("attack", "%s 架镰移动触发 → %s" % [log_unit(source), log_unit(target)], {"actor":source.id, "targets":[target.id]})
	hit(source, target, int(unit_definition(source).damage), "架镰移动触发")

func bonus(source: Dictionary) -> int:
	return unity_bonus(source, units)

static func unity_bonus(source: Dictionary, battlefield_units: Array) -> int:
	if source.get("faction", "") == "bandit" or source.team != "human" or not source.alive or source.corpse: return 0
	var value := 0
	for ally in battlefield_units:
		if ally.alive and not ally.corpse and ally.team == "human" and ally.get("faction", "") != "bandit" and adjacent4(cell(source.position), cell(ally.position)): value += 1
	return value

func protector(target: Dictionary) -> Dictionary:
	if target.corpse or target.protecting: return {}
	for u in units:
		if u.alive and not u.corpse and u.team == target.team and u.protecting and not u.stunned and adjacent8(cell(u.position), cell(target.position)): return u
	return {}

func hit(source: Dictionary, target: Dictionary, base_damage: int, reason: String, independent: bool = false, flat_damage: int = 0):
	if not target.alive or winner != "": return
	var trait_bonus := bonus(source)
	var printed_base := base_damage
	var raw_base := int(unit_definition(source).damage)
	var multiplier := 2 if reason in ["弱点射击","竖批","重砸","行刑","突刺"] else 1
	if not independent and reason != "架镰先击" and int(source.get("bruises",0)) > 0: base_damage = maxi(0,raw_base-int(source.get("bruises",0))) * multiplier
	var amount := base_damage + trait_bonus
	var unit_damage := int(unit_definition(source).damage)
	var formula := "动作基础伤害%d" % base_damage
	if base_damage == unit_damage or base_damage == unit_damage * 2:
		formula = "基础伤害%d×%d" % [unit_damage, 2 if base_damage == unit_damage * 2 else 1]
	if source.get("faction", "") == "bandit":
		trait_bonus = 1 if surrounded(source,target) else 0
		amount = (maxi(0,unit_damage-int(source.get("bruises",0))) + trait_bonus) * multiplier
		formula = "（基础伤害%d＋恃众凌弱%d）×%d" % [unit_damage,trait_bonus,multiplier]
	elif source.team == "human":
		formula += "＋众志成城%d（相邻王国军友军%d名）" % [trait_bonus, trait_bonus]
	if not independent and int(source.get("bruises",0)) > 0:
		formula = "（基础伤害%d－挫伤%d，最低0）×%d＋特性增伤%d" % [unit_damage,source.bruises,multiplier,trait_bonus * (multiplier if source.get("faction", "") == "bandit" else 1)]
	if independent:
		trait_bonus = 0
		amount = printed_base
		base_damage = printed_base
		formula = "创伤独立伤害%d（无增伤、不转移）" % amount
	if flat_damage > 0:
		amount += flat_damage
		formula += "＋目标创伤层数%d" % flat_damage
	formula += "＝%d点伤害" % amount
	var receiver := target
	var shield: Dictionary = {} if independent else protector(target)
	if not shield.is_empty():
		receiver = shield
		emit("protected", "%s 受到护卫，%s 承担%d伤害" % [log_unit(target), log_unit(shield), amount], {"target":target.id})
	var hp_before := int(receiver.hp)
	receiver.hp = maxi(0, hp_before - amount)
	var transfer := "（护卫替%s承伤）" % log_unit(target) if receiver.id != target.id else ""
	emit("damage", "%s → %s%s【%s】：%s；HP %d→%d" % [log_unit(source), log_unit(receiver), transfer, reason, formula, hp_before, receiver.hp], {"source":source.id, "original_target":target.id, "target":receiver.id, "amount":amount, "base_damage":base_damage, "trait_bonus":trait_bonus, "hp_before":hp_before, "hp_after":receiver.hp, "hp_loss":hp_before-int(receiver.hp)})
	if receiver.hp <= 0: die(receiver)

func die(u: Dictionary):
	if not u.alive: return
	if not u.corpse and u.team == "undead":
		if u.get("soul_remnant",false):
			u.vanished = true
		else:
			make_remnant(u,definitions[u.type])
			u.hp = 0
	u.alive = false
	u.braced = false
	u.protecting = false
	emit("death", "%s %s" % [log_unit(u), "被摧毁" if u.corpse else "阵亡"], {"target":u.id})
	if not u.corpse and u.team == "undead":
		emit("soul_remnant", "%s %s" % [log_unit(u),"再次死亡，永久消亡" if u.get("vanished",false) else "化为残魂，本场退场；生命上限和基础伤害减半，下一场自动行动"], {"target":u.id})
	if not u.corpse and not u.get("revived_follower",false):
		var remains: Dictionary = u.duplicate(true)
		remains.merge({"id":u.id + "_corpse", "source_type":u.type, "source_team":u.team, "death_pact":false, "name":"尸体", "team":"neutral", "type":"corpse", "soul_remnant":false, "vanished":false, "autonomous":false, "wounds":0, "bruises":0, "bruise_active":0, "hp":10, "max_hp":10, "alive":true, "corpse":true, "ap":0, "max_ap":0, "disarmed":false, "stunned":false, "disarm_active":false, "stun_active":false}, true)
		units.append(remains)
		emit("corpse", "%s 留下%s，10生命，占据原格" % [log_unit(u),log_unit(remains)])
		if u.id == death_pact_target:
			emit("death_pact","%s 的死契触发，立即复生" % log_unit(u),{"target":u.id})
			raise_corpse(remains)
	check_winner()

func check_winner():
	var humans := false
	var undead := false
	for u in units:
		if not u.alive or u.corpse: continue
		if u.team == "human": humans = true
		if u.team == "undead": undead = true
	if not humans: winner = "undead"
	elif not undead: winner = "human"
	if winner != "": emit("victory", "胜利！" if winner == "undead" else "战败")

func revive_corpses():
	if death_pact_pending or phase != "undead" or winner != "" or revival_last_round == round_number: return
	revival_last_round = round_number
	for body in units.duplicate():
		if available_revival_slots() <= 0: break
		if not body.alive or not body.corpse or body.get("source_team","") != "human": continue
		var kind := "hollow_"+str(body.get("source_type",""))
		if not definitions.has(kind): continue
		if rng.randf() >= 0.3: continue
		raise_corpse(body)

func raise_corpse(body: Dictionary) -> Dictionary:
	var kind := "hollow_"+str(body.get("source_type",""))
	if winner != "" or available_revival_slots() <= 0 or not body.get("alive",false) or not body.get("corpse",false) or body.get("source_team","") != "human" or not definitions.has(kind): return {}
	var d: Dictionary = definitions[kind]
	var id := "%s_%d" % [revival_prefix,revival_count+1]
	while not unit(id).is_empty(): id += "_new"
	var raised := {"id":id,"type":kind,"name":d.name,"team":"undead","position":body.position.duplicate(),
		"hp":int(d.hp),"max_hp":int(d.hp),"ap":int(d.ap),"max_ap":int(d.ap),"speed":int(d.speed),
		"alive":true,"corpse":false,"autonomous":true,"revived_follower":true,"soul_remnant":false,"vanished":false,
		"damage_bonus":0,"wounds":0,"bruises":0,"bruise_active":0,"auto_done":false,"waited":false,
		"braced":false,"protecting":false,"disarmed":false,"stunned":false,"disarm_active":false,"stun_active":false}
	body.alive = false
	body.hp = 0
	units.append(raised)
	# Keep existing equal-speed order; newcomers follow existing peers.
	undead_base_order.insert(automatic_insert_index(undead_base_order,0,int(raised.speed)),id)
	if phase == "undead":
		# Keep the current unit in place while sorting among pending automatic turns.
		var start := mini(undead_index+1,undead_order.size())
		undead_order.insert(automatic_insert_index(undead_order,start,int(raised.speed)),id)
	revival_count += 1
	emit("revival","%s 复生为%s；本关复生%d/%d" % [log_unit(body),log_unit(raised),revival_count,revival_limit],{"actor":id,"corpse_id":body.id})
	return raised

func automatic_insert_index(order: Array, start: int, speed: int) -> int:
	for i in range(start,order.size()):
		var queued := unit(order[i])
		if queued.get("autonomous",false) and int(queued.speed) < speed: return i
	return order.size()

func begin_phase(team: String):
	if team == "undead": revive_corpses()
	for u in units:
		if not u.alive or u.corpse or u.team != team: continue
		u.bruise_active = int(u.get("bruises",0))
		u.auto_done = false
		u.waited = false
		u.braced = false
		u.protecting = false
		u.stun_active = u.stunned
		u.disarm_active = u.disarmed
		u.ap = u.max_ap

func finish_unit(u: Dictionary):
	if not u.alive or u.corpse or winner != "": return
	var stacks := int(u.get("wounds",0))
	if stacks > 0:
		u.wounds = floori(stacks / 2.0)
		hit(u,u,stacks,"创伤",true)
		if u.alive: emit("status", "%s 创伤衰减为%d层" % [log_unit(u),u.wounds])
	u.bruises = maxi(0,int(u.get("bruises",0))-int(u.get("bruise_active",0)))
	u.bruise_active = 0

func finish_phase(team: String):
	for u in units:
		if u.team != team: continue
		if u.stun_active: u.stunned = false
		if u.disarm_active: u.disarmed = false
		u.stun_active = false
		u.disarm_active = false

func begin_humans():
	finish_phase("undead")
	if winner != "": return
	phase = "human"
	human_index = 0
	begin_phase("human")
	emit("turn", "敌方回合：按固定速度顺序行动")
	skip_dead()

func skip_dead():
	while human_index < human_order.size() and not unit(human_order[human_index]).alive: human_index += 1
	if human_index >= human_order.size() and winner == "":
		finish_phase("human")
		phase = "undead"
		round_number += 1
		begin_phase("undead")
		undead_order = undead_base_order.duplicate()
		undead_index = 0
		emit("turn", "第%d回合：亡灵各单位AP恢复至自身上限，缚灵先于自动单位，各组按速度行动" % round_number)
		skip_undead()

func advance_human():
	finish_unit(unit(human_order[human_index]))
	if winner != "": return
	human_index += 1
	skip_dead()

func advance_undead():
	var id := active_undead()
	if id == "": return
	undead_index = undead_order.find(id)
	finish_unit(unit(id))
	unit(id).auto_done = true
	undead_index += 1
	emit("turn","%s 行动结束" % log_unit(unit(id)))
	skip_undead()

func skip_undead():
	if phase != "undead" or winner != "": return
	while undead_index < undead_order.size():
		var u := unit(undead_order[undead_index])
		if u.is_empty() or not u.alive or u.corpse:
			undead_index += 1
			continue
		break
	if undead_index >= undead_order.size(): begin_humans()
