extends RefCounted
## 传统全队规划：读取完整战场，规划当前单位行动，每次只提交当前合法动作。
const Rules = preload("res://scripts/Rules.gd")
const Priority = preload("res://scripts/EncirclementPriority.gd")
const Clearing = preload("res://scripts/CorpseClearing.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Dogs = preload("res://scripts/DogPolicy.gd")
const Boss = preload("res://scripts/BossPolicy.gd")
const Ranged = preload("res://scripts/EnemyRangedPolicy.gd")
static var cached_steps: Array = []
static var last_plan: Dictionary = {}
static var plan_serial := 0
static func pos(u: Dictionary) -> Vector2i:
	return Vector2i(int(u.position[0]), int(u.position[1]))

static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x-b.x) + absi(a.y-b.y)

static func near(a: Vector2i, b: Vector2i) -> bool:
	return a != b and maxi(absi(a.x-b.x), absi(a.y-b.y)) <= 1

# Pure snapshot planning: safe to run on a worker; never accesses static caches.
static func plan_snapshot(o: Dictionary) -> Dictionary:
	var e = Planner.restore(o)
	var id: String = o.human_order[o.human_index]
	var actor: Dictionary = e.unit(id)
	var bandit: bool = actor.get("faction","") == "bandit"
	var focus: Dictionary = e.bandit_focus() if bandit else {}
	var action := Dogs.hunt_mage(e,actor)
	if action.is_empty(): action = Ranged.choose(e,actor,focus)
	var result := {"actions":[],"reason":"绕侧后方攻击后排","simulations":0}
	if not action.is_empty():
		result.reason = "优先追击近处可达的法师，否则攻击最近可达敌人" if actor.type == "dog" else "在射程边缘射击，受逼近时拉开距离"
	else:
		if bandit and actor.type == "butcher": action = butcher_attack(e,actor,focus)
		if not action.is_empty():
			result.reason = "割裂创伤目标 " + Rules.log_unit(e.unit(action.target))
		else:
			action = focus_action(e,actor,focus)
			if not action.is_empty(): result.reason = "集火 " + Rules.log_unit(focus)
	if action.is_empty():
		if bandit:
			action = surround_action(e,actor)
			if not action.is_empty(): result.reason = "抢占包围位置"
		if action.is_empty():
			action = Boss.choose(e,actor)
			if not action.is_empty(): result.reason = "戈尔钩取后换位、远程两翼射击"
		if action.is_empty(): action = Priority.choose(e,actor)
		if action.is_empty(): action = Dogs.choose(e,actor)
	if action.is_empty():
		action = Clearing.choose(e,id)
		result.reason = "绕行或清理阻挡"
	if not action.is_empty():
		result.actions = [action]
	else:
		result = Planner.new().plan(o,not bandit)
	if result.actions.is_empty(): result.actions = [fallback_action(o,e.actions(id))]
	var steps: Array = []
	for planned in result.actions:
		if not e.validate(planned): break
		steps.append({"key":JSON.stringify(e.observation()),"action":planned.duplicate(true)})
		e.execute(planned)
	if steps.is_empty():
		var fallback := fallback_action(o,e.actions(id))
		steps.append({"key":JSON.stringify(e.observation()),"action":fallback})
	result.steps = steps
	return result

static func butcher_attack(e, actor: Dictionary, focus: Dictionary) -> Dictionary:
	var best := {}
	var rank := Vector3i(-1,-1,0)
	for action in e.actions(actor.id,false):
		if action.kind != "LACERATE": continue
		var target: Dictionary = e.unit(action.target)
		if target.corpse or target.team == actor.team: continue
		var candidate := Vector3i(int(target.wounds > 0),int(target.id == focus.get("id","")),-int(target.hp))
		if candidate > rank:
			best = action
			rank = candidate
	return best

static func focus_action(e, actor: Dictionary, target: Dictionary) -> Dictionary:
	if target.is_empty() or not e.can_act(actor): return {}
	var goal := Rules.cell(target.position)
	var definition: Dictionary = e.unit_definition(actor)
	var ranged := int(definition.get("ranged_range",0)) > 0
	var area_hit := {}
	for action in e.actions(actor.id,false):
		if action.get("target","") == target.id and action.kind != "BRACE":
			if not ranged or e.clear_shot(actor,target): return action
		if action.kind == "SLAUGHTER":
			var cells: Array = e.slaughter_cells(actor,Rules.cell(action.cell))
			if goal in cells and not e.units.any(func(u):
				return u.alive and not u.corpse and u.team == actor.team and Rules.cell(u.position) in cells):
				area_hit = action
	if not area_hit.is_empty(): return area_hit
	var budget := int(actor.ap)-int(definition.normal_cost)
	if budget <= 0 or actor.disarmed or actor.get("rooted",false): return {}
	var probe := actor.duplicate()
	var paths: Dictionary = e.paths(actor.id)
	var best: Array = []
	for p in paths:
		var path: Array = paths[p]
		if path.size() > budget or (not best.is_empty() and path.size() >= best.size()): continue
		probe.position = Rules.packed(p)
		if focus_in_range(e,probe,target,ranged): best = path
	if best.is_empty(): return {}
	return {"kind":"MOVE","actor":actor.id,"cell":best[0]}

static func surround_action(e, actor: Dictionary) -> Dictionary:
	var strike := Priority.choose(e,actor)
	if not strike.is_empty(): return strike
	if not e.can_act(actor) or actor.get("rooted",false): return {}
	var allies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == actor.team and u.id != actor.id)
	if allies.size() < 2: return {}
	var origin := Rules.cell(actor.position)
	var paths: Dictionary = e.paths(actor.id)
	var best: Array = []
	var best_score := -INF
	for target in e.units:
		if not target.alive or target.corpse or target.team == actor.team: continue
		var center := Rules.cell(target.position)
		var holding := allies.filter(func(u): return Rules.adjacent4(Rules.cell(u.position),center)).size()
		if holding < 1 or holding >= 3 or Rules.adjacent4(origin,center): continue
		var backup: bool = holding == 2 or allies.any(func(u):
			var p := Rules.cell(u.position)
			return not Rules.adjacent4(p,center) and distance(p,center) <= int(u.max_ap)+1)
		if not backup: continue
		var slots: Array = []
		for direction in Rules.DIRS:
			var p: Vector2i = center+direction
			if not e.blocked(p): slots.append(p)
		if slots.size() < 3-holding: continue
		for p in slots:
			if not paths.has(p): continue
			var path: Array = paths[p]
			var score := float(holding)*20.0-path.size()-float(target.hp)*0.01
			if score > best_score:
				best_score = score
				best = path
	if best.is_empty(): return {}
	return {"kind":"MOVE","actor":actor.id,"cell":best[0]}

static func focus_in_range(e, actor: Dictionary, target: Dictionary, ranged: bool) -> bool:
	if ranged: return e.clear_shot(actor,target)
	return Rules.adjacent4(Rules.cell(actor.position),Rules.cell(target.position))

static func choose_action(o: Dictionary, legal: Array) -> Dictionary:
	var key := JSON.stringify(o)
	if not cached_steps.is_empty() and cached_steps[0].key == key:
		var action: Dictionary = cached_steps.pop_front().action
		if legal.has(action) or action.kind == "END_UNIT": return action
	cached_steps.clear()
	last_plan = plan_snapshot(o)
	plan_serial += 1
	cached_steps = last_plan.steps.duplicate(true)
	if not cached_steps.is_empty(): return cached_steps.pop_front().action
	return fallback_action(o,legal)

static func fallback_action(o: Dictionary, legal: Array) -> Dictionary:
	var id: String = o.human_order[o.human_index]
	var end := {"kind":"END_UNIT", "actor":id}
	var actor: Dictionary = {}
	var enemies: Array = []
	var allies: Array = []
	for u in o.units:
		if u.id == id: actor = u
		if not u.alive or u.corpse: continue
		if u.team == "undead": enemies.append(u)
		elif u.id != id: allies.append(u)
	if legal.is_empty() or enemies.is_empty() or actor.is_empty(): return end
	# 合法攻击动作优先；低血量目标优先，不主动打友军。
	var attacks: Array = []
	for a in legal:
		if a.kind in ["DISARM", "BASH"]:
			for enemy in enemies:
				if a.target == enemy.id: attacks.append({"action":a, "hp":enemy.hp})
	if not attacks.is_empty():
		attacks.sort_custom(func(a, b): return a.hp < b.hp)
		return attacks[0].action
	if actor.braced or actor.protecting: return end
	var start := pos(actor)
	# BFS 用于规划合法终点，但每次只走第一步，以便下一次重新观察。
	var occupied: Array = []
	for u in o.units:
		if u.alive and u.id != id: occupied.append(pos(u))
	for p in o.obstacles: occupied.append(Vector2i(int(p[0]), int(p[1])))
	var paths := {start: []}
	var queue := [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if paths[p].size() >= int(actor.ap): continue
		for d in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var q: Vector2i = p + d
			if q.x < 0 or q.y < 0 or q.x >= int(o.width) or q.y >= int(o.height) or q in occupied or paths.has(q): continue
			var path: Array = paths[p].duplicate()
			path.append(q)
			paths[q] = path
			queue.append(q)
	var stance := "PROTECT" if actor.type == "shield" else "BRACE"
	var cast: Dictionary = {}
	for a in legal:
		if a.kind != stance: continue
		if a.has("target") and not enemies.any(func(enemy): return enemy.id == a.target): continue
		if cast.is_empty() or a.has("target"): cast = a
	var best := start
	var best_score := position_score(start, actor, allies, enemies)
	var reserve := int(o.definitions[actor.type].normal_cost) if stance == "PROTECT" and not cast.is_empty() else 0
	for p in paths:
		var path: Array = paths[p]
		if path.size() > int(actor.ap) - reserve: continue
		var score := position_score(p, actor, allies, enemies) - 0.3 * path.size()
		# 规避主动步行经过架镰覆盖的路径。
		var prior := start
		for step in path:
			for enemy in enemies:
				if enemy.braced and (near(pos(enemy), prior) or near(pos(enemy), step)): score -= 30.0
			prior = step
		if score > best_score + 0.01:
			best = p
			best_score = score
	if best != start:
		var first: Vector2i = paths[best][0]
		var move := {"actor":id, "kind":"MOVE", "cell":[first.x, first.y]}
		if legal.has(move): return move
	if not cast.is_empty(): return cast
	return end

static func position_score(p: Vector2i, actor: Dictionary, allies: Array, enemies: Array) -> float:
	var enemy_distance := 999
	for enemy in enemies: enemy_distance = mini(enemy_distance, distance(p, pos(enemy)))
	var score := -float(maxi(0, enemy_distance - 1)) * 5.0
	var nearby_hooks := 0
	for ally in allies:
		if near(p, pos(ally)):
			if ally.type == "hook": nearby_hooks += 1
			if actor.type == "hook": score += 2.0
	if actor.type == "shield":
		# 盾兵跟随战斗单位并尽量覆盖两人，而非单独冲锋。
		score = nearby_hooks * 24.0
		var closest := 999
		for ally in allies:
			if ally.type == "hook": closest = mini(closest, distance(p, pos(ally)))
		if closest < 999: score -= maxi(0, closest - 1) * 5.0
		score -= maxf(0.0, 2.0 - enemy_distance) * 3.0
	return score
