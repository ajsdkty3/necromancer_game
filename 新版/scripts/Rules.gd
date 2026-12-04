extends RefCounted
## 独立规则模拟器。所有坐标为 [x,y]；动作与观测均可 JSON 序列化。
const DIRS = [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0), Vector2i(0,-1)]
var definitions: Dictionary
var setup: Dictionary
var units: Array = []
var obstacles: Array = []
var width: int
var height: int
var domination: int
var cap: int
var regen: int
var round_number := 1
var phase := "undead"
var winner := ""
var human_order: Array = []
var human_index := 0
var history: Array = []
var events: Array = []
var simulation := false
var rng := RandomNumberGenerator.new()

func _init(seed_override: int = -1, load_setup: bool = true, level: int = 1, custom_setup: Dictionary = {}):
	if not load_setup: return
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
	setup = custom_setup.duplicate(true) if not custom_setup.is_empty() else JSON.parse_string(FileAccess.get_file_as_string("res://data/level_%02d.json" % level))
	if seed_override >= 0: rng.seed = seed_override
	elif setup.seed != null: rng.seed = int(setup.seed)
	else: rng.randomize()
	width = int(setup.width)
	height = int(setup.height)
	for p in setup.obstacles: obstacles.append(packed(cell(p)))
	domination = int(setup.domination)
	cap = int(setup.cap)
	regen = int(setup.regen)
	for entry in setup.units:
		var d: Dictionary = definitions[entry.type]
		var u: Dictionary = entry.duplicate(true)
		u.name = d.get("name",u.name)
		u.position = packed(cell(u.position))
		u.merge({"wounds":0,"bruises":0,"bruise_active":0,"auto_done":false, "hp":int(d.hp), "max_hp":int(d.hp), "ap":int(d.ap), "max_ap":int(d.ap), "speed":int(d.speed), "alive":true, "corpse":false, "braced":false, "protecting":false, "disarmed":false, "stunned":false, "disarm_active":false, "stun_active":false})
		units.append(u)
		if u.team == "human": human_order.append(u.id)
	# 只在开局随机同速单位的相对顺序，之后各回合沿用。
	for i in range(human_order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp = human_order[i]
		human_order[i] = human_order[j]
		human_order[j] = temp
	human_order.sort_custom(func(a, b): return unit(a).speed > unit(b).speed)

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
	return {"units":units.duplicate(true), "width":width, "height":height, "obstacles":obstacles.duplicate(true), "domination":domination, "cap":cap, "regen":regen, "round":round_number, "phase":phase, "winner":winner, "human_order":human_order.duplicate(), "human_index":human_index, "definitions":definitions.duplicate(true), "rng_seed":str(rng.seed)}

static func log_unit(u: Dictionary) -> String:
	return "%s(%d,%d)" % [u.name,int(u.position[0]),int(u.position[1])]

func emit(kind: String, message: String, extra: Dictionary = {}):
	if simulation: return
	var e := {"kind":kind, "message":message, "state":observation()}
	e.merge(extra)
	events.append(e)

func uses_domination(u: Dictionary) -> bool:
	return u.team == "undead" and not u.get("autonomous",false)

func resource(u: Dictionary) -> int:
	return domination if uses_domination(u) else int(u.ap)

func active_hollow() -> String:
	if phase != "undead" or winner != "": return ""
	for u in units:
		if u.alive and not u.corpse and u.team == "undead" and u.get("autonomous",false) and not u.get("auto_done",false): return u.id
	return ""

func player_turn() -> bool:
	return phase == "undead" and winner == "" and active_hollow() == ""

func can_act(u: Dictionary) -> bool:
	if u.is_empty() or winner != "" or not u.alive or u.corpse or u.stunned or u.team != phase: return false
	if phase == "undead":
		var automatic := active_hollow()
		return u.id == automatic if automatic != "" else not u.get("autonomous",false)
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

func attack_range(u: Dictionary, p: Vector2i, special: bool = false) -> bool:
	var origin := cell(u.position)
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
			result.append(target.id)
	return result

func actions(id: String, include_moves: bool = true) -> Array:
	var u := unit(id)
	var result: Array = []
	if not can_act(u): return result
	var d: Dictionary = definitions[u.type]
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
		elif d.normal in ["CRUSH_ADVANCE","LACERATE","BITE","CHOP","SHOOT","THRUST","CARVE","STONE","HAMSTRING","SNIPE"] and not u.disarmed:
			for target in units:
				if target.alive and target.id != id and attack_range(u,cell(target.position)):
					result.append({"actor":id,"kind":d.normal,"target":target.id})
	if resource(u) >= int(d.special_cost):
		for target in special_targets(id): result.append({"actor":id, "kind":d.special, "target":target})
	return result

func validate(a: Dictionary) -> bool:
	if winner != "": return false
	if a.get("kind") == "END_TURN": return player_turn()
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
	if uses_domination(u): domination -= amount
	else: u.ap -= amount
	emit("resource", "%s 花费%d%s" % [log_unit(u), amount, "支配力" if uses_domination(u) else "AP"])

func execute(a: Dictionary) -> Array:
	events = []
	a = normalize_action(a)
	if not validate(a):
		emit("invalid", "动作不可用：检查回合、资源、目标和状态")
		return events.duplicate(true)
	if not simulation: history.append(a.duplicate(true))
	if a.kind == "END_TURN":
		begin_humans()
	elif a.kind == "END_AUTO":
		finish_unit(unit(a.actor))
		unit(a.actor).auto_done = true
		emit("turn", "%s 自动行动结束" % log_unit(unit(a.actor)))
	elif a.kind == "END_UNIT":
		advance_human()
	else:
		var u := unit(a.actor)
		var d: Dictionary = definitions[u.type]
		match a.kind:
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
			"CHOP", "SHOOT", "FRENZY", "WEAK_SHOT", "THRUST", "SOUL_DRAIN", "CARVE", "STONE", "HAMSTRING", "SNIPE", "CRUSH_ADVANCE", "SMASH", "LACERATE", "BLOODLETTING", "BITE", "EXECUTION":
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
					# 摄魂按实际承伤单位扣血量恢复，模拟模式也使用同一结算。
					var receiver := protector(target)
					if receiver.is_empty(): receiver = target
					var prior_hp := int(receiver.hp)
					var old_cell := cell(target.position)
					hit(u,target,int(d.damage) * (2 if a.kind in ["WEAK_SHOT","SMASH","EXECUTION"] else 1),title,false,int(target.wounds) if a.kind == "EXECUTION" and not target.corpse else 0)
					if a.kind == "CRUSH_ADVANCE" and target.alive and not target.corpse and winner == "":
						if knockback(u,target) and u.alive and winner == "" and not blocked(old_cell):
							force_move(u,old_cell,"碾进跟进")
					if a.kind == "SOUL_DRAIN" and u.alive:
						var healing := mini(int(u.max_hp)-int(u.hp),prior_hp-int(receiver.hp))
						u.hp += healing
						emit("heal", "%s 摄魂恢复%d生命，HP %d/%d" % [log_unit(u),healing,u.hp,u.max_hp], {"target":u.id})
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
	hit(source, target, int(definitions[source.type].damage), "架镰移动触发")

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
	var raw_base := int(definitions[source.type].damage)
	var multiplier := 2 if reason in ["弱点射击","竖批","重砸","行刑"] else 1
	if not independent and reason != "架镰先击" and int(source.get("bruises",0)) > 0: base_damage = maxi(0,raw_base-int(source.get("bruises",0))) * multiplier
	var amount := base_damage + trait_bonus
	var unit_damage := int(definitions[source.type].damage)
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
	u.alive = false
	u.braced = false
	u.protecting = false
	emit("death", "%s %s" % [log_unit(u), "被摧毁" if u.corpse else "阵亡"], {"target":u.id})
	if not u.corpse and u.team != "undead":
		var remains: Dictionary = u.duplicate(true)
		remains.merge({"id":u.id + "_corpse", "name":"尸体", "team":"neutral", "type":"corpse", "hp":10, "max_hp":10, "alive":true, "corpse":true, "ap":0, "max_ap":0, "disarmed":false, "stunned":false, "disarm_active":false, "stun_active":false}, true)
		units.append(remains)
		emit("corpse", "%s 留下%s，10生命，占据原格" % [log_unit(u),log_unit(remains)])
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

func begin_phase(team: String):
	for u in units:
		if not u.alive or u.corpse or u.team != team: continue
		u.bruise_active = int(u.get("bruises",0))
		u.auto_done = false
		u.braced = false
		u.protecting = false
		u.stun_active = u.stunned
		u.disarm_active = u.disarmed
		if not uses_domination(u): u.ap = u.max_ap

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
		if team == "undead" and not u.get("autonomous",false): finish_unit(u)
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
		domination = mini(cap, domination + regen)
		begin_phase("undead")
		emit("turn", "第%d回合：亡灵恢复%d支配力" % [round_number, regen])

func advance_human():
	finish_unit(unit(human_order[human_index]))
	if winner != "": return
	human_index += 1
	skip_dead()
