extends RefCounted
## Clear corpses when they block the attack route or force a long detour.
const Rules = preload("res://scripts/Rules.gd")
const CORPSE_PATH_COST := 3

static func choose(e, id: String, focus_id := "") -> Dictionary:
	var actor: Dictionary = e.unit(id)
	if actor.is_empty() or not e.can_act(actor) or actor.disarmed: return {}
	var normal: String = e.definitions[actor.type].normal
	if normal in ["BRACE","PROTECT"]: return {}
	var enemies: Array = e.units.filter(func(u):
		return u.alive and not u.corpse and u.team != actor.team and (focus_id == "" or u.id == focus_id))
	var corpses: Array = e.units.filter(func(u): return u.alive and u.corpse)
	if enemies.is_empty() or corpses.is_empty(): return {}
	var bandit: bool = actor.team == "human" and actor.get("faction","") == "bandit"
	var origin := Rules.cell(actor.position)
	var ranged := int(e.definitions[actor.type].get("ranged_range",0)) > 0
	# Search the entire connected region, not just this turn's AP allowance.
	var paths := {origin: []}
	var queue := [origin]
	var detour_cost: float = INF
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		for enemy in enemies:
			if e.attack_range(probe,Rules.cell(enemy.position)) and (not ranged or e.clear_shot(probe,enemy)):
				detour_cost = minf(detour_cost,paths[p].size())
				if detour_cost <= int(actor.max_ap): return {}
		for direction in Rules.DIRS:
			var q: Vector2i = p + direction
			if paths.has(q) or e.blocked(q): continue
			if bandit and not e.bandit_can_enter(actor,q): continue
			paths[q] = paths[p] + [Rules.packed(q)]
			queue.append(q)
	# Find an eventual attack position allowing corpse cells at an extra cost.
	var frontier := [origin]
	var costs := {origin: 0}
	var routes := {origin: []}
	var blocker_id := ""
	var best_cost := detour_cost
	while not frontier.is_empty():
		frontier.sort_custom(func(a,b): return costs[a] < costs[b])
		var p: Vector2i = frontier.pop_front()
		if costs[p] >= best_cost: break
		var probe := actor.duplicate(true)
		probe.position = Rules.packed(p)
		for enemy in enemies:
			if not e.attack_range(probe,Rules.cell(enemy.position)): continue
			var ray_blocker := ""
			var ray_cost := 0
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
					if not occupant.is_empty() and occupant.corpse:
						if ray_blocker == "": ray_blocker = occupant.id
						ray_cost += CORPSE_PATH_COST
					ray += direction
			if not clear or costs[p] + ray_cost >= best_cost: continue
			var candidate := ray_blocker
			for step in routes[p]:
				var occupant: Dictionary = e.occupant(Rules.cell(step))
				if not occupant.is_empty() and occupant.corpse:
					candidate = occupant.id
					break
			if candidate != "":
				blocker_id = candidate
				best_cost = costs[p] + ray_cost
		for direction in Rules.DIRS:
			var q: Vector2i = p+direction
			if not e.inside(q) or e.obstacles.has(Rules.packed(q)): continue
			if bandit and not e.bandit_can_enter(actor,q): continue
			var occupant: Dictionary = e.occupant(q)
			if not occupant.is_empty() and not occupant.corpse and occupant.id != id: continue
			var cost: int = costs[p]+1+(CORPSE_PATH_COST if not occupant.is_empty() and occupant.corpse else 0)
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
