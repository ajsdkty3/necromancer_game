extends RefCounted
const Clearing = preload("res://scripts/CorpseClearing.gd")
const Rules = preload("res://scripts/Rules.gd")

static func choose_action(e) -> Dictionary:
	var id: String = e.active_hollow()
	var end := {"actor":id,"kind":"END_AUTO"}
	var actor: Dictionary = e.unit(id)
	if actor.is_empty() or not e.can_act(actor): return end
	if e.units.any(func(u): return u.alive and u.team == actor.team and u.type == "pale_lady" and not u.has("revived_damage")):
		if Rules.is_hollow(actor):
			return end if e.hollow_command.is_empty() else follow_command(e,actor,end)
		# Newly raised followers inherit the current attack order on their first turn.
		if actor.has("revived_damage") and e.hollow_command.get("kind","") == "ORDER_ATTACK":
			return follow_command(e,actor,end)
	var clearing := Clearing.choose(e,id)
	if not clearing.is_empty(): return clearing
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if enemies.is_empty(): return end
	var origin := Rules.cell(actor.position)
	enemies.sort_custom(func(a,b): return distance(origin,Rules.cell(a.position)) < distance(origin,Rules.cell(b.position)))
	var target: Dictionary = enemies[0]
	var legal: Array = e.actions(id,false)
	for action in legal:
		if action.kind == "DEVOUR": return action
	var ranged := int(e.definitions[actor.type].get("ranged_range",0)) > 0
	if ranged:
		var shot := ranged_engagement(e,actor,enemies,legal,end)
		if not shot.is_empty(): return shot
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
	var attack_kinds: Array = [e.definitions[actor.type].special,e.definitions[actor.type].normal]
	for kind in ["CLEAVE","EXECUTION"]:
		if e.definitions[actor.type].get("extra_actions",{}).has(kind): attack_kinds.push_front(kind)
	for kind in attack_kinds:
		for a in legal:
			if not ranged and a.kind == kind and kind != "BLESSING" and a.get("target", "") == target.id: return a
			if a.kind == kind and kind == "SLAUGHTER" and Rules.cell(target.position) in e.slaughter_cells(actor,Rules.cell(a.cell)): return a
	for action in legal:
		if action.kind == "BLESSING":
			var ally: Dictionary = e.unit(action.target)
			if not ally.auto_done and int(ally.get("blessing",0)) == 0: return action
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

static func follow_command(e, actor: Dictionary, end: Dictionary) -> Dictionary:
	var order: Dictionary = e.hollow_command
	var origin := Rules.cell(actor.position)
	if order.kind == "SCATTER":
		var peers: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.id != actor.id and Rules.is_hollow(u))
		var best := origin
		var score := spacing(origin,peers)
		var paths: Dictionary = e.paths(actor.id)
		for direction in Rules.DIRS:
			var candidate: Vector2i = origin+direction
			if paths.has(candidate) and spacing(candidate,peers) > score:
				best = candidate
				score = spacing(candidate,peers)
		return end if best == origin else {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(best)}

	var destination := Rules.cell(order.cell)
	if destination == origin: return end
	var occupied: Dictionary = {}
	for u in e.units:
		if u.alive and u.id != actor.id: occupied[Rules.cell(u.position)] = u
	var path: Array = []
	var attacking: bool = order.kind == "ORDER_ATTACK"
	var legal: Array = e.actions(actor.id,false)
	if attacking:
		for action in legal:
			if action.kind == "DEVOUR": return action
	if attacking:
		var designated: Dictionary = occupied.get(destination,{})
		if not designated.is_empty() and (designated.team == actor.team or designated.corpse):
			var attack := attack_blocker(e,actor,designated,legal,designated.corpse)
			if not attack.is_empty(): return attack
		var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
		enemies.sort_custom(func(a,b): return distance(origin,Rules.cell(a.position)) < distance(origin,Rules.cell(b.position)))
		if int(e.definitions[actor.type].get("ranged_range",0)) > 0:
			var shot := ranged_engagement(e,actor,enemies,legal,end)
			if not shot.is_empty(): return shot
		else:
			for enemy in enemies:
				var attack := attack_blocker(e,actor,enemy,legal)
				if not attack.is_empty(): return attack
	else:
		path = command_path(e,origin,destination,occupied,0)
		if path == [origin]: return end
	if path.is_empty(): path = command_path(e,origin,destination,occupied,1,attacking)
	# Only permit clearing after a full-board search finds no corpse-free route.
	# This is independent of remaining AP, so a long detour is still preferred.
	var corpses_block_all_routes := path.is_empty()
	if corpses_block_all_routes: path = command_path(e,origin,destination,occupied,2,attacking)
	if path.is_empty() or path == [origin]: return end
	var blocker: Dictionary = {}
	for step in path:
		if occupied.has(step):
			blocker = occupied[step]
			break
	if not blocker.is_empty():
		var attack := attack_blocker(e,actor,blocker,legal,corpses_block_all_routes)
		if not attack.is_empty(): return attack
	var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(path[0])}
	return move if e.validate(move) else end

static func ranged_engagement(e, actor: Dictionary, enemies: Array, legal: Array, end: Dictionary) -> Dictionary:
	var targets: Array = enemies.filter(func(enemy): return e.clear_shot(actor,enemy))
	if targets.is_empty(): return {}
	var definition: Dictionary = e.definitions[actor.type]
	for kind in [definition.special,definition.normal]:
		for target in targets:
			for action in legal:
				if action.kind != kind or action.get("target","") != target.id: continue
				var retreat := ranged_retreat(e,actor,target,int(definition.normal_cost))
				return action if retreat.is_empty() else retreat
	# A clear shot takes precedence over continuing the approach, even after firing.
	return end

static func ranged_retreat(e, actor: Dictionary, target: Dictionary, shot_cost: int) -> Dictionary:
	var budget: int = e.resource(actor)-shot_cost
	var origin := Rules.cell(actor.position)
	var target_cell := Rules.cell(target.position)
	var delta := (target_cell-origin).abs()
	var best_range := maxi(delta.x,delta.y)
	if budget <= 0 or best_range >= int(e.definitions[actor.type].ranged_range): return {}
	var best := origin
	var least_cost := budget+1
	var paths: Dictionary = e.paths(actor.id)
	var probe := actor.duplicate()
	for point in paths:
		var cost: int = paths[point].size()
		if cost > budget: continue
		delta = (target_cell-point).abs()
		var reach := maxi(delta.x,delta.y)
		if reach < best_range or (reach == best_range and (best == origin or cost >= least_cost)): continue
		probe.position = Rules.packed(point)
		if not e.clear_shot(probe,target): continue
		best = point
		best_range = reach
		least_cost = cost
	return {} if best == origin else {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(best)}

static func spacing(cell: Vector2i, peers: Array) -> int:
	var score := 0
	for ally in peers:
		score += mini(3,distance(cell,Rules.cell(ally.position)))
	return score

# Search freely for defense, then allow enemy cells as prospective blockers.
# Corpses are included only when they cut off every other route.
static func command_path(e, origin: Vector2i, destination: Vector2i, occupied: Dictionary, blockers: int, attack_friendly_destination := false) -> Array:
	var goals := [destination]
	var target: Dictionary = occupied.get(destination,{})
	if e.obstacles.has(Rules.packed(destination)) or (not attack_friendly_destination and not target.is_empty() and (target.team == "undead" or target.corpse)):
		goals = []
		for direction in Rules.DIRS:
			goals.append(destination+direction)
	var previous := {origin:origin}
	var queue := [origin]
	var head := 0
	while head < queue.size():
		var point: Vector2i = queue[head]
		head += 1
		if point in goals:
			if point == origin: return [origin]
			var path: Array = []
			while point != origin:
				path.push_front(point)
				point = previous[point]
			return path
		for direction in Rules.DIRS:
			var next: Vector2i = point+direction
			if previous.has(next) or not e.inside(next) or e.obstacles.has(Rules.packed(next)): continue
			var unit: Dictionary = occupied.get(next,{})
			if not unit.is_empty() and ((unit.team == "undead" and not (attack_friendly_destination and next == destination)) or blockers == 0 or (unit.corpse and blockers < 2)): continue
			previous[next] = point
			queue.append(next)
	return []

static func attack_blocker(e, actor: Dictionary, blocker: Dictionary, legal: Array, allow_corpse := false) -> Dictionary:
	if blocker.corpse and not allow_corpse: return {}
	var d: Dictionary = e.unit_definition(actor)
	var origin := Rules.cell(actor.position)
	var target := Rules.cell(blocker.position)
	var attack_kinds: Array = [d.special,d.normal]
	for kind in ["CLEAVE","EXECUTION","DEVOUR"]:
		if d.get("extra_actions",{}).has(kind): attack_kinds.push_front(kind)
	for kind in attack_kinds:
		for action in legal:
			if action.kind != kind: continue
			if action.get("target","") == blocker.id and (not d.has("ranged_range") or e.clear_shot(actor,blocker)): return action
			var cells: Array = []
			if kind == "SWEEP" and Rules.adjacent8(origin,target):
				for u in e.units:
					if u.alive and u.id != actor.id and Rules.adjacent8(origin,Rules.cell(u.position)):
						cells.append(Rules.cell(u.position))
			elif kind == "SLAUGHTER":
				cells = e.slaughter_cells(actor,Rules.cell(action.cell))
			if target in cells and (blocker.team == actor.team or not e.units.any(func(u): return u.alive and not u.corpse and u.team == actor.team and Rules.cell(u.position) in cells)):
				return action
	return {}

static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)
