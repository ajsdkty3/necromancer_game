extends RefCounted
const Rules = preload("res://scripts/Rules.gd")

static func choose_action(e) -> Dictionary:
	var id: String = e.active_hollow()
	var end := {"actor":id,"kind":"END_AUTO"}
	var actor: Dictionary = e.unit(id)
	if actor.is_empty() or not e.can_act(actor): return end
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if enemies.is_empty(): return end
	var origin := Rules.cell(actor.position)
	enemies.sort_custom(func(a,b): return distance(origin,Rules.cell(a.position)) < distance(origin,Rules.cell(b.position)))
	var target: Dictionary = enemies[0]
	var legal: Array = e.actions(id,false)
	for kind in [e.definitions[actor.type].special,e.definitions[actor.type].normal]:
		for a in legal:
			if a.kind == kind and a.get("target", "") == target.id: return a
	# 架镰后保持姿态；不为了继续追逐而立即解除。
	if actor.braced: return end
	var paths: Dictionary = e.paths(id)
	var best := origin
	var best_distance := distance(origin,Rules.cell(target.position))
	var best_cost := 999
	for p in paths:
		var remaining := distance(p,Rules.cell(target.position))
		if remaining < best_distance or (remaining == best_distance and paths[p].size() < best_cost and best != origin):
			best = p
			best_distance = remaining
			best_cost = paths[p].size()
	if best != origin:
		return {"actor":id,"kind":"MOVE","cell":paths[best][0]}
	return end

static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)
