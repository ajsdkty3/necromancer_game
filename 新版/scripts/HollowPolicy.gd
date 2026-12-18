extends RefCounted
const Priority = preload("res://scripts/EncirclementPriority.gd")
const Clearing = preload("res://scripts/CorpseClearing.gd")
const Rules = preload("res://scripts/Rules.gd")
const Dogs = preload("res://scripts/DogPolicy.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

static func choose_action(e) -> Dictionary:
	var id: String = e.active_hollow()
	var end := {"actor":id,"kind":"END_AUTO"}
	var actor: Dictionary = e.unit(id)
	if actor.is_empty() or not e.can_act(actor): return end
	# Local feeding takes priority over orders and route planning.
	var devour := adjacent_devour(e,actor)
	if not devour.is_empty(): return devour
	if e.hollow_command.get("kind","") == "ORDER_ATTACK":
		if actor.get("order_opening_advance",false):
			var advance := opening_advance(e,actor)
			if not advance.is_empty(): return advance
		elif int(actor.ap) == int(actor.max_ap):
			var opening := opening_attack(e,actor)
			if not opening.is_empty(): return opening
	var commander_alive: bool = e.units.any(func(u): return u.alive and u.team == actor.team and u.type == "pale_lady")
	if not commander_alive or (not e.hollow_command.is_empty() and e.hollow_command.get("kind","") != "SCATTER"):
		var area := area_action(e,actor)
		if not area.is_empty(): return area
		var preferred := Priority.choose(e,actor)
		if not preferred.is_empty(): return preferred
	if e.units.any(func(u): return u.alive and u.team == actor.team and u.type == "pale_lady"):
		if Rules.is_hollow(actor):
			return end if e.hollow_command.is_empty() else follow_command(e,actor,end)
	var clearing := Clearing.choose(e,id)
	var dog_action := Dogs.choose(e,actor)
	if not dog_action.is_empty(): return dog_action
	if not clearing.is_empty(): return clearing
	return nearest_enemy_action(e,actor,end)

static func opening_attack(e, actor: Dictionary) -> Dictionary:
	var area := area_action(e,actor)
	if not area.is_empty(): return area
	var legal := safe_actions(e,actor)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	var destination := Rules.cell(e.hollow_command.cell)
	enemies.sort_custom(func(a,b):
		if (Rules.cell(a.position) == destination) != (Rules.cell(b.position) == destination): return Rules.cell(a.position) == destination
		if e.surrounded(actor,a) != e.surrounded(actor,b): return e.surrounded(actor,a)
		return a.hp < b.hp)
	for enemy in enemies:
		var attack := attack_blocker(e,actor,enemy,legal)
		if not attack.is_empty(): return attack
	return {}

static func opening_advance(e, actor: Dictionary) -> Dictionary:
	var origin := Rules.cell(actor.position)
	var destination := Rules.cell(e.hollow_command.cell)
	var occupied := {}
	for u in e.units:
		if u.alive and u.id != actor.id: occupied[Rules.cell(u.position)] = u
	var path := command_path(e,origin,destination,occupied,1,true)
	if path.is_empty() or path == [origin]: return {}
	var action := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(path[0])}
	return action if e.validate(action) else {}

static func nearest_enemy_action(e, actor: Dictionary, end: Dictionary) -> Dictionary:
	var id: String = actor.id
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if enemies.is_empty(): return end
	var origin := Rules.cell(actor.position)
	enemies.sort_custom(func(a,b): return distance(origin,Rules.cell(a.position)) < distance(origin,Rules.cell(b.position)))
	var target: Dictionary = enemies[0]
	var legal: Array = safe_actions(e,actor)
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

static func adjacent_devour(e, actor: Dictionary) -> Dictionary:
	var action: Dictionary = e.definitions[actor.type].get("extra_actions",{}).get("DEVOUR",{})
	if action.is_empty() or actor.disarmed or e.resource(actor) < int(action.cost): return {}
	var best: Dictionary = {}
	for direction in Rules.DIRS:
		var target: Dictionary = e.occupant(Rules.cell(actor.position)+direction)
		if not target.is_empty() and target.corpse and (best.is_empty() or target.hp > best.hp): best = target
	return {} if best.is_empty() else {"actor":actor.id,"kind":"DEVOUR","target":best.id}

static func follow_command(e, actor: Dictionary, end: Dictionary) -> Dictionary:
	var order: Dictionary = e.hollow_command
	if order.kind == "AUTO_ATTACK":
		var clearing := Clearing.choose(e,actor.id)
		return clearing if not clearing.is_empty() else nearest_enemy_action(e,actor,end)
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
	if order.kind == "ORDER_DEFEND": return defend_area(e,actor,destination,end)
	if destination == origin: return end
	var occupied: Dictionary = {}
	for u in e.units:
		if u.alive and u.id != actor.id: occupied[Rules.cell(u.position)] = u
	var path: Array = []
	var attacking: bool = order.kind == "ORDER_ATTACK"
	var legal: Array = safe_actions(e,actor)
	if attacking:
		for action in legal:
			if action.kind == "DEVOUR": return action
	if attacking:
		if Dogs.is_dog(actor):
			var ordered_dog := Dogs.choose(e,actor)
			return end if ordered_dog.is_empty() else ordered_dog
		var designated: Dictionary = occupied.get(destination,{})
		if not designated.is_empty():
			var priority := engage_designated(e,actor,designated,legal)
			if not priority.is_empty(): return priority
		var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
		var dog_action := Dogs.choose(e,actor)
		if not dog_action.is_empty(): return dog_action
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

static func engage_designated(e, actor: Dictionary, target: Dictionary, legal: Array) -> Dictionary:
	var direct := attack_blocker(e,actor,target,legal,target.corpse)
	if not direct.is_empty(): return direct
	var paths: Dictionary = e.paths(actor.id)
	var candidates: Array = paths.keys()
	candidates.sort_custom(func(a,b): return paths[a].size() < paths[b].size())
	var preview = Planner.restore(e.observation())
	var probe: Dictionary = preview.unit(actor.id)
	var victim: Dictionary = preview.unit(target.id)
	var reach := maxi(1,int(e.definitions[actor.type].get("ranged_range",1)))
	for point in candidates:
		var delta: Vector2i = (point-Rules.cell(target.position)).abs()
		if maxi(delta.x,delta.y) > reach: continue
		probe.position = Rules.packed(point)
		probe.ap = int(actor.ap)-paths[point].size()
		if probe.ap <= 0: continue
		var attack := attack_blocker(preview,probe,victim,preview.actions(actor.id,false),target.corpse)
		if not attack.is_empty():
			return {"actor":actor.id,"kind":"MOVE","cell":paths[point][0]}
	return {}

static func defend_area(e, actor: Dictionary, center: Vector2i, end: Dictionary) -> Dictionary:
	var definition: Dictionary = e.unit_definition(actor)
	if not definition.has("ranged_range"):
		return defend_position(e,actor,center,end)
	var origin := Rules.cell(actor.position)
	if origin.x > center.x or (origin.x != center.x and int(actor.get("defend_arrived_column",-1)) != center.x):
		return approach_defense_column(e,actor,center,end)
	var legal: Array = safe_actions(e,actor)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	# Prefer defense-zone intruders, then enemies along the approach.
	enemies.sort_custom(func(a,b): return distance(Rules.cell(a.position),center) < distance(Rules.cell(b.position),center))
	var shot: Dictionary = {}
	for enemy in enemies:
		shot = attack_blocker(e,actor,enemy,legal)
		if not shot.is_empty(): break
	if not shot.is_empty(): return shot
	if enemies.is_empty() or actor.disarmed: return end
	if enemies.any(func(enemy): return e.clear_shot(actor,enemy)): return end
	# Find firing positions with one board search, without occupying the defense zone.
	var queue := [origin]
	var previous := {origin:origin}
	var costs := {origin:0}
	var firing := {}
	var head := 0
	var probe := actor.duplicate(true)
	while head < queue.size():
		var point: Vector2i = queue[head]
		head += 1
		probe.position = Rules.packed(point)
		for enemy in enemies:
			if not firing.has(enemy.id) and e.clear_shot(probe,enemy): firing[enemy.id] = point
		if firing.size() == enemies.size(): break
		for direction in Rules.DIRS:
			var next: Vector2i = point+direction
			if next.x > center.x or previous.has(next) or not e.inside(next) or e.obstacles.has(Rules.packed(next)) or not e.occupant(next).is_empty(): continue
			previous[next] = point
			costs[next] = int(costs[point])+1
			queue.append(next)
	var best := origin
	var budget: int = e.resource(actor)-int(definition.normal_cost)
	var shortest := 99999
	for enemy in enemies:
		if not firing.has(enemy.id): continue
		var point: Vector2i = firing[enemy.id]
		if int(costs[point]) <= budget:
			best = point
			break
		if int(costs[point]) < shortest:
			shortest = int(costs[point])
			best = point
	if best == origin:
		var clearing := Clearing.choose(e,actor.id)
		return end if clearing.is_empty() or clearing.kind == "MOVE" else clearing
	while previous[best] != origin: best = previous[best]
	var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(best)}
	return move if e.validate(move) else end

static func approach_defense_column(e, actor: Dictionary, center: Vector2i, end: Dictionary) -> Dictionary:
	var origin := Rules.cell(actor.position)
	var queue := [origin]
	var previous := {origin:origin}
	var head := 0
	while head < queue.size():
		var point: Vector2i = queue[head]
		head += 1
		if point.x == center.x:
			while previous[point] != origin: point = previous[point]
			var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(point)}
			return move if e.validate(move) else end
		for direction in Rules.DIRS:
			var next: Vector2i = point+direction
			if next.x > maxi(origin.x,center.x) or previous.has(next) or not e.inside(next) or e.obstacles.has(Rules.packed(next)) or not e.occupant(next).is_empty(): continue
			previous[next] = point
			queue.append(next)
	# Only clear a blocker when every open route to the column is unavailable.
	var clearing := Clearing.choose(e,actor.id)
	return end if clearing.is_empty() or clearing.kind == "MOVE" else clearing

static func melee_defense_area(e, team: String, center: Vector2i, origin: Vector2i) -> Array:
	var area: Array = []
	var max_radius := maxi(maxi(center.x,e.width-1-center.x),maxi(center.y,e.height-1-center.y))
	for radius in range(1,maxi(1,max_radius)+1):
		var has_available_cell := false
		for y in range(maxi(0,center.y-radius),mini(e.height,center.y+radius+1)):
			for x in range(maxi(0,center.x-radius),mini(e.width,center.x+radius+1)):
				var p := Vector2i(x,y)
				if radius > 1 and maxi(absi(x-center.x),absi(y-center.y)) != radius: continue
				if e.obstacles.has(Rules.packed(p)): continue
				area.append(p)
				var resident: Dictionary = e.occupant(p)
				if p == origin or resident.is_empty() or resident.corpse or resident.team != team:
					has_available_cell = true
		if has_available_cell: break
	return area

static func defend_position(e, actor: Dictionary, center: Vector2i, end: Dictionary) -> Dictionary:
	var origin := Rules.cell(actor.position)
	var legal: Array = safe_actions(e,actor)
	var area := melee_defense_area(e,actor.team,center,origin)
	var targets: Array = e.units.filter(func(u): return u.alive and (u.corpse or u.team != actor.team) and Rules.cell(u.position) in area)
	if origin in area:
		for enemy in e.units:
			if enemy.alive and not enemy.corpse and enemy.team != actor.team and Rules.adjacent4(origin,Rules.cell(enemy.position)):
				var attack := attack_blocker(e,actor,enemy,legal)
				if not attack.is_empty(): return attack
		for target in targets:
			var attack := attack_blocker(e,actor,target,legal,target.corpse)
			if not attack.is_empty(): return attack
		# Reposition inside the assigned defense area to engage intruders.
		if targets.is_empty(): return end
	var goals: Array = []
	for p in area:
		var resident: Dictionary = e.occupant(p)
		if p != origin and not resident.is_empty() and (origin in area or (resident.team == actor.team and not resident.corpse)): continue
		if origin in area:
			var probe := actor.duplicate(true)
			probe.position = Rules.packed(p)
			if not targets.any(func(target): return e.clear_shot(probe,target) if e.definitions[actor.type].has("ranged_range") else Rules.adjacent4(p,Rules.cell(target.position))): continue
		goals.append(p)
	# Shortest open route first, even alongside enemies. Clear blockers only
	# after a full-board search proves that no open approach exists.
	for mode in range(1,4):
		var previous := {origin:origin}
		var queue := [origin]
		while not queue.is_empty():
			var p: Vector2i = queue.pop_front()
			if p in goals:
				var path: Array = []
				while p != origin:
					path.push_front(p)
					p = previous[p]
				for step in path:
					var blocker: Dictionary = e.occupant(step)
					if not blocker.is_empty():
						var attack := attack_blocker(e,actor,blocker,legal,mode == 3 or step in area)
						if not attack.is_empty(): return attack
						break
				if path.is_empty(): return end
				var move := {"actor":actor.id,"kind":"MOVE","cell":Rules.packed(path[0])}
				return move if e.validate(move) else end
			for direction in Rules.DIRS:
				var q: Vector2i = p+direction
				if previous.has(q) or not e.inside(q) or e.obstacles.has(Rules.packed(q)): continue
				if origin in area and q not in area: continue
				var occupant: Dictionary = e.occupant(q)
				if not occupant.is_empty():
					if occupant.team == actor.team and not occupant.corpse: continue
					# Occupied defense destinations are goals to clear, not transit
					# cells to avoid in favor of a farther empty defense cell.
					if q not in goals and (mode < 2 or (occupant.corpse and mode < 3)): continue
				previous[q] = p
				queue.append(q)
	return end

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
	if attack_friendly_destination:
		goals = []
		for y in range(-1,2):
			for x in range(-1,2):
				if x != 0 or y != 0: goals.append(destination+Vector2i(x,y))
	elif e.obstacles.has(Rules.packed(destination)) or (not target.is_empty() and (target.team == "undead" or target.corpse)):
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
			if attack_friendly_destination and next == destination: continue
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
			if action.kind != kind or not safe_attack(e,actor,action): continue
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


static func area_action(e, actor: Dictionary) -> Dictionary:
	var d: Dictionary = e.definitions[actor.type]
	if d.normal not in ["SCREAM","DETONATE","PLAGUE"] or actor.disarmed or e.resource(actor) < int(d.normal_cost): return {}
	var targets: Array = e.undead_area_targets(actor)
	var enemies := targets.filter(func(t): return not t.corpse and t.team != actor.team).size()
	if enemies == 0: return {}
	if targets.any(func(t): return not t.corpse and t.team == actor.team): return {}
	return {"actor":actor.id,"kind":d.normal}

# AI policy restriction only; manual friendly fire remains a legal combat action.
static func safe_attack(e, actor: Dictionary, action: Dictionary) -> bool:
	if action.kind in Priority.ATTACKS:
		var target: Dictionary = e.unit(action.get("target",""))
		if target.is_empty() or (not target.corpse and target.team == actor.team): return false
		if e.definitions[actor.type].has("ranged_range") and not e.clear_shot(actor,target): return false
	elif action.kind in ["SWEEP","SLAUGHTER"]:
		var cells: Array = e.slaughter_cells(actor,Rules.cell(action.cell)) if action.kind == "SLAUGHTER" else []
		for ally in e.units:
			if not ally.alive or ally.corpse or ally.id == actor.id or ally.team != actor.team: continue
			if (action.kind == "SWEEP" and Rules.adjacent8(Rules.cell(actor.position),Rules.cell(ally.position))) or Rules.cell(ally.position) in cells: return false
	elif action.kind in ["SCREAM","DETONATE","PLAGUE"]:
		if e.undead_area_targets(actor).any(func(t): return not t.corpse and t.team == actor.team): return false
	return true

static func safe_actions(e, actor: Dictionary) -> Array:
	return e.actions(actor.id,false).filter(func(a): return safe_attack(e,actor,a))
