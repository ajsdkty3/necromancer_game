extends RefCounted
## 戈尔在场时的护卫阵型；一次只提交一步，位置变化后重新观察。
const Rules = preload("res://scripts/Rules.gd")

static func pos(u: Dictionary) -> Vector2i:
	return Rules.cell(u.position)

static func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

static func choose(e, actor: Dictionary) -> Dictionary:
	var bosses: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human" and u.type == "gor")
	if bosses.is_empty() or actor.team != "human": return {}
	var boss: Dictionary = bosses[0]
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	var end := {"actor":actor.id,"kind":"END_UNIT"}
	if not e.can_act(actor) or enemies.is_empty(): return end
	if actor.id == boss.id: return boss_action(e,actor,enemies,end)
	if actor.type in ["brute","executioner"]: return guard_action(e,actor,boss,enemies,end)
	if int(e.definitions[actor.type].get("ranged_range",0)) > 0:
		return flank_action(e,actor,boss,enemies,end)
	return {}

static func best_attack(e, actor: Dictionary, enemies: Array, boss: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	var score := -INF
	for a in e.actions(actor.id,false):
		var hits: Array = []
		if a.kind == "SLAUGHTER":
			var unsafe := false
			for p in e.slaughter_cells(actor,Rules.cell(a.cell)):
				var target: Dictionary = e.occupant(p)
				if target.is_empty() or target.corpse: continue
				if target.team == actor.team: unsafe = true
				else: hits.append(target)
			if unsafe: continue
		elif a.has("target"):
			var target: Dictionary = e.unit(a.target)
			if not enemies.has(target): continue
			if int(e.definitions[actor.type].get("ranged_range",0)) > 0 and a.kind != "SHACKLE" and not e.clear_shot(actor,target): continue
			hits.append(target)
		else: continue
		if hits.is_empty(): continue
		if not boss.is_empty() and hits.any(func(t): return not Rules.adjacent8(pos(boss),pos(t))): continue
		var rank := float(hits.size()*30)
		for target in hits:
			rank += 10.0 if e.surrounded(actor,target) else 0.0
			rank += 5.0/maxf(1,float(target.hp))
		# 锁缚可用时始终优先，不让射手的拉距/目标评分覆盖它。
		if a.kind == "SHACKLE": rank += 1000.0
		if rank > score:
			score = rank
			best = a
	return best

static func step_to(actor: Dictionary, paths: Dictionary, destination: Vector2i) -> Dictionary:
	return {"actor":actor.id,"kind":"MOVE","cell":paths[destination][0]}

static func boss_action(e, actor: Dictionary, enemies: Array, end: Dictionary) -> Dictionary:
	var attack := best_attack(e,actor,enemies)
	if not attack.is_empty(): return attack
	# 已有可勾目标时原地等待下轮AP，不作远程撤退。
	if enemies.any(func(t): return e.clear_shot(actor,t)): return end
	var paths: Dictionary = e.paths(actor.id)
	var start := pos(actor)
	var best := start
	var best_score := boss_position(e,actor,start,enemies)
	for p in paths:
		var score: float = boss_position(e,actor,p,enemies)-paths[p].size()*0.1
		if score > best_score+0.01:
			best_score = score
			best = p
	return step_to(actor,paths,best) if best != start else end

static func boss_position(e, actor: Dictionary, p: Vector2i, enemies: Array) -> float:
	var nearest := 999
	var probe := actor.duplicate(true)
	probe.position = Rules.packed(p)
	var shot := false
	for target in enemies:
		nearest = mini(nearest,dist(p,pos(target)))
		if e.clear_shot(probe,target): shot = true
	return (100.0 if shot else 0.0)-nearest*3.0-absf(p.y-floorf(e.height/2.0))*1.5

static func guard_action(e, actor: Dictionary, boss: Dictionary, enemies: Array, end: Dictionary) -> Dictionary:
	var attack := best_attack(e,actor,enemies,boss)
	if not attack.is_empty(): return attack
	var paths: Dictionary = e.paths(actor.id)
	var start := pos(actor)
	var old_position: Array = actor.position
	var best := start
	var best_score := guard_position(actor,start,boss,enemies)
	for p in paths:
		var cost: int = paths[p].size()
		var score := guard_position(actor,p,boss,enemies)-cost*0.2
		if Rules.adjacent8(p,pos(boss)):
			actor.position = Rules.packed(p)
			var shot := best_attack(e,actor,enemies,boss)
			actor.position = old_position
			if not shot.is_empty() and int(actor.ap)-cost >= int(e.definitions[actor.type].normal_cost): score += 100.0
		if score > best_score+0.01:
			best_score = score
			best = p
	return step_to(actor,paths,best) if best != start else end

static func guard_position(actor: Dictionary, p: Vector2i, boss: Dictionary, enemies: Array) -> float:
	var delta := (p-pos(boss)).abs()
	var outside := maxi(0,maxi(delta.x,delta.y)-1)
	var anchor := pos(boss)+Vector2i(-1,-1 if actor.type == "brute" else 1)
	var score := -outside*30.0-dist(p,anchor)*1.5
	var threats: Array = enemies.filter(func(t): return Rules.adjacent8(pos(boss),pos(t)))
	if not threats.is_empty():
		var nearest := 999
		for target in threats: nearest = mini(nearest,dist(p,pos(target)))
		score -= maxi(0,nearest-1)*6.0
	return score

static func flank_action(e, actor: Dictionary, boss: Dictionary, enemies: Array, end: Dictionary) -> Dictionary:
	var ranged: Array = e.human_order.filter(func(id): return id != boss.id and int(e.definitions[e.unit(id).type].get("ranged_range",0)) > 0)
	var side := -1 if ranged.find(actor.id)%2 == 0 else 1
	var lane := clampi(pos(boss).y+side*3,0,e.height-1)
	var start := pos(actor)
	var paths: Dictionary = e.paths(actor.id)
	var attack := best_attack(e,actor,enemies)
	var cost := int(e.definitions[actor.type].normal_cost)
	var old_position: Array = actor.position
	var best := start
	var best_score := -INF
	for p in [start]+paths.keys():
		var steps: int = 0 if p == start else paths[p].size()
		actor.position = Rules.packed(p)
		var shot := best_attack(e,actor,enemies)
		actor.position = old_position
		var can_fire := not shot.is_empty() and int(actor.ap)-steps >= cost
		# 有射击机会就保留攻击预算，贴身时最多撤两步再射。
		if not attack.is_empty() and not can_fire: continue
		if not attack.is_empty() and steps > 2: continue
		var nearest := 999
		for target in enemies: nearest = mini(nearest,dist(p,pos(target)))
		var score := (100.0 if can_fire else 0.0)-absf(p.y-lane)*2.0-steps*0.4
		score -= maxi(0,nearest-int(e.definitions[actor.type].ranged_range))*4.0
		if nearest <= 1: score -= 25.0
		for ally in e.units:
			if ally.alive and not ally.corpse and ally.team == actor.team and ally.id != actor.id and Rules.adjacent8(p,pos(ally)): score -= 3.0
		if score > best_score+0.01:
			best_score = score
			best = p
	if best != start: return step_to(actor,paths,best)
	return attack if not attack.is_empty() else end
