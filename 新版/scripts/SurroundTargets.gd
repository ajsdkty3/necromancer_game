extends RefCounted
const Rules = preload("res://scripts/Rules.gd")

static func filled(e, actor: Dictionary, target: Dictionary) -> bool:
	var count := 0
	for unit in e.units:
		if not unit.alive or unit.id == actor.id: continue
		if not Rules.adjacent4(Rules.cell(unit.position),Rules.cell(target.position)): continue
		if not unit.corpse and unit.team == actor.team:
			count += 1
	return count >= 3

static func available(e, actor: Dictionary) -> Array:
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team != actor.team)
	var open := enemies.filter(func(u): return not filled(e,actor,u))
	return open if not open.is_empty() else enemies

# Tactical crowding preference only: grants no damage, status or skill unlock.
static func clustered(e, actor: Dictionary, target: Dictionary) -> bool:
	if target.corpse or not target.alive or target.team == actor.team: return false
	var count := 0
	for unit in e.units:
		if unit.alive and not unit.corpse and unit.team == actor.team and Rules.adjacent4(Rules.cell(unit.position),Rules.cell(target.position)):
			count += 1
	return count >= 3
