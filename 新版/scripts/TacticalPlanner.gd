extends RefCounted
const Priority = preload("res://scripts/EncirclementPriority.gd")
## 全局目标评分、当前单位行动搜索；所有试算通过独立 Rules 副本执行。
const Rules = preload("res://scripts/Rules.gd")
const SurroundTargets = preload("res://scripts/SurroundTargets.gd")
const DIRS = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const BEAM_WIDTH := 5
const POSITION_LIMIT := 10
var explored := 0
var focus_id := ""
var bandits := false


static func restore(o: Dictionary):
	var e = Rules.new(0, false)
	e.simulation = true
	e.definitions = o.definitions.duplicate(true)
	e.units = o.units.duplicate(true)
	e.width = int(o.width)
	e.height = int(o.height)
	e.obstacles = o.obstacles.duplicate(true)
	e.domination = int(o.domination)
	e.cap = int(o.cap)
	e.regen = int(o.regen)
	e.round_number = int(o.round)
	e.phase = o.phase
	e.winner = o.winner
	e.human_order = o.human_order.duplicate()
	e.human_index = int(o.human_index)
	e.undead_order = o.get("undead_order",[]).duplicate()
	e.undead_base_order = o.get("undead_base_order",e.undead_order).duplicate()
	e.undead_index = int(o.get("undead_index",0))
	e.rng.seed = int(o.rng_seed)
	if o.has("rng_state"): e.rng.state = int(o.rng_state)
	e.relics = o.get("relics",[]).duplicate()
	e.relic_round = int(o.get("relic_round",-1))
	e.resurrection_limit = int(o.get("resurrection_limit",0))
	e.resurrection_remaining = int(o.get("resurrection_remaining",0))
	e.hollow_command = o.get("hollow_command",{}).duplicate(true)
	e.initial_team_sizes = o.get("initial_team_sizes",{}).duplicate(true)
	e.morale_half_loss_applied = o.get("morale_half_loss_applied",{}).duplicate(true)
	return e

static func fork(e):
	return restore(e.observation())

static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x-b.x) + absi(a.y-b.y)

static func living(e, team: String) -> Array:
	return e.units.filter(func(u): return u.alive and not u.corpse and u.team == team)

func plan(o: Dictionary) -> Dictionary:
	explored = 0

	var initial = restore(o)
	bandits = living(initial,"human").any(func(u): return u.get("faction", "") == "bandit")
	focus_id = ""
	if bandits:
		var best_cost := INF
		for enemy in living(initial,"undead"):
			var cost := float(enemy.hp) * 0.7
			for ally in living(initial,"human"): cost += distance(Rules.cell(ally.position),Rules.cell(enemy.position))
			if cost < best_cost:
				best_cost = cost
				focus_id = enemy.id
	var beam: Array = [{"state":initial, "actions":[], "score":evaluate(initial)}]
	# 一层对应一个单位的完整行动。顺序由规则决定，不能返回已结束的单位。
	for stage in 1:
		var next: Array = []
		for node in beam:
			if node.state.phase != "human" or node.state.winner != "":
				next.append(node)
				continue
			for option in unit_options(node.state):
				option.actions = node.actions + option.actions
				next.append(option)
		next.sort_custom(func(a,b): return a.score > b.score)
		# 同一结果只保留一个，避免等价动作顺序挤占搜索宽度。
		beam = []
		var seen: Dictionary = {}
		for node in next:
			var key := JSON.stringify(node.state.observation())
			if seen.has(key): continue
			seen[key] = true
			beam.append(node)
			if beam.size() >= BEAM_WIDTH: break
	var best: Dictionary = {}
	for node in beam:
		node.score = evaluate(node.state)
		if best.is_empty() or node.score > best.score: best = node
	if best.is_empty(): return {"actions":[],"reason":"无可用团队方案"}
	var control := false
	var advance := false
	for a in best.actions:
		if a.kind in ["DISARM","BASH"]: control = true
		if a.kind == "MOVE": advance = true
	return {"actions":best.actions, "score":best.score, "reason":("分散包围、集火" + Rules.log_unit(initial.unit(focus_id))) if bandits and focus_id != "" else "协同包围并控制" if control else ("相互支援、稳步推进" if advance else "维持架镰与护卫"), "simulations":explored}

func endpoints(e, actor: Dictionary) -> Array:
	var start := Rules.cell(actor.position)
	var paths: Dictionary = e.paths(actor.id)
	# Support units advance within the budget that still permits their aura.
	if e.definitions[actor.type].normal == "PROTECT" and not actor.protecting and int(actor.ap) >= int(e.definitions[actor.type].normal_cost):
		var budget: int = int(actor.ap)-int(e.definitions[actor.type].normal_cost)
		for cell in paths.keys():
			if paths[cell].size() > budget: paths.erase(cell)
	if int(e.definitions[actor.type].get("ranged_range",0)) > 0:
		return ranged_endpoints(e,actor,paths)
	var rated: Array = []
	for p in paths:
		var cost: int = paths[p].size()
		var rank := position_value(e, actor, p) - cost * 0.35
		# 保留执行5费围杀动作／护卫的机会。
		if int(actor.ap) - cost >= 5: rank += 5.0
		rated.append({"cell":p,"score":rank})
	rated.sort_custom(func(a,b): return a.score > b.score)
	var chosen: Array = [start]
	# 明确提出包围槽位，不依赖局部距离评分碰巧找到侧翼。
	for target in living(e,"undead"):
		for dir in DIRS:
			var p: Vector2i = Rules.cell(target.position) + dir
			if paths.has(p) and paths[p].size() <= int(actor.ap) - 5 and not chosen.has(p): chosen.append(p)
	# 留出分散撤步候选，不能让靠近评分提前裁掉所有安全方案。
	var retreat: Array = []
	for entry in rated:
		var closest := 999
		for enemy in living(e,"undead"): closest = mini(closest,distance(entry.cell,Rules.cell(enemy.position)))
		if closest >= 3:
			retreat.append({"cell":entry.cell,"score":entry.score - absf(closest-3)*3.0})
	retreat.sort_custom(func(a,b): return a.score > b.score)
	for entry in retreat.slice(0,2):
		if not chosen.has(entry.cell): chosen.append(entry.cell)
	for entry in rated:
		if chosen.size() >= POSITION_LIMIT: break
		if not chosen.has(entry.cell): chosen.append(entry.cell)
	return chosen

func ranged_endpoints(e, actor: Dictionary, paths: Dictionary) -> Array:
	var start := Rules.cell(actor.position)
	var targets := living(e,"undead")
	var engaged := targets.any(func(enemy): return Rules.adjacent4(start,Rules.cell(enemy.position)))
	# Stay on any clear firing angle unless actually engaged in melee.
	var current_shot := targets.any(func(target): return e.clear_shot(actor,target))
	if not engaged and current_shot: return [start]
	var attack_cost := int(e.definitions[actor.type].normal_cost)
	if current_shot and (actor.disarmed or int(actor.ap) <= attack_cost): return [start]
	var firing: Array = []
	if current_shot and not actor.disarmed and int(actor.ap) >= attack_cost:
		firing.append({"cell":start,"score":position_value(e,actor,start)})
	var rated: Array = []
	var next_turn_angles: Array = []
	for p in paths:
		var cost: int = paths[p].size()
		# Only a brief melee disengagement is considered; other moves seek firing angles.
		if engaged and current_shot and cost > 2: continue
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		var can_shoot := targets.any(func(target): return e.clear_shot(probe,target))
		var rank := position_value(e,actor,p)-cost*0.5
		var entry := {"cell":p,"score":rank}
		if can_shoot:
			next_turn_angles.append(entry)
			if not actor.disarmed and int(actor.ap)-cost >= attack_cost: firing.append(entry)
		rated.append(entry)
	# This is a candidate constraint, not merely a bonus that the final team
	# score can override: an available shot must not be traded for fleeing.
	if not firing.is_empty():
		if engaged and actor.get("faction","") == "bandit":
			# Prefer a short disengagement plus a shot over staying in a
			# surround slot, even when the latter grants bonus damage.
			var spaced := firing.filter(func(entry): return not targets.any(func(enemy): return Rules.adjacent4(entry.cell,Rules.cell(enemy.position))))
			if not spaced.is_empty(): firing = spaced
		firing.sort_custom(func(a,b): return a.score > b.score)
		return firing.slice(0,POSITION_LIMIT).map(func(entry): return entry.cell)
	if not next_turn_angles.is_empty(): rated = next_turn_angles
	rated.sort_custom(func(a,b): return a.score > b.score)
	var result: Array = [start]
	for entry in rated.slice(0,POSITION_LIMIT-1): result.append(entry.cell)
	return result

func melee_target(e, actor: Dictionary) -> Dictionary:
	var targets := SurroundTargets.available(e,actor)
	var best: Dictionary = {}
	var best_cost := INF
	for target in targets:
		var cost := float(distance(Rules.cell(actor.position),Rules.cell(target.position))) + float(target.hp)*0.05
		if target.id == focus_id: cost -= 3.0
		if cost < best_cost:
			best_cost = cost
			best = target
	return best

func position_value(e, actor: Dictionary, p: Vector2i) -> float:
	if int(e.definitions[actor.type].get("ranged_range",0)) > 0:
		var target: Dictionary = e.unit(focus_id)
		var enemies := living(e,"undead")
		if enemies.is_empty(): return 0.0
		if target.is_empty() or not target.alive:
			enemies.sort_custom(func(a,b): return distance(p,Rules.cell(a.position)) < distance(p,Rules.cell(b.position)))
			target = enemies[0]
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		var delta := (Rules.cell(target.position)-p).abs()
		var range_distance := maxi(delta.x,delta.y)
		var score := -float(maxi(0,range_distance-int(e.definitions[actor.type].ranged_range)))*4.0
		if e.clear_shot(probe,target): score += 24.0
		# Prefer an aligned firing lane, never reward greater separation.
		if not e.clear_shot(probe,target):
			var alignment_gap: int = mini(mini(delta.x,delta.y),absi(delta.x-delta.y))
			score -= float(alignment_gap)*2.0
		# Small preference for stepping out of immediate four-direction melee.
		# Moving farther beyond that gives no additional benefit.
		if enemies.any(func(enemy): return Rules.adjacent4(p,Rules.cell(enemy.position))): score -= 15.0
		return score
	if bandits and focus_id != "":
		var target := melee_target(e,actor)
		if not target.is_empty():
			var t := Rules.cell(target.position)
			var distance_to := distance(p,t)
			var score := -float(maxi(0,distance_to-1))*4.0
			if Rules.adjacent4(p,t): score += 14.0
			# 近战分占目标四周；远程使用独立射击站位评分。
			for ally in living(e,"human"):
				if ally.id != actor.id and Rules.adjacent8(p,Rules.cell(ally.position)): score -= 1.0
			return score
	var closest := 999
	var friends := 0
	var hooks := 0
	var nearest_friend := 999
	for ally in living(e,"human"):
		if ally.id == actor.id: continue
		nearest_friend = mini(nearest_friend,distance(p,Rules.cell(ally.position)))
		if Rules.adjacent8(p,Rules.cell(ally.position)):
			friends += 1
			if ally.type == "hook": hooks += 1
	for enemy in living(e,"undead"): closest = mini(closest,distance(p,Rules.cell(enemy.position)))
	var result := -float(maxi(0,closest-1))*5.0 + friends*5.0
	# Cohesion is a bounded preference: the first mover must be allowed to
	# advance before slower allies can follow in their own planning step.
	if nearest_friend < 999: result -= mini(1,maxi(0,nearest_friend-2))*8.0
	if actor.type == "shield": result += hooks*7.0
	return result

func unit_options(e) -> Array:
	var id: String = e.human_order[e.human_index]
	var actor: Dictionary = e.unit(id)
	var options: Array = []
	for p in endpoints(e,actor):
		var moved = fork(e)
		var prefix: Array = []
		if p != Rules.cell(actor.position):
			var move := {"actor":id,"kind":"MOVE","cell":Rules.packed(p)}
			moved.execute(move)
			prefix.append(move)
		for style in ["control","support"]:
			var branch = fork(moved)
			var has_clear_angle: bool = moved.winner == "" and moved.unit(id).alive and e.definitions[actor.type].has("ranged_range") and living(moved,"undead").any(func(target): return moved.clear_shot(moved.unit(id),target))
			var sequence := prefix.duplicate(true)
			var friendly_fire := false
			var safe_attack := false
			for action_index in 4:
				if branch.winner != "" or not branch.unit(id).alive: break
				var action := select_ability(branch,id,style)
				if action.is_empty(): break
				if is_attack(action):
					var hits_friend := hits_ally(branch,branch.unit(id),action)
					if safe_attack and hits_friend: break
					friendly_fire = friendly_fire or hits_friend
					safe_attack = safe_attack or not hits_friend
				branch.execute(action)
				sequence.append(action)
			if branch.phase == "human" and branch.winner == "":
				var end := {"actor":id,"kind":"END_UNIT"}
				branch.execute(end)
				sequence.append(end)
			explored += 1
			options.append({"state":branch,"actions":sequence,"score":evaluate(branch),"friendly_fire":friendly_fire,"safe_attack":safe_attack,"clear_angle":has_clear_angle})
	if actor.get("faction","") == "bandit":
		if options.any(func(option): return option.safe_attack and not option.friendly_fire):
			return options.filter(func(option): return not option.friendly_fire)
		if options.any(func(option): return option.friendly_fire):
			var safe_positions := options.filter(func(option): return option.clear_angle and not option.friendly_fire)
			return safe_positions if not safe_positions.is_empty() else options.filter(func(option): return option.friendly_fire)
	return options

func is_attack(a: Dictionary) -> bool:
	return a.kind in ["SLAUGHTER","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","CHOP","SHOOT","CARVE","STONE","HAMSTRING","DISARM","BASH"]

func hits_ally(e, actor: Dictionary, a: Dictionary) -> bool:
	if a.kind == "SLAUGHTER":
		for p in e.slaughter_cells(actor,Rules.cell(a.cell)):
			var target: Dictionary = e.occupant(p)
			if not target.is_empty() and not target.corpse and target.team == actor.team: return true
	elif e.definitions[actor.type].has("ranged_range"):
		var target: Dictionary = e.shot_target(actor,Rules.cell(e.unit(a.target).position))
		return not target.is_empty() and not target.corpse and target.team == actor.team
	return false

func select_ability(e, id: String, style: String) -> Dictionary:
	var priority := Priority.choose(e,e.unit(id))
	if not priority.is_empty(): return priority
	var best: Dictionary = {}
	var top := -INF
	var actor: Dictionary = e.unit(id)
	for a in e.actions(id,false):
		if a.kind == "MOVE": continue
		var rank := 0.0
		if a.kind == "SLAUGHTER":
			var enemies_hit := 0
			var friends_hit := 0
			for p in e.slaughter_cells(actor,Rules.cell(a.cell)):
				var target: Dictionary = e.occupant(p)
				if target.is_empty() or target.corpse: continue
				if target.team == actor.team: friends_hit += 1
				else: enemies_hit += 1
			if enemies_hit == 0: continue
			rank = 20.0 + enemies_hit*25.0 - (200.0 + friends_hit*50.0 if a.kind == "SLAUGHTER" and friends_hit > 0 else 0.0)
		elif a.kind in ["CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","CHOP","SHOOT","CARVE","STONE","HAMSTRING"]:
			var target: Dictionary = e.unit(a.target)
			if target.team == actor.team or target.corpse: continue
			rank = 20.0 + (12.0 if e.surrounded(actor,target) or a.kind == "EXECUTION" else 0.0)
			if e.definitions[actor.type].has("ranged_range") and not e.clear_shot(actor,target):
				if not hits_ally(e,actor,a): continue
				rank -= 250.0
			var preferred: Dictionary = e.unit(focus_id) if e.definitions[actor.type].has("ranged_range") else melee_target(e,actor)
			if not preferred.is_empty() and target.id == preferred.id: rank += 100.0
		elif a.kind in ["DISARM","BASH"]:
			var target: Dictionary = e.unit(a.target)
			if target.team == actor.team or target.corpse: continue
			rank = 10.0 + mini(int(target.hp),int(e.unit_definition(actor).damage)+e.bonus(actor))
			if a.kind == "BASH" and not target.stunned: rank += 30.0
			if a.kind == "DISARM" and not target.disarmed and not target.stunned: rank += 20.0
		elif a.kind == "PROTECT":
			rank = 1.0
			for ally in living(e,"human"):
				if ally.id != id and Rules.adjacent8(Rules.cell(actor.position),Rules.cell(ally.position)): rank += 10.0
			if style == "support": rank += 35.0
		elif a.kind == "BRACE":
			rank = 3.0
			if a.has("target"):
				var target: Dictionary = e.unit(a.target)
				if target.team == actor.team: continue
				rank += 5.0 + 3.0 / maxf(1.0,float(target.hp))
			if style == "support": rank += 35.0
		if rank > top:
			top = rank
			best = a
	return best

func human_material(e) -> float:
	var total := 0.0
	for u in living(e,"human"): total += 100.0 + float(u.hp)*3.0
	return total

func evaluate(e) -> float:
	if e.winner != "": return 100000.0 if e.winner == "human" else -100000.0
	var score := human_material(e)
	var humans := living(e,"human")
	var enemies := living(e,"undead")
	for enemy in enemies:
		score -= 100.0 + float(enemy.hp)*4.0
		if bandits:
			if enemy.id == focus_id: score -= float(enemy.hp)*6.0
			var surround_count := 0
			for ally in humans:
				# Ranged units support the focus target by shooting, not by filling
				# encirclement slots. Actual surround damage still uses Rules.
				if int(e.definitions[ally.type].get("ranged_range",0)) > 0: continue
				if Rules.adjacent4(Rules.cell(ally.position),Rules.cell(enemy.position)): surround_count += 1
			score += mini(surround_count,3) * 10.0 + (25.0 if surround_count >= 3 else 0.0)
			if enemies.size() > 1: score -= maxi(0,surround_count-3)*35.0
		score += (1.0 if int(enemy.wounds) > 0 else 0.0)*3.0
		if enemy.stunned: score += 32.0
		elif enemy.disarmed: score += 23.0
	for u in humans:
		score += position_value(e,u,Rules.cell(u.position))
		if u.braced:
			score += 1.0
			for enemy in enemies:
				if Rules.adjacent8(Rules.cell(u.position),Rules.cell(enemy.position)): score += 4.0
		if u.protecting:
			for ally in humans:
				if ally.id != u.id and Rules.adjacent8(Rules.cell(u.position),Rules.cell(ally.position)): score += 3.0
	return score
