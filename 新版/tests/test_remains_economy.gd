extends SceneTree
const Route = preload("res://scripts/RouteThree.gd")
const Rules = preload("res://scripts/Rules.gd")

func _initialize():
	call_deferred("run")

func run():
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign(3)
	scene.flow.buttons.choose_3.pressed.emit()
	var c = scene.campaign
	assert(c.skeleton_summons == 0 and c.corpse_remains == 0)
	assert(c.part_capacity(c.trait_member("pale_lady")) == 0)
	c.corpse_remains = 200
	assert(c.recruit_with_remains() and c.corpse_remains == 195)
	assert(c.roster.back().type.trim_prefix("hollow_") in Route.SYSTEM_POOLS[3])
	c.grant_followers({"zombie":14})
	var donors: Array = c.roster.filter(func(u): return u.type == "hollow_zombie").map(func(u): return u.id)
	assert(c.sacrifice_batch_for_elite(donors.slice(0,9)))
	assert(c.elite_sacrifice_progress == 9 and not c.roster.any(func(u): return u.type == "revenant"))
	assert(c.sacrifice_batch_for_elite([donors[9]]))
	var elite: Dictionary = c.roster.back()
	assert(elite.type == "revenant" and c.elite_sacrifice_progress == 0)
	assert(c.part_capacity(elite) == 3)
	var servant: Dictionary = c.roster[1]
	assert(c.part_capacity(servant) == 2)
	var total: int = c.formation_positions().size()
	assert(total == 7 and c.formation_slots().all(func(row): return row.size() == 8))
	assert(c.move_formation_member(servant.id,1,0))
	assert(c.formation_positions()[servant.id][0] == c.ALLY_REAR_COLUMN)
	assert(c.formation_positions().size() == total)
	assert(not c.bench_member("pale_lady"))
	scene.show_team(elite.id)
	assert(scene.flow.buttons.has("upgrade_hp") and scene.flow.buttons.has("upgrade_damage") and scene.flow.buttons.has("upgrade_ap"))
	var hp: int = elite.max_hp
	for i in 3:
		assert(c.upgrade_with_remains(elite.id,"hp"))
		assert(c.upgrade_with_remains(elite.id,"damage"))
	assert(not c.upgrade_with_remains(elite.id,"hp"))
	assert(elite.max_hp == hp+15 and elite.damage_bonus == 3)
	for i in 2: assert(c.upgrade_with_remains(elite.id,"ap"))
	assert(not c.upgrade_with_remains(elite.id,"ap") and not c.upgrade_with_remains("pale_lady","ap"))
	var hero_before: Dictionary = c.trait_member("pale_lady").duplicate(true)
	var remains_before: int = c.corpse_remains
	for kind in ["hp","damage","ap"]:
		assert(c.upgrade_cost("pale_lady",kind) == 0)
		assert(not c.upgrade_with_remains("pale_lady",kind))
	assert(c.trait_member("pale_lady") == hero_before and c.corpse_remains == remains_before)
	scene.show_team_member("pale_lady")
	for kind in ["hp","damage","ap"]:
		assert(not scene.flow.buttons.has("upgrade_"+kind))
	assert(scene.flow.buttons.has("buy_summon_charge"))
	scene.flow.buttons.buy_summon_charge.pressed.emit()
	assert(c.skeleton_summons == 1 and c.corpse_remains == remains_before-3)
	c.unequipped_parts.append("zombie")
	assert(not c.change_part("pale_lady",0,0))
	assert(c.change_part(elite.id,2,0) and elite.max_hp == hp+16)
	assert(c.change_part(elite.id,2) and elite.max_hp == hp+15 and c.unequipped_parts == ["zombie"])
	assert(c.change_part(elite.id,2,0))
	if not c.formation_positions().has(elite.id):
		var front: Array = c.formation_slots()[0]
		var swap_id: String = front.filter(func(id): return id != "" and id != "pale_lady")[0]
		assert(c.move_formation_member(elite.id,0,front.find(swap_id)))
	assert(c.buy_skeleton_summon())
	assert(c.choose_location(1))
	var e = c.battle
	var hero: Dictionary = e.unit("pale_lady")
	assert(hero.hp == 10 and e.unit_definition(hero).damage == 2 and hero.skeleton_summons_left == 2)
	assert(e.unit(elite.id).max_ap == 8)
	assert(e.units.filter(func(u): return u.team == "undead").all(func(u): return not u.autonomous))
	assert(not e.validate({"kind":"RESURRECT","target":"missing"}) and not e.can_command(hero,"ORDER_ATTACK"))
	while e.phase == "human": e.execute({"kind":"END_UNIT","actor":e.human_order[e.human_index]})
	var spells: Array = e.actions(hero.id,false).filter(func(a): return a.kind == "SUMMON_SKELETON")
	assert(not spells.is_empty())
	e.execute(spells[0])
	assert(hero.skeleton_summons_left == 1)
	assert(e.units.any(func(u): return u.get("temporary",false) and u.autonomous))
	e = c.retry()
	assert(c.skeleton_summons == 1 and e.unit("pale_lady").skeleton_summons_left == 1)
	while e.phase == "human": e.execute({"kind":"END_UNIT","actor":e.human_order[e.human_index]})
	e.execute(e.actions("pale_lady",false).filter(func(a): return a.kind == "SUMMON_SKELETON")[0])
	for u in e.units.duplicate():
		if u.team == "human": e.die(u)
	assert(c.resolve(e) and c.skeleton_summons == 0)
	c.state = "shop"
	c.nodes[str(c.stage)] = {"goods":["dog","butcher","brute"]}
	c.corpse_remains = 30
	for kind in ["dog","butcher","brute"]:
		assert(c.buy(kind) and not c.buy(kind))
	assert(c.corpse_remains == 0)
	print("CORPSE ECONOMY, PARTS, FORMATION AND PERSISTENT SUMMONS OK")
	quit()
