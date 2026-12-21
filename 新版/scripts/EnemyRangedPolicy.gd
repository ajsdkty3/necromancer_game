extends RefCounted
const Rules = preload("res://scripts/Rules.gd")
const Clearing = preload("res://scripts/CorpseClearing.gd")

static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := (a-b).abs()
	return maxi(d.x,d.y)

static func enemy_gap(p: Vector2i, enemies: Array) -> int:
	var closest := 999
	for enemy in enemies:
		closest = mini(closest,distance(p,Rules.cell(enemy.position)))
	return closest

static func choose(e, actor: Dictionary, focus: Dictionary = {}) -> Dictionary:
	var definition: Dictionary = e.definitions[actor.type]
	var shot_range := int(definition.get("ranged_range",0))
	if actor.team != "human" or actor.type == "gor" or shot_range <= 0: return {}
	var end := {"actor":actor.id,"kind":"END_UNIT"}
	if not e.can_act(actor): return end
	var origin := Rules.cell(actor.position)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	if enemies.is_empty(): return end
	var gap := enemy_gap(origin,enemies)
	var shot := {}
	var shot_rank := Vector4i(-1,-1,-1,0)
	for action in e.actions(actor.id,false):
		if not action.has("target"): continue
		var target: Dictionary = e.unit(action.target)
		if target.corpse or target.team == actor.team or not e.clear_shot(actor,target): continue
		var rank := Vector4i(distance(origin,Rules.cell(target.position)),int(target.id == focus.get("id","")),int(e.surrounded(actor,target)),-int(target.hp))
		if rank > shot_rank:
			shot_rank = rank
			shot = action

	if actor.get("rooted",false) or int(actor.ap) <= 0:
		return shot if not shot.is_empty() else end

	var has_sight: bool = not shot.is_empty() or enemies.any(func(target): return e.clear_shot(actor,target))
	# Keep enough AP to take an available shot after repositioning. When there
	# is no clear shot, search farther so the archer can go around blockers.
	var approach: bool = not has_sight and not actor.disarmed
	var budget := int(actor.ap)-int(definition.normal_cost)
	var probe := actor.duplicate()
	if not shot.is_empty() and budget <= 0: return shot
	var move_limit: int = e.width*e.height if approach else (budget if not shot.is_empty() else int(actor.ap))
	var paths := firing_paths(e,actor,origin,enemies,move_limit)
	var safety_margin := mini(3,shot_range)
	var best_firing := Vector3i(0,0,-1) if shot.is_empty() else Vector3i(mini(gap,safety_margin),shot_rank.x,0)
	var best_retreat := Vector2i(mini(gap,shot_range),0)
	var firing_step: Array = []
	var retreat_step: Array = []
	for p in paths:
		if p == origin: continue
		var path: Vector2i = paths[p]
		var next_gap := enemy_gap(p,enemies)
		if path.y <= int(actor.ap):
			var retreat := Vector2i(mini(next_gap,shot_range),-path.y)
			if retreat > best_retreat:
				best_retreat = retreat
				retreat_step = Rules.packed(origin+Rules.DIRS[path.x])
		if not approach and shot.is_empty(): continue
		probe.position = Rules.packed(p)
		var longest := 0
		for target in enemies:
			var reach := distance(p,Rules.cell(target.position))
			if reach > longest and reach <= shot_range and e.clear_shot(probe,target):
				longest = reach
		if longest <= 0: continue
		var firing := Vector3i(mini(next_gap,safety_margin),longest,-path.y)
		if firing > best_firing:
			best_firing = firing
			firing_step = Rules.packed(origin+Rules.DIRS[path.x])
	if not firing_step.is_empty(): return {"actor":actor.id,"kind":"MOVE","cell":firing_step}
	if not shot.is_empty(): return shot
	if not retreat_step.is_empty(): return {"actor":actor.id,"kind":"MOVE","cell":retreat_step}
	if not approach: return end
	var clear: Dictionary = Clearing.choose(e,actor.id)
	if not clear.is_empty() and (clear.kind != "MOVE" or enemy_gap(Rules.cell(clear.cell),enemies) >= mini(gap,safety_margin)):
		return clear
	return end

static func firing_paths(e, actor: Dictionary, origin: Vector2i, enemies: Array, limit: int) -> Dictionary:
	# Keep the first direction and length for each legal destination. Replan
	# after every step, since targets, sightlines and available AP can change.
	var paths := {origin:Vector2i(-1,0)}
	var queue: Array[Vector2i] = [origin]
	var cursor := 0
	while cursor < queue.size():
		var p := queue[cursor]
		cursor += 1
		var route: Vector2i = paths[p]
		if route.y >= limit: continue
		var gap := enemy_gap(p,enemies)
		for i in Rules.DIRS.size():
			var next: Vector2i = p+Rules.DIRS[i]
			if paths.has(next) or e.blocked(next): continue
			if gap > 1 and enemy_gap(next,enemies) <= 1: continue
			if actor.get("faction","") == "bandit" and not e.bandit_can_enter(actor,next): continue
			paths[next] = Vector2i(i if p == origin else route.x,route.y+1)
			queue.append(next)
	return paths
