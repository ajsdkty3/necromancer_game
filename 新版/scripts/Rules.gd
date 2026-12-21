extends RefCounted
## 独立规则模拟器。所有坐标为 [x,y]；动作与观测均可 JSON 序列化。
const Elite = preload("res://scripts/EliteActions.gd")
const Traits = preload("res://scripts/SacrificeTraits.gd")
const BANDIT_MAX_MORALE := 10
const SKELETON_TYPES := ["skeleton","skeleton_bow","skeleton_spear","skeleton_sword","skeleton_hammer","skeleton_chain"]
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
var first_team := "undead"
var initiative_dice: Dictionary = {}
var winner := ""
var human_order: Array = []
var human_index := 0
var bandit_focus_id := ""
var undead_order: Array = []
var undead_base_order: Array = []
var undead_index := 0
var history: Array = []
var events: Array = []
var hollow_command: Dictionary = {}
var simulation := false
var effect_depth := 0
var initial_team_sizes: Dictionary = {}
var morale_half_loss_applied: Dictionary = {}
var relics: Array = []
var relic_round := -1
var rng := RandomNumberGenerator.new()

func _init(seed_override: int = -1, load_setup: bool = true, level: int = 1, custom_setup: Dictionary = {}):
	if not load_setup: return
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
	setup = custom_setup.duplicate(true) if not custom_setup.is_empty() else JSON.parse_string(FileAccess.get_file_as_string("res://data/level_%02d.json" % level))
	if seed_override >= 0: rng.seed = seed_override
	elif setup.seed != null: rng.seed = int(setup.seed)
	else: rng.randomize()
	relics = setup.get("relics",[]).duplicate()
	width = int(setup.width)
	height = int(setup.height)
	for p in setup.obstacles: obstacles.append(packed(cell(p)))
	domination = 0
	cap = 0
	regen = 0
	for entry in setup.units:
		var d: Dictionary = definitions[entry.type]
		var u: Dictionary = entry.duplicate(true)
		u.name = follower_name(u,str(d.name))
		u.position = packed(cell(u.position))
		u.deployment_position = u.position.duplicate()
		u.merge({"wounds":0,"bruises":0,"bruise_active":0,"auto_done":false,"hp":int(d.hp), "max_hp":int(d.hp), "ap":int(d.ap), "max_ap":int(d.ap), "speed":int(d.speed), "alive":true, "corpse":false, "braced":false, "protecting":false, "disarmed":false, "stunned":false, "disarm_active":false, "stun_active":false})
		u.max_ap += int(u.get("ap_bonus",0))+Traits.ap_bonus(u.get("sacrifice_traits",[]))
		u.ap = u.max_ap
		if u.team == "human" and u.get("faction","") == "bandit":
			u.morale = BANDIT_MAX_MORALE
			u.max_morale = BANDIT_MAX_MORALE
		units.append(u)
		initial_team_sizes[u.team] = int(initial_team_sizes.get(u.team,0))+1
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
	undead_order.sort_custom(initial_order)
	undead_base_order = undead_order.duplicate()
	for u in units:
		if u.team == "undead":
			for key in u.get("sacrifice_traits",[]): heal_unit(u,int(Traits.EFFECTS.get(key,{}).get("regen",0)))
	trigger_relics()


func roll_initiative(seed_value := -1):
	if not initiative_dice.is_empty(): return
	var dice := RandomNumberGenerator.new()
	if seed_value < 0: dice.randomize()
	else: dice.seed = seed_value
	var undead_roll := dice.randi_range(1,6)
	var human_roll := dice.randi_range(1,6)
	while undead_roll == human_roll:
		undead_roll = dice.randi_range(1,6)
		human_roll = dice.randi_range(1,6)
	initiative_dice = {"undead":undead_roll,"human":human_roll}
	first_team = "undead" if undead_roll > human_roll else "human"
	if first_team == "human":
		relic_round = -1
		begin_humans(false)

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
	return {"units":units.duplicate(true), "width":width, "height":height, "obstacles":obstacles.duplicate(true), "domination":domination, "cap":cap, "regen":regen, "round":round_number, "phase":phase,"first_team":first_team,"initiative_dice":initiative_dice.duplicate(),"winner":winner, "human_order":human_order.duplicate(), "human_index":human_index,"bandit_focus_id":bandit_focus_id, "undead_order":undead_order.duplicate(), "undead_index":undead_index, "undead_base_order":undead_base_order.duplicate(), "definitions":definitions.duplicate(true), "rng_seed":str(rng.seed), "rng_state":str(rng.state),"hollow_command":hollow_command.duplicate(true),"relics":relics.duplicate(),"relic_round":relic_round,"initial_team_sizes":initial_team_sizes.duplicate(true),"morale_half_loss_applied":morale_half_loss_applied.duplicate(true)}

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

func player_turn() -> bool:
	return active_undead() != "" and active_hollow() == ""


static func follower_name(u: Dictionary, name: String) -> String:
	return "召唤" + name if u.get("temporary",false) else name

static func follower_prefix(u: Dictionary) -> String:
	if u.type == "pale_lady": return "主角"
	return "仆从" if u.get("autonomous",false) or str(u.type).begins_with("hollow_") else "亲信"

static func effective_definition(defs: Dictionary, u: Dictionary) -> Dictionary:
	var d: Dictionary = defs[u.type].duplicate(true)
	if u.has("skeleton_summons_left"):
		d.erase("command_costs")
		d["extra_actions"] = d.get("extra_actions",{})
		d.extra_actions.SUMMON_SKELETON = {"name":"召唤骷髅","cost":2,"remaining":int(u.skeleton_summons_left),"summon_name":defs[str(u.get("battle_summon_type","hollow_skeleton_sword"))].name}
		d.extra_actions.REVIVE_CORPSE = {"name":"复生尸体","cost":4,"summon_name":defs[str(u.get("corpse_summon_type","hollow_skeleton_sword"))].name}
	d.ap = int(d.ap)+int(u.get("ap_bonus",0))+Traits.ap_bonus(u.get("sacrifice_traits",[]))
	d.damage = int(d.damage)+int(u.get("damage_bonus",0))+int(u.get("blessing",0))+int(u.get("battle_damage_bonus",0))
	return d

func unit_definition(u: Dictionary) -> Dictionary:
	return effective_definition(definitions,u)

func can_act(u: Dictionary) -> bool:
	if u.is_empty() or winner != "" or not u.alive or u.corpse or u.stunned or u.get("morale_collapsed",false) or u.team != phase: return false
	if phase == "undead":
		return u.id == active_undead()
	return (human_index < human_order.size() and human_order[human_index] == u.id)

func paths(id: String) -> Dictionary:
	var u := unit(id)
	if not can_act(u) or u.get("rooted",false) or u.get("entangled",false): return {}
	var start := cell(u.position)
	var bandit: bool = u.team == "human" and u.get("faction","") == "bandit"
	var found := {start: []}
	var queue := [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if found[p].size() >= resource(u): continue
		for dir in DIRS:
			var next: Vector2i = p + dir
			if blocked(next) or found.has(next): continue
			if bandit and not bandit_can_enter(u,next): continue
			var path: Array = found[p].duplicate()
			path.append(packed(next))
			found[next] = path
			queue.append(next)
	found.erase(start)
	return found

func bandit_can_enter(actor: Dictionary, destination: Vector2i) -> bool:
	var probe := actor.duplicate()
	probe.position = packed(destination)
	if not surrounded_by(probe,"undead",units): return true
	var moved := units.duplicate()
	moved[units.find(actor)] = probe
	for enemy in moved:
		if enemy.team != "undead" or not adjacent4(destination,cell(enemy.position)): continue
		if surrounded_by(enemy,"human",moved): return true
	return false

func surrounded(actor: Dictionary, target: Dictionary, allow_friendly := false) -> bool:
	if target.corpse or (target.team == actor.team and not allow_friendly): return false
	return surrounded_by(target,actor.team,units)

static func surrounded_by(target: Dictionary, attacking_team: String, battlefield_units: Array) -> bool:
	if target.corpse or not target.alive: return false
	var occupied: Dictionary = {}
	for u in battlefield_units:
		if u.alive and adjacent4(cell(u.position),cell(target.position)) and ((not u.corpse and u.team == attacking_team) or (attacking_team == "undead" and u.corpse)):
			occupied[cell(u.position)] = true
	return occupied.size() >= 3

func attack_range(u: Dictionary, p: Vector2i, special: bool = false, kind: String = "") -> bool:
	if kind == "": kind = definitions[u.type].special if special else definitions[u.type].normal
	if Elite.handles(kind): return Elite.in_range(self,u,p,kind)
	if kind == "SWEEP": return adjacent8(cell(u.position),p)
	if kind in ["SCREAM","DETONATE","PLAGUE"]: return area_contains(u,p)
	if kind == "SWAP": return adjacent8(cell(u.position),p)
	var origin := cell(u.position)
	if kind == "": kind = definitions[u.type].special if special else definitions[u.type].normal
	if kind in ["CLEAVE","GUARD_ALLY","DEVOUR","SHACKLE"]: return adjacent4(origin,p)
	if kind == "BLESSING":
		var delta := (p-origin).abs()
		return maxi(delta.x,delta.y) <= 4
	if int(definitions[u.type].get("cross_range",0)) > 0:
		var delta := p-origin
		return delta != Vector2i.ZERO and (delta.x == 0 or delta.y == 0) and absi(delta.x)+absi(delta.y) <= int(definitions[u.type].cross_range)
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
		if target.alive and target.id != id and attack_range(u,cell(target.position),true) and surrounded(u,target,true):
			if int(definitions[u.type].get("ranged_range",0)) > 0 and not clear_shot(u,target): continue
			result.append(target.id)
	return result

static func is_hollow(u: Dictionary) -> bool:
	return u.team == "undead" and u.get("autonomous",false)

func can_command(u: Dictionary, kind: String) -> bool:
	if not can_act(u) or u.get("autonomous",false) or u.has("skeleton_summons_left"): return false
	var costs: Dictionary = definitions[u.type].get("command_costs",{})
	return costs.has(kind) and resource(u) >= int(costs[kind])

func actions(id: String, include_moves: bool = true) -> Array:
	var u := unit(id)
	var result: Array = []
	if not can_act(u): return result
	var d: Dictionary = unit_definition(u)
	if include_moves:
		for p in paths(id): result.append({"actor":id, "kind":"MOVE", "cell":packed(p)})
	for kind in ["SCATTER","AUTO_ATTACK"]:
		if can_command(u,kind): result.append({"actor":id,"kind":kind})
	if include_moves:
		for kind in ["ORDER_ATTACK","ORDER_DEFEND"]:
			if not can_command(u,kind): continue
			for y in height:
				for x in width:
					result.append({"actor":id,"kind":kind,"cell":[x,y]})
	if resource(u) >= int(d.normal_cost):
		if d.normal == "PROTECT" and not u.protecting:
			result.append({"actor":id, "kind":"PROTECT"})
		elif d.normal == "BRACE" and not u.braced and not u.disarmed:
			result.append({"actor":id, "kind":"BRACE"})
			for target in units:
				if target.alive and not target.corpse and target.id != id and adjacent8(cell(u.position), cell(target.position)):
					result.append({"actor":id, "kind":"BRACE", "target":target.id})
		elif d.normal in ["SCREAM","DETONATE","PLAGUE"] and not u.disarmed:
			result.append({"actor":id,"kind":d.normal})
		elif d.normal == "SWEEP" and not u.disarmed:
			result.append({"actor":id, "kind":"SWEEP"})
		elif d.normal == "SLAUGHTER" and not u.disarmed:
			for direction in DIRS:
				var destination: Vector2i = cell(u.position)+direction
				if inside(destination): result.append({"actor":id,"kind":d.normal,"cell":packed(destination)})
		elif d.normal == "BLESSING" and not u.disarmed:
			for target in units:
				if target.alive and not target.corpse and target.team == u.team and attack_range(u,cell(target.position)):
					result.append({"actor":id,"kind":d.normal,"target":target.id})
		elif d.normal in ["EXECUTION","CRUSH_ADVANCE","LACERATE","BITE","CHOP","SHOOT","SLASH","SCRATCH","CARVE","STONE","HAMSTRING","REND","CLEAVE","BLOOD_HOOK"] and not u.disarmed:
			for target in units:
				if target.alive and target.id != id and attack_range(u,cell(target.position)):
					if (d.normal == "REND" or d.get("enemy_only",false)) and (target.team == u.team or (target.corpse and not d.get("can_attack_corpses",false))): continue
					result.append({"actor":id,"kind":d.normal,"target":target.id})
	for kind in d.get("extra_actions",{}):
		if Elite.handles(kind): continue
		if kind == "SUMMON_SKELETON":
			if int(u.skeleton_summons_left) > 0 and resource(u) >= int(d.extra_actions[kind].cost):
				for position in attack_area_cells(u,3):
					if not blocked(cell(position)):
						result.append({"actor":id,"kind":"SUMMON_SKELETON","cell":position})
			continue
		if kind == "REVIVE_CORPSE":
			if resource(u) >= int(d.extra_actions[kind].cost):
				for target in units:
					if target.alive and target.corpse and target.position in attack_area_cells(u,4):
						result.append({"actor":id,"kind":"REVIVE_CORPSE","target":target.id})
			continue
		if kind == "SWEEP":
			if not u.disarmed and resource(u) >= int(d.extra_actions[kind].cost): result.append({"actor":id,"kind":kind})
			continue
		if resource(u) < int(d.extra_actions[kind].cost): continue
		if kind in ["CLEAVE","EXECUTION","DEVOUR","SHACKLE"] and u.disarmed: continue
		for target in units:
			if not target.alive or target.id == id: continue
			if kind == "SWAP":
				if target.corpse or target.team != u.team or not adjacent8(cell(u.position),cell(target.position)): continue
			elif not adjacent4(cell(u.position),cell(target.position)): continue
			if kind == "DEVOUR" and not target.corpse: continue
			result.append({"actor":id,"kind":kind,"target":target.id})
	result.append_array(Elite.actions(self,u))
	if resource(u) >= int(d.special_cost):
		for target in special_targets(id): result.append({"actor":id, "kind":d.special, "target":target})
	return result

func can_wait(id: String) -> bool:
	if id.is_empty() or not player_turn() or id != active_undead(): return false
	var actor := unit(id)
	if not can_act(actor) or int(actor.get("waited_round",-1)) == round_number: return false
	for other_id in undead_order.slice(undead_order.find(id)+1):
		var other := unit(other_id)
		if not other.is_empty() and other.alive and not other.corpse: return true
	return false

func validate(a: Dictionary) -> bool:
	if winner != "": return false
	if a.get("kind") == "WAIT": return can_wait(str(a.get("actor","")))
	if a.get("kind") in ["END_TURN","END_ALL"]: return player_turn()
	if a.get("kind") == "END_UNDEAD": return phase == "undead" and player_turn() and a.get("actor") == active_undead()
	if a.get("kind") == "END_AUTO": return active_hollow() != "" and a.get("actor") == active_hollow()
	if a.get("kind") == "END_UNIT": return phase == "human" and human_index < human_order.size() and a.get("actor") == human_order[human_index]
	var normalized := normalize_action(a)
	if a.get("kind") in ["ORDER_ATTACK","ORDER_DEFEND"]:
		var destination = normalized.get("cell")
		var id := str(a.get("actor",""))
		return destination is Array and destination.size() == 2 and inside(cell(destination)) and can_command(unit(id),a.kind) and normalized == {"actor":id,"kind":a.kind,"cell":destination}
	if a.get("kind") == "MOVE":
		normalized.erase("dog_target")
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
	if a.kind == "END_ALL":
		emit("turn","结束本轮所有剩余己方单位行动")
		while phase == "undead" and winner == "" and active_undead() != "":
			advance_undead()
	elif a.kind == "WAIT":
		var actor := unit(a.actor)
		actor.waited_round = round_number
		undead_index = undead_order.find(actor.id)
		undead_order.remove_at(undead_index)
		undead_order.append(actor.id)
		skip_undead()
		emit("turn","%s 等待，移到本轮行动队列末尾" % log_unit(actor))
	elif a.kind in ["END_TURN","END_UNDEAD"]:
		advance_undead()
	elif a.kind == "END_AUTO":
		advance_undead()
	elif a.kind == "END_UNIT":
		advance_human()
	else:
		var u := unit(a.actor)
		var d: Dictionary = unit_definition(u)
		if is_hollow(u) and hollow_command.get("kind","") == "ORDER_ATTACK" and int(u.ap) == int(u.max_ap):
			if a.kind in ["SCRATCH","REND","CHOP","SHOOT","CARVE","STONE","HAMSTRING","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","CLEAVE","SWEEP","SLAUGHTER","SCREAM","DETONATE","PLAGUE","BLOOD_HOOK"]:
				u.order_opening_advance = true
		if Elite.handles(a.kind):
			Elite.execute(self,u,a)
		else:
			match a.kind:
				"SWAP":
					var target := unit(a.target)
					var origin: Array = u.position.duplicate()
					var destination: Array = target.position.duplicate()
					spend(u,int(d.extra_actions.SWAP.cost))
					clear_entanglement(u)
					clear_entanglement(target)
					u.position = destination
					target.position = origin
					for moved in [u,target]:
						moved.braced = false
						moved.protecting = false
						moved.erase("protect_target")
					emit("swap","%s 与 %s 换位" % [log_unit(u),log_unit(target)],{"actor":u.id,"target":target.id,"from":origin,"to":destination})
				"DEVOUR":
					var corpse := unit(a.target)
					var healing := int(corpse.hp)
					spend(u,int(d.extra_actions.DEVOUR.cost))
					die(corpse)
					heal_unit(u,healing)
				"SCATTER","ORDER_ATTACK","ORDER_DEFEND","AUTO_ATTACK":
					spend(u,int(d.command_costs[a.kind]))
					hollow_command = a.duplicate(true)
					hollow_command.origin = u.position.duplicate()
					for follower in units:
						follower.defend_steps = 0
						follower.defend_arrived_column = -1
					var title: String = {"SCATTER":"分散","ORDER_ATTACK":"进攻命令","ORDER_DEFEND":"防御命令","AUTO_ATTACK":"自动攻击"}[a.kind]
					var destination := " → (%d,%d)" % a.cell if a.has("cell") else ""
					emit("order","%s 下令：%s%s" % [log_unit(u),title,destination])
				"SUMMON_SKELETON":
					spend(u,int(d.extra_actions.SUMMON_SKELETON.cost))
					u.skeleton_summons_left -= 1
					var id := "%s_skeleton_%d" % [u.id,int(u.skeleton_summons_left)]
					var acted_and_current := undead_order.slice(0,undead_order.find(u.id)+1)
					var kind: String = str(u.get("battle_summon_type","hollow_skeleton_sword"))
					summon_battle_unit(kind,id,a.cell,true,acted_and_current)
					var summoned := unit(id)
					summoned.hunt_nearest = true
					emit("summon","%s 召唤了%s，剩余%d次" % [log_unit(u),definitions[kind].name,u.skeleton_summons_left],{"target":id})
				"REVIVE_CORPSE":
					var corpse := unit(a.target)
					var position: Array = corpse.position.duplicate()
					spend(u,int(d.extra_actions.REVIVE_CORPSE.cost))
					var id := "%s_revived_%d" % [u.id,units.size()]
					var acted_and_current := undead_order.slice(0,undead_order.find(u.id)+1)
					var kind: String = str(u.get("corpse_summon_type","hollow_skeleton_sword"))
					die(corpse)
					summon_battle_unit(kind,id,position,true,acted_and_current)
					unit(id).hunt_nearest = true
					emit("summon","%s 消耗尸体，复生了%s" % [log_unit(u),definitions[kind].name],{"target":id})
				"BLESSING":
					var target := unit(a.target)
					spend(u,int(d.normal_cost))
					var previous := int(target.get("blessing",0))
					var bonus := maxi(previous,int(d.damage))
					target.blessing = bonus
					var increase := bonus-previous
					target.max_hp += increase
					target.hp += increase
					emit("status","%s 获得冥祝：最大生命和基础伤害各+%d" % [log_unit(target),bonus],{"target":target.id,"effect":"blessing"})
				"MOVE":
					u.order_opening_advance = false
					if u.type in ["dog","hollow_dog","bound_dog"] and a.has("dog_target"):
						u.dog_target = a.dog_target
					var steps_before := int(u.ap)
					if u.team == "undead" and hollow_command.get("kind","") == "ORDER_DEFEND" and cell(u.position).x == cell(hollow_command.cell).x:
						u.defend_arrived_column = cell(hollow_command.cell).x
					walk(u, paths(u.id)[cell(a.cell)])
					if u.team == "undead" and hollow_command.get("kind","") == "ORDER_DEFEND":
						u.defend_steps = int(u.get("defend_steps",0))+steps_before-int(u.ap)
						if cell(u.position).x == cell(hollow_command.cell).x:
							u.defend_arrived_column = cell(hollow_command.cell).x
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
					var cells := slaughter_cells(u,cell(a.cell))
					var targets: Array = []
					for position in cells:
						var victim := occupant(position)
						if victim.is_empty(): continue
						targets.append(victim.id)
					emit("attack","%s 使用%s" % [log_unit(u),d.normal_name],{"actor":u.id,"targets":targets,"affected_cells":cells.map(packed)})
					for id in targets:
						if winner != "": break
						var victim := unit(id)
						if not victim.alive: continue
						hit(u,victim,int(d.damage),d.normal_name,false,0,1,false)
						apply_wounds(victim,int(d.get("wound_stacks",2)))
				"SCREAM","DETONATE","PLAGUE":
					spend(u,int(d.normal_cost))
					resolve_undead_area(u)
				"SWEEP":
					spend(u, int(d.get("extra_actions",{}).get("SWEEP",{}).get("cost",d.normal_cost)))
					var targets: Array = []
					for target in units:
						if target.alive and target.id != u.id and adjacent8(cell(u.position), cell(target.position)): targets.append(target.id)
					emit("attack", "%s 使用横扫" % log_unit(u), {"actor":u.id,"targets":targets,"affected_cells":attack_area_cells(u,1)})
					for id in targets:
						if winner != "": break
						if unit(id).alive: hit(u, unit(id), int(d.damage), "横扫",false,0,1,false,false)
				"CHOP","SHOOT","SLASH","SCRATCH","CARVE","STONE","HAMSTRING","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","CLEAVE","REND","BLOOD_HOOK","SHACKLE":
					u.defend_steps = 0
					if a.kind == "BITE" and u.type in ["dog","hollow_dog","bound_dog"]:
						u.dog_target = a.target
					resolve_attack(u,a,d)
				_:
					spend(u, int(d.special_cost))
					var target := unit(a.target)
					emit("attack", "%s 使用%s" % [log_unit(u), d.special_name], {"actor":u.id, "targets":[target.id]})
					hit(u, target, int(d.damage), d.special_name)
					if target.alive and not target.corpse and winner == "":
						if a.kind == "DISARM": target.disarmed = true
						if a.kind == "BASH": target.stunned = true
						if a.kind in ["DISARM", "BASH"]:
							target.braced = false
							if a.kind == "BASH": target.protecting = false
							emit("status", "%s：%s（下个所属阵营回合无法%s）" % [log_unit(target), "缴械" if a.kind == "DISARM" else "眩晕", "攻击" if a.kind == "DISARM" else "行动"])
	if phase == "undead" and winner == "": skip_undead()
	return events.duplicate(true)

func resolve_attack(u: Dictionary, a: Dictionary, d: Dictionary):
	if u.type == "gor" and u.team == "human" and a.kind in ["BLOOD_HOOK","SHACKLE"]:
		u.gor_attack_round = round_number
		u.gor_last_target = a.target
	var action: Dictionary = d.get("extra_actions",{}).get(a.kind,{"cost":d.normal_cost,"name":d.normal_name})
	spend(u,int(action.cost))
	if d.get("growth_on_attack",false):
		u.growth_hits = int(u.get("growth_hits",0))+1
	var target := unit(a.target)
	var projectile: Dictionary = {}
	if d.has("ranged_range") and a.kind != "SHACKLE":
		var trace := shot_trace(u,cell(target.position))
		projectile = {"shape":"stone" if a.kind == "STONE" else "arrow","from":u.position.duplicate(),"to":trace.cell}
		if trace.get("blocked",false):
			emit("attack","%s 使用%s，弹道被障碍物挡住" % [log_unit(u),action.name],{"actor":u.id,"targets":[],"impact_cell":trace.cell,"projectile":projectile})
			return
		var intercepted: Dictionary = trace.target
		if intercepted.id != target.id:
			emit("intercept","%s 瞄准%s，改为命中遮挡单位%s" % [log_unit(u),log_unit(target),log_unit(intercepted)])
		target = intercepted
	var target_origin: Array = target.position.duplicate()
	var encircled := surrounded(u,target)
	var multiplier := 1
	var trait_push: bool = surrounded(u,target,true) and "brute" in u.get("sacrifice_traits",[])
	var strikes := (2 if a.kind == "CHOP" else 1)
	var wounds := int({"CARVE":1,"HAMSTRING":4,"BITE":1}.get(a.kind,0))
	if a.kind == d.normal: wounds = int(d.get("wound_stacks",wounds))
	var title: String = action.name + ("（围杀）" if encircled else "")
	for strike in range(strikes):
		if not target.alive or winner != "": break
		var attack_event := {"actor":u.id,"targets":[target.id]}
		if not projectile.is_empty(): attack_event.projectile = projectile
		emit("attack","%s 使用%s（第%d击）" % [log_unit(u),title,strike+1],attack_event)
		var extra_damage := int(target.wounds) if a.kind == "EXECUTION" else 0
		if a.kind == "LACERATE": extra_damage = 4 if int(target.wounds) > 0 else 0
		var scaled := attack_base(u,target)
		hit(u,target,int(d.damage)*multiplier,title,false,extra_damage,multiplier,true,true,false,not projectile.is_empty())
		if a.kind == "EXECUTION" and not target.corpse:
			target.wounds = maxi(0,int(target.wounds)-extra_damage)
			if extra_damage > 0: emit("status","%s 行刑消耗%d层创伤" % [log_unit(target),extra_damage],{"target":target.id})
		apply_wounds(target,scaled if d.get("wound_scale",false) else wounds)
		if d.get("heal_scale",false): heal_unit(u,scaled)
	if a.kind == "BLOOD_HOOK" and target.alive and winner == "":
		var direction := Vector2i.LEFT if u.team == "human" else Vector2i.RIGHT
		var destination := cell(u.position)+direction
		while inside(destination) and blocked(destination) and occupant(destination).get("id","") != target.id: destination += direction
		if inside(destination) and destination != cell(target.position): force_move(target,destination,"被血钩拖动")
	if (a.kind == "SHACKLE" or (a.kind == d.normal and d.get("root_on_hit",false))) and target.alive and not target.corpse and winner == "" and not target.get("rooted",false):
		target.rooted = true
		target.root_active = false
		emit("status","%s 定身：下个所属回合不能主动移动" % log_unit(target),{"target":target.id})
	if not target.alive or target.corpse or winner != "": return
	if (a.kind == "CRUSH_ADVANCE" or d.get("push_on_hit",false)) and not trait_push: knockback(u,target)
	if d.get("follow_push",false) and target.position != target_origin and not blocked(cell(target_origin)):
		force_move(u,cell(target_origin),"击退后跟进")
	if d.get("pull_on_hit",false):
		var direction := cell(u.position)-cell(target.position)
		var destination := cell(target.position)+Vector2i(signi(direction.x),signi(direction.y))
		if not blocked(destination): force_move(target,destination,"被勾拽")
	if d.get("entangle_on_hit",false):
		var links: Array = u.get("entangled_targets",[])
		if target.id not in links: links.append(target.id)
		u.entangled_targets = links
		refresh_entanglements()
		emit("status","%s 与%s陷入纠缠，双方无法主动移动" % [log_unit(u),log_unit(target)],{"actor":u.id,"target":target.id,"effect":"entangled"})
	if a.kind == "STONE" or d.get("bruise_on_hit",false):
		target.bruises = 1
		target.bruise_active = 0
		emit("status","%s 挫伤：基础伤害－1，持续一回合" % log_unit(target),{"target":target.id})

func apply_wounds(target: Dictionary, stacks: int):
	if stacks <= 0 or not target.alive or target.corpse or winner != "": return
	target.wounds += stacks
	emit("status","%s 创伤+%d，当前%d层" % [log_unit(target),stacks,target.wounds],{"target":target.id})

func slaughter_cells(actor: Dictionary, destination: Vector2i) -> Array:
	var direction := destination-cell(actor.position)
	if not DIRS.has(direction): return []
	var side := Vector2i(-direction.y,direction.x)
	var result: Array = []
	for p in [destination,destination+side,destination-side]:
		if inside(p): result.append(p)
	return result

func force_move(u: Dictionary, destination: Vector2i, reason: String):
	if cell(u.position) != destination: clear_entanglement(u)
	var origin: Array = u.position.duplicate()
	u.position = packed(destination)
	u.braced = false
	u.protecting = false
	emit("move","%s %s" % [log_unit(u),reason],{"actor":u.id,"from":origin,"to":u.position})

func knockback(source: Dictionary, target: Dictionary) -> bool:
	var direction := cell(target.position)-cell(source.position)
	direction = Vector2i(signi(direction.x),0) if absi(direction.x) >= absi(direction.y) else Vector2i(0,signi(direction.y))
	var destination := cell(target.position)+direction
	if blocked(destination):
		hit(source,target,1,"击退碰撞",true)
		return false
	force_move(target,destination,"被击退")
	return true

func controllers(p: Vector2i, mover: Dictionary) -> Array:
	var result: Array = []
	for u in units:
		if u.alive and not u.corpse and u.team != mover.team and u.braced and not u.stunned and not u.get("morale_collapsed",false) and not u.disarmed and adjacent8(cell(u.position), p): result.append(u.id)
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
		move_step(u,to,"(%d,%d) → (%d,%d)" % [from.x,from.y,to.x,to.y])

func move_step(u: Dictionary, destination: Vector2i, reason: String):
	var origin := cell(u.position)
	var old_controllers := controllers(origin,u)
	for id in old_controllers:
		brace_hit(unit(id),u)
		if not u.alive or winner != "": return
	u.position = packed(destination)
	emit("move","%s %s" % [log_unit(u),reason],{"actor":u.id,"from":packed(origin),"to":u.position})
	for id in controllers(destination,u):
		if not old_controllers.has(id):
			brace_hit(unit(id),u)
			if not u.alive or winner != "": return

func brace_hit(source: Dictionary, target: Dictionary):
	if not source.alive or not source.braced or source.stunned or source.get("morale_collapsed",false) or source.disarmed: return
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
		if not u.alive or u.corpse or u.team != target.team or not u.protecting or u.stunned or u.get("morale_collapsed",false): continue
		if u.has("protect_cell"):
			if cell(u.protect_cell) == cell(target.position) and adjacent4(cell(u.position),cell(target.position)): return u
		elif u.get("protect_target","") != "":
			if u.protect_target == target.id and adjacent4(cell(u.position),cell(target.position)): return u
		elif adjacent8(cell(u.position),cell(target.position)): return u
	return {}

func hit(source: Dictionary, target: Dictionary, base_damage: int, reason: String, independent: bool = false, flat_damage: int = 0, action_multiplier: int = 1, allow_surround_traits: bool = true, allow_encirclement: bool = true, fixed_amount: bool = false, ranged_damage: bool = false):
	if not target.alive or winner != "": return
	var fixed_opening := reason == "架镰先击"
	var trait_bonus := 0 if fixed_amount else bonus(source)
	var printed_base := base_damage
	var raw_base := int(unit_definition(source).damage)
	var multiplier := action_multiplier
	if not independent and not fixed_amount and not fixed_opening and int(source.get("bruises",0)) > 0: base_damage = maxi(0,raw_base-int(source.get("bruises",0))) * multiplier
	var amount := base_damage + trait_bonus
	var unit_damage := int(unit_definition(source).damage)
	var formula := "动作基础伤害%d" % base_damage
	if base_damage == unit_damage or base_damage == unit_damage * 2:
		formula = "基础伤害%d×%d" % [unit_damage, 2 if base_damage == unit_damage * 2 else 1]
	if not independent and not fixed_amount and not fixed_opening:
		var encirclement_bonus := 1 if allow_encirclement and surrounded(source,target) else 0
		amount = base_damage+encirclement_bonus*multiplier+trait_bonus
		formula = "动作伤害%d＋围杀%d×倍率%d" % [base_damage,encirclement_bonus,multiplier]
		if trait_bonus > 0: formula += "＋众志成城%d" % trait_bonus
		trait_bonus += encirclement_bonus
	if independent:
		trait_bonus = 0
		amount = printed_base
		base_damage = printed_base
		formula = "%s独立伤害%d（无增伤、不转移）" % [reason,amount]
	if flat_damage > 0:
		amount += flat_damage
		formula += "＋动作固定伤害%d" % flat_damage
	var added_wounds := 0
	var add_bruise := false
	var push := false
	var corpse_heal := 0
	if not independent and not source.corpse:
		var encircled := allow_surround_traits and surrounded(source,target,true)
		for key in source.get("sacrifice_traits",[]):
			var effect: Dictionary = Traits.EFFECTS.get(key,{})
			corpse_heal += int(effect.get("corpse_heal",0))
			var extra := int(effect.get("surround",0)) if encircled else 0
			if Traits.low_hp(target): extra += int(effect.get("low_hp",0))
			if int(target.wounds) > 0: extra += int(effect.get("wounded",0))
			if extra > 0:
				amount += extra
				formula += "＋献祭词条%d" % extra
			added_wounds += int(effect.get("wounds",0))
			add_bruise = add_bruise or effect.get("bruise",false)
			push = push or (encircled and effect.get("push",false))
	var shield: Dictionary = {} if independent else protector(target)
	var receiver := target if shield.is_empty() else shield
	if ranged_damage and not receiver.corpse:
		var reduction := int(definitions[receiver.type].get("ranged_shield",false))
		for part in receiver.get("sacrifice_traits",[]): reduction += int(Traits.EFFECTS.get(part,{}).get("ranged_reduction",0))
		if reduction > 0:
			amount = maxi(0,amount-reduction)
			formula = "（%s）－%d（木盾，最低0）" % [formula,reduction]
	formula += "＝%d点伤害" % amount
	if not shield.is_empty():
		emit("protected", "%s 受到护卫，%s 承担%d伤害" % [log_unit(target),log_unit(receiver),amount],{"target":target.id})
	var hp_before := int(receiver.hp)
	receiver.hp = maxi(0, hp_before - amount)
	if receiver.corpse and receiver.hp < hp_before and corpse_heal > 0 and source.alive and not source.corpse:
		var recovered := mini(int(source.max_hp)-int(source.hp),corpse_heal)
		if recovered > 0:
			source.hp += recovered
			emit("heal","%s 食尸鬼献祭词条：对尸体实际造成%d伤害，回复%d生命" % [log_unit(source),hp_before-int(receiver.hp),recovered],{"target":source.id,"amount":recovered})
	var transfer := "（护卫替%s承伤）" % log_unit(target) if receiver.id != target.id else ""
	emit("damage", "%s → %s%s【%s】：%s；HP %d→%d" % [log_unit(source), log_unit(receiver), transfer, reason, formula, hp_before, receiver.hp], {"source":source.id, "original_target":target.id, "target":receiver.id, "amount":amount, "base_damage":base_damage, "trait_bonus":trait_bonus, "hp_before":hp_before, "hp_after":receiver.hp, "hp_loss":hp_before-int(receiver.hp)})
	if not independent and source.alive and not definitions[source.type].get("growth_on_attack",false) and not receiver.corpse and receiver.team != source.team and receiver.hp < hp_before:
		source.growth_hits = int(source.get("growth_hits",0))+1
	if not independent and receiver.hp < hp_before and not receiver.corpse:
		for key in source.get("sacrifice_traits",[]): lose_morale(receiver,int(Traits.EFFECTS.get(key,{}).get("morale",0)))
	if receiver.hp <= 0:
		die(receiver)
	elif reason != "创伤" and int(receiver.hp) < hp_before:
		lose_morale(receiver,1)

	if not independent and receiver.alive and not receiver.corpse and int(receiver.hp) < hp_before and winner == "":
		apply_wounds(receiver,added_wounds)
		if add_bruise:
			receiver.bruises = 1
			receiver.bruise_active = 0
			emit("status","%s 献祭词条：挫伤，基础伤害－1，持续一回合" % log_unit(receiver),{"target":receiver.id})
		if push: knockback(source,receiver)

func lose_morale(u: Dictionary, amount: int):
	if amount <= 0 or not u.has("morale") or u.get("morale_collapsed",false): return
	u.morale = maxi(0,int(u.morale)-amount)
	if u.morale > 0: return
	u.morale_collapsed = true
	u.morale_recover_pending = false
	emit("morale","%s 士气崩溃" % log_unit(u),{"target":u.id,"result":"collapse"})

func allied_death_morale(team: String):
	var survivors: Array = units.filter(func(ally): return ally.alive and not ally.corpse and ally.team == team)
	var dead_count: int = units.filter(func(ally): return not ally.alive and not ally.corpse and ally.team == team).size()
	var initial_count := int(initial_team_sizes.get(team,survivors.size()+dead_count))
	var threshold := ceili(float(initial_count)/2.0)
	var half_loss: bool = threshold > 0 and dead_count >= threshold and not morale_half_loss_applied.get(team,false)
	if half_loss: morale_half_loss_applied[team] = true
	for ally in survivors:
		if not ally.has("morale") or ally.get("morale_collapsed",false): continue
		lose_morale(ally,1+(5 if half_loss else 0))
		if survivors.size() == 1 and not ally.get("morale_collapsed",false):
			lose_morale(ally,maxi(0,int(ally.morale)-1))

func die(u: Dictionary):
	if not u.alive: return
	clear_entanglement(u)
	effect_depth += 1
	clear_blessing(u)
	u.alive = false
	if u.id == hollow_command.get("actor",""): hollow_command.clear()
	u.hp = 0
	u.braced = false
	u.protecting = false
	emit("death", "%s %s" % [log_unit(u), "被摧毁" if u.corpse else "阵亡"], {"target":u.id})
	if not u.corpse and u.team != "undead" and not u.get("no_corpse",false):
		var remains: Dictionary = u.duplicate(true)
		remains.merge({"id":u.id + "_corpse", "source_id":u.id, "name":"尸体", "team":"neutral", "type":"corpse", "autonomous":false, "wounds":0, "bruises":0, "bruise_active":0, "hp":10, "max_hp":10, "alive":true, "corpse":true, "ap":0, "max_ap":0, "disarmed":false, "stunned":false, "disarm_active":false, "stun_active":false}, true)
		clear_morale(remains)
		units.append(remains)
		emit("corpse", "%s 留下%s，10生命，占据原格" % [log_unit(u),log_unit(remains)])
	if not u.corpse:
		var extra := int(definitions[u.type].get("extra_corpse",0))
		for key in u.get("sacrifice_traits",[]):
			var effect: Dictionary = Traits.EFFECTS.get(key,{})
			extra += int(effect.get("extra_corpse",0))
			if effect.has("death_blast"):
				for target in units.duplicate():
					if target.alive and target.id != u.id and target.team != "undead" and adjacent8(cell(u.position),cell(target.position)):
						hit(u,target,int(effect.death_blast),"死亡爆炸",true)
		if not u.get("no_corpse",false):
			for i in extra: spawn_extra_corpse(u,i)
	if not u.corpse and u.team == "human": allied_death_morale(u.team)
	if u.id == bandit_focus_id: bandit_focus_id = bandit_focus().get("id","")
	effect_depth -= 1
	check_winner()

func clear_morale(u: Dictionary):
	for key in ["morale","max_morale","morale_collapsed","morale_collapse_active","morale_recover_pending"]: u.erase(key)

func defeated_enemies() -> Array:
	return units.filter(func(u):
		return u.team == "human" and not u.alive and not u.corpse and not u.get("fled",false))

func earned_corpse_remains() -> int:
	var total := 0
	for u in defeated_enemies():
		var tier := int(definitions[u.type].get("tier",0))
		if u.get("faction","") == "bandit" and tier in [1,2,3]:
			total += tier
	return total

func rout_bandits():
	var bandits := units.filter(func(u):
		return u.team == "human" and not u.corpse and u.get("faction","") == "bandit")
	var survivors := bandits.filter(func(u): return u.alive)
	if survivors.is_empty() or survivors.size() == bandits.size(): return
	if survivors.size() > maxi(1,floori(bandits.size()/3.0)): return
	for actor in survivors:
		actor.alive = false
		actor.fled = true
		emit("flee","%s 溃逃，离开战场" % log_unit(actor),{"target":actor.id})

func check_winner():
	if effect_depth > 0 or winner != "": return
	var undead := false
	var protagonist_dead := false
	for u in units:
		if u.corpse: continue
		if u.team == "undead" and u.type == "pale_lady" and not u.alive: protagonist_dead = true
		if not u.alive: continue
		if u.team == "undead": undead = true
	if protagonist_dead or not undead: winner = "human"
	else:
		rout_bandits()
		if not units.any(func(u): return u.alive and not u.corpse and u.team == "human"):
			winner = "undead"
	if winner != "": emit("victory", "胜利！" if winner == "undead" else "战败")

func clear_blessing(u: Dictionary):
	var bonus := int(u.get("blessing",0))
	if bonus <= 0: return
	u.erase("blessing")
	u.max_hp -= bonus
	u.hp = mini(int(u.hp),int(u.max_hp))
	emit("status","%s 的冥祝已消退" % log_unit(u),{"target":u.id})

func begin_phase(team: String):
	for actor in units:
		if actor.team == team: actor.entangled_targets = []
	refresh_entanglements()
	if team == "undead":
		for u in units:
			clear_blessing(u)
	for u in units:
		if not u.alive or u.corpse or u.team != team: continue
		u.bruise_active = int(u.get("bruises",0))
		u.auto_done = false
		u.defend_steps = 0
		u.braced = false
		u.protecting = false
		if u.get("morale_recover_pending",false):
			u.morale_collapsed = false
			u.morale_recover_pending = false
			u.morale = ceili(float(u.max_morale)/2.0)
			emit("morale", "%s 恢复%d士气" % [log_unit(u),u.morale], {"target":u.id,"result":"recover"})
		u.morale_collapse_active = u.get("morale_collapsed",false)
		u.stun_active = u.stunned
		u.disarm_active = u.disarmed
		u.root_active = u.get("rooted",false)
		u.ap = u.max_ap
		u.order_opening_advance = false
		for key in u.get("sacrifice_traits",[]): heal_unit(u,int(Traits.EFFECTS.get(key,{}).get("regen",0)))
	if team == "undead": trigger_relics()

func finish_unit(u: Dictionary):
	if not u.alive or u.corpse or winner != "": return
	var stacks := int(u.get("wounds",0))
	if stacks > 0:
		u.wounds = floori(stacks / 2.0)
		hit(u,u,1,"创伤",true)
		if u.alive: emit("status", "%s 创伤衰减为%d层" % [log_unit(u),u.wounds])
	u.bruises = maxi(0,int(u.get("bruises",0))-int(u.get("bruise_active",0)))
	u.bruise_active = 0
	if u.get("root_active",false):
		u.rooted = false
		u.root_active = false
	if u.alive and u.get("morale_collapse_active",false):
		u.morale_recover_pending = true
		u.morale_collapse_active = false

func finish_phase(team: String):
	for u in units:
		if u.team != team: continue
		if u.stun_active: u.stunned = false
		if u.disarm_active: u.disarmed = false
		u.stun_active = false
		u.disarm_active = false

func bandit_focus() -> Dictionary:
	var current := unit(bandit_focus_id)
	if not current.is_empty() and current.alive and not current.corpse: return current
	var bandits: Array = units.filter(func(u): return u.alive and not u.corpse and u.team == "human" and u.get("faction","") == "bandit")
	if bandits.is_empty(): return {}
	var best := {}
	var best_score := INF
	for target in units:
		if not target.alive or target.corpse or target.team != "undead": continue
		var score := float(target.hp)*0.7
		for actor in bandits:
			var gap := (cell(actor.position)-cell(target.position)).abs()
			score += gap.x+gap.y
		if score < best_score:
			best = target
			best_score = score
	return best

func begin_humans(after_undead := true):
	if after_undead: finish_phase("undead")
	if winner != "": return
	phase = "human"
	human_index = 0
	if after_undead and first_team == "human": advance_round()
	if winner != "": return
	begin_phase("human")
	bandit_focus_id = bandit_focus().get("id","")
	emit("turn", "敌方回合：按固定速度顺序行动")
	skip_dead()

func skip_dead():
	while human_index < human_order.size() and not unit(human_order[human_index]).alive: human_index += 1
	if human_index >= human_order.size() and winner == "":
		finish_phase("human")
		phase = "undead"
		if first_team == "undead": advance_round()
		if winner != "": return
		undead_order = undead_base_order.duplicate()
		undead_index = 0
		begin_phase("undead")
		emit("turn", "第%d回合 · 亡灵行动，AP 恢复至上限" % round_number)
		skip_undead()

func advance_round():
	round_number += 1
	human_index = 0
	undead_index = 0
	undead_order = undead_base_order.duplicate()
	for corpse in units:
		if not corpse.alive or not corpse.corpse: continue
		corpse.hp = maxi(0,int(corpse.hp)-2)
		emit("status","%s 腐朽：剩余%d生命" % [log_unit(corpse),corpse.hp],{"target":corpse.id})
		if corpse.hp == 0: die(corpse)

func advance_human():
	var actor := unit(human_order[human_index])
	if actor.get("morale_collapsed",false):
		emit("morale_skip","%s 士气崩溃，跳过回合" % log_unit(actor),{"target":actor.id})
	finish_unit(actor)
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

func trigger_relics():
	if winner != "" or relic_round == round_number: return
	relic_round = round_number
	if "jade_blood" in relics:
		for u in units:
			if not u.alive or u.corpse or u.team != "undead": continue
			var recovered := mini(1,int(u.max_hp)-int(u.hp))
			if recovered <= 0: continue
			u.hp += recovered
			emit("heal","玉血符：%s 回复1生命" % log_unit(u),{"target":u.id})
	if "corpse_stone" in relics:
		var corpses: Array = units.filter(func(u): return u.alive and u.corpse)
		if corpses.is_empty(): return
		var corpse: Dictionary = corpses[rng.randi_range(0,corpses.size()-1)]
		var id := "relic_zombie_%d_%s" % [round_number,corpse.id]
		summon_zombie_from_corpse(corpse,id,"唤尸石")

func summon_zombie_from_corpse(corpse: Dictionary, id: String, source: String, acted_and_current: Array = [], initial_hp: int = -1):
	var position: Array = corpse.position.duplicate()
	die(corpse)
	summon_battle_unit("hollow_zombie",id,position,true,acted_and_current,initial_hp)
	emit("summon","%s：尸体化为临时无主僵尸，本场可行动，战后消失" % source,{"target":id})

func summon_battle_unit(kind: String, id: String, position: Array, autonomous: bool, acted_and_current: Array, initial_hp: int = -1):
	var d: Dictionary = definitions[kind]
	var summoned := {"id":id,"type":kind,"team":"undead","autonomous":autonomous,"temporary":true,
		"position":position,"deployment_position":position.duplicate(),"hp":int(d.hp),"max_hp":int(d.hp),"ap":int(d.ap),"max_ap":int(d.ap),"speed":int(d.speed),
		"wounds":0,"bruises":0,"bruise_active":0,"auto_done":false,"alive":true,"corpse":false,"braced":false,"protecting":false,"disarmed":false,"stunned":false,"disarm_active":false,"stun_active":false}
	summoned.name = follower_name(summoned,d.name)
	if initial_hp >= 0: summoned.hp = clampi(initial_hp,1,int(summoned.max_hp))
	units.append(summoned)
	undead_base_order.append(id)
	undead_base_order.sort_custom(func(a,b):
		var first := unit(a)
		var second := unit(b)
		if first.speed != second.speed: return first.speed > second.speed
		if first.deployment_position[1] != second.deployment_position[1]: return first.deployment_position[1] < second.deployment_position[1]
		return first.deployment_position[0] < second.deployment_position[0])
	var waiting := undead_order.filter(func(queued):
		return queued not in acted_and_current and int(unit(queued).get("waited_round",-1)) == round_number)
	undead_order = acted_and_current + undead_base_order.filter(func(queued):
		return queued not in acted_and_current and queued not in waiting) + waiting


func attack_base(actor: Dictionary, target: Dictionary) -> int:
	return maxi(0,int(unit_definition(actor).damage)-int(actor.get("bruises",0))) + (1 if surrounded(actor,target) else 0)

func heal_unit(u: Dictionary, amount: int):
	if amount <= 0 or not u.alive or u.corpse: return
	var healed := mini(amount,int(u.max_hp)-int(u.hp))
	if healed <= 0: return
	u.hp += healed
	emit("heal","%s 恢复%d生命" % [log_unit(u),healed],{"target":u.id,"amount":healed})

func area_contains(actor: Dictionary, p: Vector2i) -> bool:
	var delta := (p-cell(actor.position)).abs()
	return p != cell(actor.position) and maxi(delta.x,delta.y) <= int(definitions[actor.type].get("area_radius",1))

func attack_area_cells(actor: Dictionary, radius: int) -> Array:
	var origin := cell(actor.position)
	var cells: Array = []
	for y in range(maxi(0,origin.y-radius),mini(height,origin.y+radius+1)):
		for x in range(maxi(0,origin.x-radius),mini(width,origin.x+radius+1)):
			var position := Vector2i(x,y)
			if position != origin: cells.append(packed(position))
	return cells

func undead_area_targets(actor: Dictionary) -> Array:
	var kind: String = definitions[actor.type].normal
	return units.filter(func(t): return t.alive and t.id != actor.id and area_contains(actor,cell(t.position)) and (t.team != "undead" if kind == "DETONATE" else t.team != actor.team and not t.corpse))

func resolve_undead_area(actor: Dictionary):
	var d := unit_definition(actor)
	var targets := undead_area_targets(actor)
	effect_depth += 1
	emit("attack","%s 使用%s" % [log_unit(actor),d.normal_name],{"actor":actor.id,"targets":targets.map(func(t): return t.id),"affected_cells":attack_area_cells(actor,int(d.get("area_radius",1)))})
	var healing := maxi(0,int(d.damage)-int(actor.get("bruises",0)))
	for target in targets:
		if not target.alive: continue
		var scaled := attack_base(actor,target)
		healing = maxi(healing,scaled)
		hit(actor,target,int(d.damage),d.normal_name)
		if d.normal == "SCREAM": lose_morale(target,1+scaled)
		elif d.normal == "DETONATE": lose_morale(target,scaled)
		else: apply_wounds(target,scaled)
	if d.normal == "PLAGUE": heal_unit(actor,healing)
	if d.normal == "DETONATE":
		actor.no_corpse = true
		die(actor)
	effect_depth -= 1
	check_winner()

func spawn_extra_corpse(actor: Dictionary, index: int):
	var cells: Array = []
	for y in range(-1,2):
		for x in range(-1,2):
			var p := cell(actor.position)+Vector2i(x,y)
			if (x != 0 or y != 0) and inside(p) and not obstacles.has(packed(p)) and occupant(p).is_empty(): cells.append(p)
	if cells.is_empty(): return
	var remains := actor.duplicate(true)
	remains.merge({"id":actor.id+"_extra_corpse_"+str(index),"source_id":actor.id,"name":"尸体","team":"neutral","type":"corpse","position":packed(cells[rng.randi_range(0,cells.size()-1)]),"hp":10,"max_hp":10,"alive":true,"corpse":true,"autonomous":false,"ap":0,"max_ap":0,"wounds":0,"sacrifice_traits":[]},true)
	clear_morale(remains)
	units.append(remains)
	emit("corpse","%s 产生额外尸体" % log_unit(actor))

func refresh_entanglements():
	for member in units: member.entangled = false
	for source in units:
		if not source.alive or source.corpse: continue
		for id in source.get("entangled_targets",[]):
			var target := unit(id)
			if target.is_empty() or not target.alive or target.corpse: continue
			source.entangled = true
			target.entangled = true

func clear_entanglement(member: Dictionary):
	member.entangled_targets = []
	for source in units:
		var links: Array = source.get("entangled_targets",[])
		links.erase(member.id)
	refresh_entanglements()
