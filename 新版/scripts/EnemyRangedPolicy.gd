extends RefCounted
const Rules = preload("res://scripts/Rules.gd")
const Clearing = preload("res://scripts/CorpseClearing.gd")

static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := (a-b).abs()
	return maxi(d.x,d.y)

static func choose(e, actor: Dictionary) -> Dictionary:
	if actor.team != "human" or actor.type == "gor" or int(e.definitions[actor.type].get("ranged_range",0)) <= 0: return {}
	var end := {"actor":actor.id,"kind":"END_UNIT"}
	if not e.can_act(actor): return end
	var origin := Rules.cell(actor.position)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	if enemies.is_empty(): return end
	enemies.sort_custom(func(a,b): return distance(origin,Rules.cell(a.position)) < distance(origin,Rules.cell(b.position)))
	var visible: Array = enemies.filter(func(t): return e.clear_shot(actor,t))
	var attacks: Array = e.actions(actor.id,false).filter(func(a): return a.has("target") and visible.has(e.unit(a.target)))
	attacks.sort_custom(func(a,b):
		var ta: Dictionary = e.unit(a.target)
		var tb: Dictionary = e.unit(b.target)
		if e.surrounded(actor,ta) != e.surrounded(actor,tb): return e.surrounded(actor,ta)
		return ta.hp < tb.hp)
	var engaged: bool = enemies.any(func(t): return Rules.adjacent4(origin,Rules.cell(t.position)))
	if not visible.is_empty():
		# Range and line of sight do not depend on remaining AP.
		if attacks.is_empty(): return end
		if engaged:
			var cost := int(e.definitions[actor.type].normal_cost)
			var paths: Dictionary = e.paths(actor.id)
			var best := origin
			var best_rank := -INF
			for p in paths:
				var steps: int = paths[p].size()
				if steps == 0 or steps > 2 or int(actor.ap)-steps < cost: continue
				if enemies.any(func(t): return Rules.adjacent4(p,Rules.cell(t.position))): continue
				var probe := actor.duplicate(true)
				probe.position = Rules.packed(p)
				if not enemies.any(func(t): return e.clear_shot(probe,t)): continue
				var rank := -float(steps)
				if rank > best_rank:
					best_rank = rank
					best = p
			if best != origin: return {"actor":actor.id,"kind":"MOVE","cell":paths[best][0]}
		return attacks[0]
	if actor.get("rooted",false) or int(actor.ap) <= 0: return end
	# BFS finds the first reachable firing position, not a position next to the victim.
	# Search beyond this turn's budget so blocked rays can be routed around.
	var paths := {origin:[]}
	var queue: Array = [origin]
	var cursor := 0
	while cursor < queue.size():
		var p: Vector2i = queue[cursor]
		cursor += 1
		for dir in Rules.DIRS:
			var q: Vector2i = p+dir
			if paths.has(q) or e.blocked(q): continue
			paths[q] = paths[p]+[Rules.packed(q)]
			queue.append(q)
	for target in enemies:
		var best := origin
		var best_rank := -INF
		for p in queue:
			if p == origin: continue
			var probe := actor.duplicate(true)
			probe.position = Rules.packed(p)
			if not e.clear_shot(probe,target): continue
			var steps: int = paths[p].size()
			var rank := -float(steps)*100.0+distance(p,Rules.cell(target.position))*2.0
			for ally in e.units:
				if ally.alive and not ally.corpse and ally.team == actor.team and ally.id != actor.id and Rules.adjacent8(p,Rules.cell(ally.position)): rank -= 0.2
			if rank > best_rank:
				best_rank = rank
				best = p
		if best != origin: return {"actor":actor.id,"kind":"MOVE","cell":paths[best][0]}
	var clear: Dictionary = Clearing.choose(e,actor.id)
	return clear if not clear.is_empty() else end
