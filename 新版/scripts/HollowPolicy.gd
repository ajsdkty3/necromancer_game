extends RefCounted
const Clearing = preload("res://scripts/CorpseClearing.gd")
const Rules = preload("res://scripts/Rules.gd")

static func choose_action(e) -> Dictionary:
	var id: String = e.active_hollow()
	var end := {"actor":id,"kind":"END_AUTO"}
	var actor: Dictionary = e.unit(id)
	if actor.is_empty() or not e.can_act(actor): return end
	var clearing := Clearing.choose(e,id)
	if not clearing.is_empty(): return clearing
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if enemies.is_empty(): return end
	var origin := Rules.cell(actor.position)
	enemies.sort_custom(func(a,b): return distance(origin,Rules.cell(a.position)) < distance(origin,Rules.cell(b.position)))
	var target: Dictionary = enemies[0]
	var legal: Array = e.actions(id,false)
	var ranged := int(e.definitions[actor.type].get("ranged_range",0)) > 0
	if ranged:
		var targets: Array = enemies.filter(func(enemy): return e.clear_shot(actor,enemy))
		if not targets.is_empty():
			for kind in [e.definitions[actor.type].special,e.definitions[actor.type].normal]:
				for enemy in targets:
					for action in legal:
						if action.kind == kind and action.get("target", "") == enemy.id: return action
			# 已有可射击目标：即使AP不足或被缴械，也不继续贴近。
			return end
		# 选择最近的可射击位置，实际仅走一步，再观察新战场。
		var firing_paths: Dictionary = e.paths(id)
		var firing_path: Array = []
		for p in firing_paths:
			if not firing_path.is_empty() and firing_paths[p].size() >= firing_path.size(): continue
			var probe := actor.duplicate(true)
			probe.position = Rules.packed(p)
			if enemies.any(func(enemy): return e.clear_shot(probe,enemy)):
				firing_path = firing_paths[p]
		if not firing_path.is_empty(): return {"actor":id,"kind":"MOVE","cell":firing_path[0]}
	for kind in [e.definitions[actor.type].get("secondary",""),e.definitions[actor.type].special,e.definitions[actor.type].normal]:
		for a in legal:
			if not ranged and a.kind == kind and kind != "DEATH_EMBRACE" and a.get("target", "") == target.id: return a
			if a.kind == kind and kind == "SLAUGHTER" and Rules.cell(target.position) in e.slaughter_cells(actor,Rules.cell(a.cell)): return a
	for action in legal:
		if action.kind == "DEATH_EMBRACE":
			var ally: Dictionary = e.unit(action.target)
			if ally.hp < ally.max_hp: return action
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
