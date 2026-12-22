extends RefCounted
const Rules = preload("res://scripts/Rules.gd")
const SurroundTargets = preload("res://scripts/SurroundTargets.gd")

static func is_dog(actor: Dictionary) -> bool:
	return actor.get("type","") in ["dog","hollow_dog","bound_dog"]

# Search the whole board so a flank detour is not mistaken for a dead end.
# Rear is spatial depth along the advance direction, not a unit archetype.
static func advance_direction(e, actor: Dictionary) -> Vector2:
	var order: Dictionary = e.hollow_command
	if actor.team == "undead" and order.get("kind","") == "ORDER_ATTACK":
		var commander: Dictionary = e.unit(str(order.get("actor","")))
		var origin: Array = order.get("origin",commander.get("position",actor.get("deployment_position",actor.position)))
		var delta := Vector2(Rules.cell(order.cell)-Rules.cell(origin))
		if delta != Vector2.ZERO: return delta.normalized()
	var allies := Vector2.ZERO
	var enemies := Vector2.ZERO
	var ally_count := 0
	var enemy_count := 0
	for unit in e.units:
		if unit.corpse: continue
		var p := Vector2(Rules.cell(unit.get("deployment_position",unit.position)))
		if unit.team == actor.team:
			allies += p
			ally_count += 1
		else:
			enemies += p
			enemy_count += 1
	var delta := enemies/maxi(1,enemy_count)-allies/maxi(1,ally_count)
	return delta.normalized() if delta != Vector2.ZERO else Vector2.LEFT if actor.team == "human" else Vector2.RIGHT

# Prefer a mage within one full turn's movement-and-bite budget; otherwise
# select the nearest reachable enemy. One BFS serves every candidate.
static func hunt_mage(e, actor: Dictionary) -> Dictionary:
	if actor.get("type","") != "dog" or actor.team != "human" or not e.can_act(actor): return {}
	var end := {"actor":actor.id,"kind":"END_UNIT"}
	var start := Rules.cell(actor.position)
	var first_step := {start:start}
	var distances := {start:0}
	var blocked := {}
	for unit in e.units:
		if unit.alive and unit.id != actor.id: blocked[Rules.cell(unit.position)] = true
	for cell in e.obstacles: blocked[Rules.cell(cell)] = true
	var queue := [start]
	var cursor := 0
	while cursor < queue.size():
		var p: Vector2i = queue[cursor]
		cursor += 1
		for direction in Rules.DIRS:
			var next: Vector2i = p+direction
			if not e.inside(next) or distances.has(next) or blocked.has(next): continue
			first_step[next] = next if p == start else first_step[p]
			distances[next] = distances[p]+1
			queue.append(next)
	var nearest := {}
	var mage := {}
	for enemy in e.units:
		if not enemy.alive or enemy.corpse or enemy.team == actor.team: continue
		var candidate := {}
		for direction in Rules.DIRS:
			var p: Vector2i = Rules.cell(enemy.position)+direction
			if not distances.has(p): continue
			if candidate.is_empty() or distances[p] < candidate.distance:
				candidate = {"target":enemy.id,"distance":distances[p],"step":first_step[p]}
		if candidate.is_empty(): continue
		if nearest.is_empty() or candidate.distance < nearest.distance: nearest = candidate
		if enemy.type == "pale_lady": mage = candidate
	var definition: Dictionary = e.definitions[actor.type]
	var pursuit_steps := maxi(0,int(definition.ap)-int(definition.normal_cost))
	var chosen: Dictionary = mage if not mage.is_empty() and mage.distance <= pursuit_steps else nearest
	if not chosen.is_empty():
		if chosen.distance == 0:
			var bite := {"actor":actor.id,"kind":"BITE","target":chosen.target}
			return bite if e.validate(bite) else end
		var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(chosen.step),"dog_target":chosen.target}
		return move if e.validate(move) else end
	var clearing: Dictionary = preload("res://scripts/CorpseClearing.gd").choose(e,actor.id)
	return clearing if not clearing.is_empty() else end

static func choose(e, actor: Dictionary) -> Dictionary:
	if not is_dog(actor) or not e.can_act(actor): return {}
	var start := Rules.cell(actor.position)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	var advance := advance_direction(e,actor)
	var ordered: bool = actor.team == "undead" and e.hollow_command.get("kind","") == "ORDER_ATTACK"
	var center := Rules.cell(e.hollow_command.cell) if ordered else Vector2i.ZERO
	var all_enemies := enemies.duplicate()
	if ordered:
		enemies = enemies.filter(func(u): return Rules.cell(u.position) == center or Rules.adjacent8(Rules.cell(u.position),center))
	var locked: Dictionary = e.unit(str(actor.get("dog_target","")))
	if locked.is_empty() or not locked.alive or locked.corpse or locked.team == actor.team: locked = {}
	if ordered and not locked.is_empty() and not locked in enemies: locked = {}
	if not locked.is_empty():
		var bite := {"actor":actor.id,"kind":"BITE","target":locked.id}
		if e.validate(bite): return bite
		if Rules.adjacent4(start,Rules.cell(locked.position)):
			return {"actor":actor.id,"kind":"END_UNIT" if actor.team == "human" else "END_AUTO"}
	var paths := {start:[]}
	var queue := [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		for direction in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var q: Vector2i = p+direction
			# Do not flank deeper than the far edge of the ordered 3x3 area.
			if ordered and Vector2(q-center).dot(advance) > absf(advance.x)+absf(advance.y)+0.001: continue
			if actor.team == "undead" and e.hollow_command.get("kind","") == "ORDER_ATTACK" and q == Rules.cell(e.hollow_command.cell): continue
			if q.x < 0 or q.y < 0 or q.x >= e.width or q.y >= e.height or paths.has(q): continue
			if Rules.packed(q) in e.obstacles or not e.occupant(q).is_empty(): continue
			paths[q] = paths[p]+[q]
			queue.append(q)
	var best := -INF
	var candidates: Array = []
	var selected: Dictionary = {}
	var route: Array = []
	for enemy in enemies:
		var target := Rules.cell(enemy.position)
		for direction in Rules.DIRS:
			var p: Vector2i = target+direction
			if ordered and not Rules.adjacent8(p,center): continue
			if not paths.has(p): continue
			var path: Array = paths[p]
			var score := Vector2(target).dot(advance)*12.0-path.size()*2.0
			# Prefer approaching the far side, then the flanks.
			score += 4.0*Vector2(direction).dot(advance)
			for step in path:
				for other in all_enemies:
					if other.id != enemy.id and Rules.adjacent4(step,Rules.cell(other.position)): score -= 3.0
			candidates.append({"score":score,"target":enemy,"path":path})
	var open := candidates.filter(func(entry): return not SurroundTargets.filled(e,actor,entry.target))
	var pursuing: Array = candidates.filter(func(entry): return not locked.is_empty() and entry.target.id == locked.id)
	if not pursuing.is_empty():
		candidates = pursuing
		for entry in candidates: entry.score = -entry.path.size()
	elif not open.is_empty(): candidates = open
	for entry in candidates:
		if entry.score > best:
			best = entry.score
			selected = entry.target
			route = entry.path
	if selected.is_empty():
		if ordered:
			var approach: Array = []
			for point in paths:
				if not Rules.adjacent8(point,center): continue
				if point == start: return {"actor":actor.id,"kind":"END_AUTO"}
				if approach.is_empty() or paths[point].size() < approach.size(): approach = paths[point]
			if not approach.is_empty():
				var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(approach[0])}
				if e.validate(move): return move
		return {}
	# Once in reach, bite rather than circling a target indefinitely.
	var bite := {"actor":actor.id,"kind":"BITE","target":selected.id}
	if e.validate(bite): return bite
	if Rules.adjacent4(start,Rules.cell(selected.position)):
		return {"actor":actor.id,"kind":"END_UNIT" if actor.team == "human" else "END_AUTO"}
	if not route.is_empty():
		var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(route[0]),"dog_target":selected.id}
		if e.validate(move): return move
	return {}
