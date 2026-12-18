extends "res://tests/simulate_new_route_two.gd"
const Route = preload("res://scripts/RouteThree.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
var careful := false
var choice_rng := RandomNumberGenerator.new()
var uses := {"reserve_changes":0,"summons":0,"traits":0,"charges":0,"resurrections":0}

func run():
	var exporting := "--export-boss-fixtures" in OS.get_cmdline_user_args()
	var samples := 3
	var seed_base := 1200
	var policies := [false,true]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--samples="): samples = int(arg.trim_prefix("--samples="))
		if arg.begins_with("--seed="): seed_base = int(arg.trim_prefix("--seed="))
		if arg == "--serious": policies = [true]
		if arg == "--casual": policies = [false]
	var report: Array = []
	for sample in samples:
		for policy in policies:
			careful = policy
			choice_rng.seed = seed_base+sample
			uses = {"reserve_changes":0,"summons":0,"traits":0,"charges":0,"resurrections":0}
			var c = Route.new()
			c.start_new(seed_base+sample)
			print("RUN ",seed_base+sample," serious=" ,careful)
			while c.state != "complete":
				if c.state == "choice":
					var index := choice_rng.randi_range(0,c.node().offers.size()-1)
					if careful:
						index = 0
						var score := -INF
						for i in c.node().offers.size():
							var value := 0.0
							for kind in c.node().offers[i]: value += c.node().offers[i][kind]*unit_value(c.definitions["hollow_"+kind])
							if value > score:
								score = value
								index = i
					assert(c.choose_followers(index))
				elif c.state == "map":
					var lanes: Array = c.available_lanes()
					var index: int = lanes[choice_rng.randi_range(0,lanes.size()-1)]
					if careful:
						var score := -INF
						for n in c.locations[c.stage]:
							if n.lane not in lanes: continue
							var value := 0.0
							if n.kind == "event":
								value = [8,4,7,9,7,12,10,13,12,11][n.event]
								if c.roster.size() < 7 and n.event >= 5: value += 15
								if n.event == 3 and c.elite_sacrifice_progress >= 3: value += 15
								if n.event == 3 and c.elite_sacrifice_progress == 5: value = -1
							elif n.kind == "battle":
								for kind in n.encounters[0].enemies: value -= n.encounters[0].enemies[kind]*unit_value(c.definitions[kind])
							if value > score:
								score = value
								index = n.lane
					assert(c.choose_location(index))
				elif c.state == "shop":
					c.advance()
				elif c.state == "event":
					if c.node().event in [0,4]:
						var row := 1 if c.node().event == 0 else 0
						var recipients: Array = c.roster.filter(func(m): return c.formation_row(m) == row)
						if recipients.is_empty(): assert(c.abandon_event())
						else:
							if careful: recipients.sort_custom(func(a,b): return unit_value(c.definitions[a.type]) > unit_value(c.definitions[b.type]))
							var m: Dictionary = recipients[0]
							assert(c.apply_event(m.id,0 if m.get("sacrifice_traits",[]).size() >= c.Traits.capacity(m) else -1))
					elif c.node().event == 8: assert(c.resolve_binding_grave())
					elif c.node().event == 9: assert(c.resolve_corpse_grave(true))
					else: assert(c.apply_event())
				elif c.state == "camp":
					if careful: prepare(c)
					c.advance()
				elif c.state == "battle":
					var e = c.battle
					if exporting and c.stage == 12:
						export_boss_fixture(c,seed_base+sample)
						break
					e.simulation = true
					issued_round = -1
					Human.cached_steps.clear()
					var count := 0
					var start := Time.get_ticks_msec()
					var allies: int = e.units.filter(func(u): return u.team == "undead").size()
					while e.winner == "" and e.round_number <= 35 and count < 1800:
						var a: Dictionary
						if e.phase == "human":
							var id: String = e.human_order[e.human_index]
							a = Human.choose_action(e.observation(),e.actions(id))
						elif e.active_hollow() != "": a = Hollow.choose_action(e)
						else: a = player_action(e,e.active_undead())
						if not e.validate(a):
							push_error("Invalid simulation action "+str(a))
							quit(2)
							return
						e.execute(a)
						count += 1
					var result := {"seed":seed_base+sample,"policy":"serious" if careful else "casual","node":c.stage,"allies":allies,"enemy_setup":c.current_encounter().enemies,"winner":e.winner,"rounds":e.round_number,"actions":count,"ms":Time.get_ticks_msec()-start,"survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead").size(),"enemy_survivors":e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human").size(),"resources":uses.duplicate(),"roster":c.roster.map(func(m): return m.type)}
					report.append(result)
					print(JSON.stringify(result))
					if not exporting:
						var file = FileAccess.open("res://tests/reports/route_three_%d_%s.json" % [seed_base,"serious" if careful else "casual"],FileAccess.WRITE)
						file.store_string(JSON.stringify(report,"  "))
						file.close()
					if e.winner != "undead": break
					assert(c.resolve(e) and c.confirm_rewards())
				else:
					push_error("Unexpected state "+c.state)
					quit(3)
					return
	quit()

func unit_value(d: Dictionary) -> float:
	return float(d.hp)+float(d.damage)*2+float({"SCREAM":15,"DETONATE":6,"REND":15,"CHOP":15,"SHOOT":10,"CARVE":6,"CORROSION":10}.get(d.normal,0))

func prepare(c):
	if c.elite_sacrifice_progress >= 5:
		for kind in ["revenant","lucas","kane"]:
			if c.claim_ready_elite(kind):
				uses.summons += 1
				break
	var members: Array = c.roster.filter(func(m): return c.formation_row(m) == 0)
	members.sort_custom(func(a,b): return unit_value(c.definitions[a.type]) > unit_value(c.definitions[b.type]))
	if members.size() >= 8 and c.elite_sacrifice_progress >= 2 and not c.roster.any(func(m): return m.type == "revenant"):
		var needed: int = 5-c.elite_sacrifice_progress
		if c.sacrifice_batch_for_elite(members.slice(members.size()-needed).map(func(m): return m.id)):
			uses.summons += 1
			members = members.filter(func(m): return not c.trait_member(m.id).is_empty())
	# Spend only genuine surplus reserves; do not conjure free resources for tests.
	while members.size() > 9:
		var donor: Dictionary = members.pop_back()
		if c.resurrection_limit == 0 and c.resurrection_upgrade_cost() == 1:
			if c.upgrade_resurrection([donor.id]): uses.charges += 1
		else:
			var recipients: Array = [c.trait_member("pale_lady")]+members
			for recipient in recipients:
				if recipient.get("sacrifice_traits",[]).size() < c.Traits.capacity(recipient) and c.attribute(donor.id,recipient.id):
					uses.traits += 1
					break
	c.formation.clear()
	for m in c.roster: c.formation[m.id] = -1
	c.formation.pale_lady = 5
	var slots := [4,6,3,7,2,8,1,9,0]
	for i in mini(9,members.size()): c.formation[members[i].id] = slots[i]
	var elites: Array = c.roster.filter(func(m): return c.formation_row(m) == 1 and m.id != "pale_lady")
	for i in mini(2,elites.size()): c.formation[elites[i].id] = 6+i
	if not c.reserve_members().is_empty(): uses.reserve_changes += 1

func player_action(e, id: String) -> Dictionary:
	var actor: Dictionary = e.unit(id)
	var end := {"actor":id,"kind":"END_UNDEAD"}
	if not e.can_act(actor): return end
	var legal: Array = e.actions(id,false)
	var enemies: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.team == "human")
	if careful:
		var corpses: Array = e.resurrection_targets()
		if not corpses.is_empty():
			corpses.sort_custom(func(a,b): return int(a.hp) > int(b.hp))
			uses.resurrections += 1
			return {"kind":"RESURRECT","target":corpses[0].id}
	if actor.type != "pale_lady":
		if actor.type == "revenant": return guard_action(e,id)
		var best := end
		var score := 0.0
		for a in legal:
			if a.kind.begins_with("END") or a.kind == "WAIT": continue
			var sim = Planner.fork(e)
			sim.execute(a)
			var value := 0.0
			for u in e.units:
				if u.corpse: continue
				var after: Dictionary = sim.unit(u.id)
				value += float(int(u.hp)-int(after.hp)) * (1 if u.team == "human" else -1)
			if value > score:
				score = value
				best = a
		return best
	if issued_round != e.round_number and not enemies.is_empty():
		enemies.sort_custom(func(a,b): return Hollow.distance(Rules.cell(actor.position),Rules.cell(a.position)) < Hollow.distance(Rules.cell(actor.position),Rules.cell(b.position)))
		var order := {"actor":id,"kind":"ORDER_ATTACK","cell":enemies[0].position}
		if careful and e.round_number <= 2: order = {"actor":id,"kind":"ORDER_DEFEND","cell":[6,7]}
		if e.validate(order):
			issued_round = e.round_number
			return order
	if not careful:
		for a in legal:
			if a.kind == "BLESSING" and e.unit(a.target).get("blessing",0) == 0: return a
		return end
	# Use the current support policy, with safer following and blessing priorities.
	return support_action(e,id)

func export_boss_fixture(c, run_seed: int):
	assert(run_seed in [1201,1202])
	var setup: Dictionary = c.battle.setup.duplicate(true)
	setup.name = "戈尔围猎 · 通关阵容%s（路线种子%d）" % ["一" if run_seed == 1201 else "二",run_seed]
	setup.source_run_seed = run_seed
	for entry in setup.units:
		var u: Dictionary = c.battle.unit(entry.id)
		entry.hp = int(u.hp)
		entry.max_hp = int(u.max_hp)
	# Loading the exported test must reproduce actual battle stats, not just types.
	var restored = Rules.new(-1,true,1,setup)
	assert(restored.units == c.battle.units)
	var file = FileAccess.open("res://data/level_%02d.json" % (7 if run_seed == 1201 else 8),FileAccess.WRITE)
	file.store_string(JSON.stringify(setup,"  ")+"\n")
	file.close()
	print("EXPORTED boss fixture ",run_seed," units=",setup.units.size()," charge=",setup.resurrection_limit)
