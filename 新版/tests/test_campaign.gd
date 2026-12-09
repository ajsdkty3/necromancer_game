extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)

func win(e):
	for enemy in e.units.duplicate():
		if enemy.alive and enemy.team == "human": e.hit(e.unit("pale_lady"),enemy,100,"测试")

func forced(pool: Dictionary, encounter: Dictionary):
	var c = Campaign.new()
	c.start_new(42)
	c.stage = int(pool.from)
	if c.stage in Campaign.CEMETERY_STAGES: c.stage += 1
	c.encounters[c.stage] = encounter.duplicate(true)
	c.state = "camp"
	c.launch()
	return c

func _initialize(): call_deferred("run")
func run():
	var c = Campaign.new()
	check(c.encounter_pools.map(func(p): return p.encounters.size()) == [3,5,6,3],"17 encounter configurations")
	var total_configs := 0
	for pool in c.encounter_pools:
		for encounter in pool.encounters:
			total_configs += 1
			var sample = forced(pool,encounter)
			for archetype in encounter.enemies:
				check(sample.battle.units.filter(func(u): return u.team == "human" and u.type == archetype).size() == int(encounter.enemies[archetype]),"exact enemy count")
			win(sample.battle)
			check(sample.resolve(sample.battle),"victory settlement")
			var expected_count := 4
			check(sample.roster.size() == expected_count,"victory preserves the surviving roster")
			check(not sample.resolve(sample.battle) and sample.roster.size() == expected_count,"no repeated settlement")
			check(sample.confirm_rewards() and not sample.confirm_rewards(),"acknowledge once")
			var ids: Dictionary = {}
			for member in sample.roster:
				check(not ids.has(member.id),"unique follower IDs")
				ids[member.id] = true
			var next = sample.advance()
			if sample.state == "cemetery": next = sample.advance()
			if sample.stage == Campaign.LAST_STAGE and next == null: continue
			for member in sample.roster.filter(func(m): return m.type.begins_with("hollow_")):
				var u: Dictionary = next.unit(member.id)
				check(u.autonomous and u.ap == sample.definitions[member.type].ap,"hollow control and AP")
	check(total_configs == 17,"all pools tested")
	# Ten-node progression, deterministic seeded encounters and stable retry.
	for seed_value in [1,42,77]:
		c = Campaign.new()
		var same = Campaign.new()
		c.start_new(seed_value)
		same.start_new(seed_value)
		for node in range(1,11):
			if node in Campaign.CEMETERY_STAGES:
				for run in [c,same]:
					check(run.state == "cemetery" and run.battle == null and run.current_encounter().is_empty(),"cemetery has no battle or reward")
					check(run.advance() != null,"cemetery continues to next battle")
				continue
			check(c.pool_for(node).any(func(x): return x.id == c.current_encounter().id),"correct stage pool")
			check(c.current_encounter() == same.current_encounter(),"seed reproducibility")
			var setup: Dictionary = c.battle.setup.duplicate(true)
			var order: Array = c.battle.human_order.duplicate()
			c.battle.unit("pale_lady").hp = 1
			c.retry()
			check(c.battle.setup == setup and c.battle.human_order == order,"retry no reroll")
			check(c.battle.unit("pale_lady").hp == 20 and c.battle.unit("pale_lady").ap == 6,"full health and resources")
			for run in [c,same]:
				win(run.battle)
				run.resolve(run.battle)
				run.confirm_rewards()
				if node < 10: check(run.advance() != null or run.state == "cemetery","advance node")
				else: check(run.advance() == null and run.completed == 10,"route finished")
	# Corpses, large teams and persistent followers.
	c = forced(c.encounter_pools[0],c.encounter_pools[0].encounters[0])
	var e = c.battle
	e.hit(e.unit("pale_lady"),e.unit("scavenger_0"),100,"test")
	e.hit(e.unit("pale_lady"),e.unit("scavenger_0_corpse"),100,"test")
	check(not e.unit("scavenger_0_corpse").alive,"destroyed corpse stays destroyed")
	win(e)
	c.resolve(e)
	c.confirm_rewards()
	c.stage = 3
	c.completed = 3
	c.state = "cemetery"
	for archetype in ["scavenger","vagrant","raider","ambusher","brute","butcher","dog","executioner","headhunter"]:
		var d: Dictionary = c.definitions[archetype]
		c.roster.append({"id":"bind_"+archetype,"type":"bound_"+archetype,"hp":d.hp,"max_hp":d.hp})
	# More than nine members deploy without overlap; deaths persist across stages.
	var next = c.advance()
	var positions: Dictionary = {}
	for u in next.units:
		check(next.inside(Campaign.Rules.cell(u.position)) and not positions.has(str(u.position)),"valid nonoverlapping deployment")
		positions[str(u.position)] = true
		if u.team == "undead":
			var x: int = u.position[0]
			check((x == 4 or x == 5) if u.autonomous else x == 3,"two automatic columns and one controllable column")
	var lost: String = c.roster[-1].id
	next.die(next.unit(lost))
	check(next.unit(lost+"_corpse").alive,"dead follower leaves a corpse")
	win(next)
	c.resolve(next)
	check(c.roster.all(func(u): return u.id != lost),"dead follower does not return")
	# Real menus share the selected encounter's rewards.
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	check(scene.flow.buttons.has("start"),"main menu")
	scene.start_campaign()
	check(scene.level == 101 and not scene.flow.visible,"start first node")
	scene.show_team()
	check(scene.flow.buttons.has("formation"),"formation is accessible before the first action")
	scene.flow.buttons.formation.pressed.emit()
	var slots: Array = scene.campaign.formation_slots()
	check(slots.size() == 2 and slots[0].size() == 16 and slots[1].size() == 16,"formation has two sixteen-slot ranks")
	check(not scene.campaign.move_formation_member("zombie_0",1,14),"servants cannot switch to the bound rank")
	scene.move_formation_slot("zombie_0",0,15)
	scene.move_formation_slot("pale_lady",1,13)
	scene.flow.buttons.formation_back.pressed.emit()
	check(scene.engine.unit("zombie_0").position == [5,15] and scene.engine.unit("pale_lady").position == [3,13],"saved slots become actual battle deployment")
	check(scene.engine.unit("zombie_0").name == "僵尸" and scene.engine.unit("pale_lady").name == "苍白夫人" and Campaign.Rules.follower_prefix(scene.engine.unit("zombie_0")) == "仆役","traits are independent of names")
	scene.flow.buttons.back.pressed.emit()
	check(scene.engine.player_turn(),"dialogue is visible during player control")
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 42
	var speakers := [
		{"id":"lady","type":"pale_lady","alive":true,"corpse":false,"team":"undead"},
		{"id":"zombie","type":"hollow_zombie","alive":true,"corpse":false,"team":"undead"},
		{"id":"scavenger_0","type":"scavenger","alive":true,"corpse":false,"team":"human"},
		{"id":"scavenger_1","type":"scavenger","alive":true,"corpse":false,"team":"human"},
		{"id":"vagrant","type":"vagrant","alive":true,"corpse":false,"team":"human"}
	]
	check(scene.OPENING_LINES.vagrant == ["神后在上，那是什么东西"],"vagrant has only the specified opening line")
	check(scene.OPENING_LINES.scavenger == ["真是见鬼了，"],"scavenger has only the specified opening line")
	var reference_rng := RandomNumberGenerator.new()
	for seed_value in 20:
		seed_rng.seed = seed_value
		reference_rng.seed = seed_value
		var lines := {}
		for speaker in speakers:
			var phrases: Array = scene.OPENING_LINES.get(speaker.type,[])
			if not phrases.is_empty() and reference_rng.randf() < 0.2:
				lines[speaker.id] = phrases[reference_rng.randi_range(0,phrases.size()-1)]
		check(scene.pick_opening_dialogue(speakers,seed_rng) == lines,"each eligible unit rolls independently at 20 percent")
	for speaker in speakers:
		var phrases: Array = scene.DEATH_LINES.get(speaker.type,[])
		for seed_value in 20:
			seed_rng.seed = seed_value
			reference_rng.seed = seed_value
			var expected := ""
			if not phrases.is_empty() and reference_rng.randf() < 0.2:
				expected = phrases[reference_rng.randi_range(0,phrases.size()-1)]
			check(scene.pick_death_line(speaker,seed_rng) == expected,"death dialogue uses an independent 20 percent roll")
	var corpse: Dictionary = speakers[2].duplicate()
	corpse.corpse = true
	check(scene.pick_death_line(corpse,seed_rng).is_empty(),"destroyed corpses do not speak")
	await process_frame
	win(scene.engine)
	scene.campaign.resolve(scene.engine)
	scene.show_rewards()
	var credited: int = scene.campaign.roster.size()
	scene.show_rewards()
	check(scene.campaign.roster.size() == credited,"reopening rewards never credits again")
	check(not scene.flow.buttons.has("harvest") and scene.flow.buttons.has("confirm_rewards"),"reward options")
	scene.flow.buttons.confirm_rewards.pressed.emit()
	check(scene.campaign.state == "camp" and scene.flow.buttons.has("manage"),"camp after reward")
	scene.show_team(scene.campaign.roster[1].id)
	check(not scene.flow.buttons.has("bind"),"no direct binding UI")
	# Recruitment is available only at cemetery nodes.
	for node in [1,2,4,5,7,8,10]:
		scene.campaign.stage = node
		scene.campaign.state = "camp"
		check(not scene.campaign.bind(scene.campaign.roster[1].id),"binding blocked in other nodes")
	# Cemetery entry, recruitment, menu return and onward battle.
	scene.campaign.state = "camp"
	scene.campaign.stage = 2
	scene.campaign.completed = 2
	scene.campaign.roster = scene.campaign.roster.slice(0,2)
	scene.campaign.roster.append({"id":"cemetery_hollow","type":"hollow_scavenger","hp":3,"max_hp":3})
	scene.advance_campaign()
	check(scene.campaign.state == "cemetery" and scene.flow.buttons.has("manage"),"cemetery screen")
	check(not scene.campaign.confirm_rewards() and scene.campaign.retry() == null,"cemetery no combat rewards or retry")
	# Sacrifice another member, then pick the offered hollow.
	scene.show_sacrifice("bind")
	scene.flow.buttons["sacrifice_"+scene.campaign.roster[1].id].pressed.emit()
	scene.flow.buttons.confirm.pressed.emit()
	check(scene.flow.buttons.has("offer_cemetery_hollow"),"cemetery offers")
	scene.flow.buttons.offer_cemetery_hollow.pressed.emit()
	check(scene.campaign.roster[-1].type == "bound_scavenger","sacrifice binding")
	check(scene.flow.buttons.ritual_bind.disabled,"binding used once")
	scene.show_main_menu()
	scene.resume_campaign()
	check(scene.campaign.state == "cemetery" and scene.flow.buttons.has("manage"),"resume cemetery")
	scene.flow.buttons.advance.pressed.emit()
	check(scene.campaign.stage == 4 and scene.campaign.state == "battle" and not scene.flow.visible,"node four battle")
	check(scene.engine.unit("cemetery_hollow").type == "bound_scavenger","recruited unit deployed")
	await process_frame
	scene.queue_free()
	await process_frame
	print("Campaign pools: ",failures," failures; 17 encounters, 10 nodes, rewards, binding, deployment and menus")
	quit(1 if failures else 0)
