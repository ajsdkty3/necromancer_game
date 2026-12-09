extends RefCounted
## Only clear corpses when no attack position is reachable with corpses intact.
const Rules = preload("res://scripts/Rules.gd")

static func choose(e, id: String) -> Dictionary:
	var actor: Dictionary = e.unit(id)
	if actor.is_empty() or not e.can_act(actor) or actor.disarmed: return {}
	var normal: String = e.definitions[actor.type].normal
	if normal in ["BRACE","PROTECT"]: return {}
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	var corpses: Array = e.units.filter(func(u): return u.alive and u.corpse)
	if enemies.is_empty() or corpses.is_empty(): return {}
	var origin := Rules.cell(actor.position)
	var ranged := int(e.definitions[actor.type].get("ranged_range",0)) > 0
	# Search the entire connected region, not just this turn's AP allowance.
	var paths := {origin: []}
	var queue := [origin]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		for enemy in enemies:
			if e.attack_range(probe,Rules.cell(enemy.position)) and (not ranged or e.clear_shot(probe,enemy)):
				return {}
		for direction in Rules.DIRS:
			var q: Vector2i = p + direction
			if paths.has(q) or e.blocked(q): continue
			paths[q] = paths[p] + [Rules.packed(q)]
			queue.append(q)
	# Find an eventual attack position allowing corpse cells at an extra cost.
	var frontier := [origin]
	var costs := {origin: 0}
	var routes := {origin: []}
	var blocker_id := ""
	while not frontier.is_empty():
		frontier.sort_custom(func(a,b): return costs[a] < costs[b])
		var p: Vector2i = frontier.pop_front()
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		for enemy in enemies:
			if not e.attack_range(probe,Rules.cell(enemy.position)): continue
			var ray_blocker := ""
			var clear := true
			if ranged:
				var delta := Rules.cell(enemy.position)-p
				var direction := Vector2i(signi(delta.x),signi(delta.y))
				var ray := p+direction
				while ray != Rules.cell(enemy.position):
					var occupant: Dictionary = e.occupant(ray)
					if e.obstacles.has(Rules.packed(ray)) or (not occupant.is_empty() and not occupant.corpse and occupant.id != id):
						clear = false
						break
					if not occupant.is_empty() and occupant.corpse and ray_blocker == "": ray_blocker = occupant.id
					ray += direction
			if not clear: continue
			for step in routes[p]:
				var occupant: Dictionary = e.occupant(Rules.cell(step))
				if not occupant.is_empty() and occupant.corpse:
					blocker_id = occupant.id
					break
			if blocker_id == "": blocker_id = ray_blocker
			if blocker_id != "": break
		if blocker_id != "": break
		for direction in Rules.DIRS:
			var q: Vector2i = p+direction
			if not e.inside(q) or e.obstacles.has(Rules.packed(q)): continue
			var occupant: Dictionary = e.occupant(q)
			if not occupant.is_empty() and not occupant.corpse and occupant.id != id: continue
			var cost: int = costs[p]+1+(10 if not occupant.is_empty() and occupant.corpse else 0)
			if costs.has(q) and costs[q] <= cost: continue
			costs[q] = cost
			routes[q] = routes[p]+[Rules.packed(q)]
			if q not in frontier: frontier.append(q)
	if blocker_id == "": return {}
	var blocker: Dictionary = e.unit(blocker_id)
	# Reuse legal attacks; never invent an attack for support-only units.
	var legal: Array = e.actions(id,false)
	# Use a single-target extra action when an unaffordable sweep or friendly
	# fire would otherwise stop a unit from clearing the only way forward.
	for action in legal:
		if action.kind not in ["CLEAVE","EXECUTION","DEVOUR"]: continue
		if action.get("target","") == blocker_id: return action
	for action in legal:
		if action.kind != normal: continue
		if action.get("target","") == blocker_id and (not ranged or e.clear_shot(actor,blocker)): return action
		if normal == "SWEEP" and Rules.adjacent8(origin,Rules.cell(blocker.position)):
			if not e.units.any(func(u): return u.alive and not u.corpse and u.team == actor.team and u.id != id and Rules.adjacent8(origin,Rules.cell(u.position))): return action
		if normal == "SLAUGHTER":
			var cells: Array = e.slaughter_cells(actor,Rules.cell(action.cell))
			if Rules.cell(blocker.position) in cells and not e.units.any(func(u): return u.alive and not u.corpse and u.team == actor.team and Rules.cell(u.position) in cells): return action
	var best: Array = []
	for p in paths:
		if p == origin: continue
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		if e.attack_range(probe,Rules.cell(blocker.position)) and (not ranged or e.clear_shot(probe,blocker)):
			if best.is_empty() or paths[p].size() < best.size(): best = paths[p]
	if not best.is_empty():
		var move := {"actor":id,"kind":"MOVE","cell":best[0]}
		if e.validate(move): return move
	return {}
