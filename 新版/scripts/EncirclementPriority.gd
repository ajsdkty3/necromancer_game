extends RefCounted
const SurroundTargets = preload("res://scripts/SurroundTargets.gd")
const Rules = preload("res://scripts/Rules.gd")
const ATTACKS = ["REND","SCRATCH","SLASH","CLEAVE","EXECUTION","CHOP","SHOOT","CARVE","STONE","HAMSTRING","BLOOD_HOOK","SHACKLE","CRUSH_ADVANCE","LACERATE","BITE","DISARM","BASH"]

# Only inspect current legal attacks: no extra path search or simulation.
static func choose(e, actor: Dictionary) -> Dictionary:
	if actor.team != "human": return {}
	var best: Dictionary = {}
	var best_score := -INF
	for a in e.actions(actor.id,false):
		var victims: Array = []
		if a.kind in ATTACKS:
			var target: Dictionary = e.unit(a.target)
			if int(e.definitions[actor.type].get("ranged_range",0)) > 0:
				if not e.clear_shot(actor,target): continue
			victims.append(target)
		elif a.kind in ["SLAUGHTER","SWEEP"]:
			for u in e.units:
				if not u.alive or u.corpse: continue
				if (a.kind == "SWEEP" and Rules.adjacent8(Rules.cell(actor.position),Rules.cell(u.position))) or (a.kind == "SLAUGHTER" and Rules.cell(u.position) in e.slaughter_cells(actor,Rules.cell(a.cell))): victims.append(u)
		else: continue
		if victims.any(func(u): return u.team == actor.team): continue
		var score := -INF
		for target in victims:
			if target.corpse or not SurroundTargets.clustered(e,actor,target): continue
			# Keep explicit defense/attack zones in force for followers.
			var order: Dictionary = e.hollow_command
			if actor.team == "undead" and actor.type in ["hollow_dog","bound_dog"] and order.get("kind","") == "ORDER_ATTACK":
				var center := Rules.cell(order.cell)
				if not Rules.adjacent8(Rules.cell(target.position),center) and Rules.cell(target.position) != center: continue
			if actor.team == "undead" and order.get("kind","") == "ORDER_DEFEND" and not e.definitions[actor.type].has("ranged_range"):
				var center := Rules.cell(order.cell)
				if not Rules.adjacent8(Rules.cell(target.position),center) and Rules.cell(target.position) != center: continue
			score = maxf(score,1000.0-float(target.hp))
		if score > best_score:
			best_score = score
			best = a
	return best
