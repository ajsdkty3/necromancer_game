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
		if enemy.alive and enemy.team == "human": e.hit(e.unit("pale_knight"),enemy,100,"测试")

func forced(pool: Dictionary, encounter: Dictionary):
	var c = Campaign.new()
	c.start_new(42)
	c.stage = int(pool.from)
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
			var expected_souls := 0
			for archetype in encounter.enemies:
				check(sample.battle.units.filter(func(u): return u.team == "human" and u.type == archetype).size() == int(encounter.enemies[archetype]),"exact enemy count")
				expected_souls += int(encounter.enemies[archetype])*int(sample.economy[archetype].soul_drop)
			win(sample.battle)
			check(sample.resolve(sample.battle) and sample.harvest_amount() == expected_souls,"enemy death harvest")
			check(sample.souls == expected_souls,"base souls automatically awarded")
			check(not sample.resolve(sample.battle) and sample.souls == expected_souls,"no repeated settlement")
			check(sample.choose_reward("harvest") and sample.souls == expected_souls*2,"skip revival doubles battle souls")
			check(not sample.choose_reward("harvest") and sample.souls == expected_souls*2,"no repeated bonus")
			check(not sample.choose_reward("raise_0"),"exclusive rewards")
			for i in encounter.revivals.size():
				sample = forced(pool,encounter)
				win(sample.battle)
				sample.resolve(sample.battle)
				check(sample.choose_reward("raise_%d" % i),"revival choice")
				var expected_count := 1
				for archetype in encounter.revivals[i]:
					expected_count += int(encounter.revivals[i][archetype])
					check(sample.roster.filter(func(u): return u.type == "hollow_"+archetype).size() == int(encounter.revivals[i][archetype]),"exact revival count")
				check(sample.roster.size() == expected_count and sample.souls == expected_souls,"revival keeps base souls")
				check(not sample.choose_reward("harvest"),"no double reward")
				var ids: Dictionary = {}
				for member in sample.roster:
					check(not ids.has(member.id),"unique revived IDs")
					ids[member.id] = true
				var next = sample.advance()
				for member in sample.roster.slice(1):
					var u: Dictionary = next.unit(member.id)
					check(u.autonomous and not next.uses_domination(u) and u.ap == sample.definitions[member.type].ap,"hollow control and AP")
	check(total_configs == 17,"all pools tested")
	# Ten-node progression, deterministic seeded encounters and stable retry.
	for seed_value in [1,42,77]:
		c = Campaign.new()
		var same = Campaign.new()
		c.start_new(seed_value)
		same.start_new(seed_value)
		for node in range(1,11):
			check(c.pool_for(node).any(func(x): return x.id == c.current_encounter().id),"correct stage pool")
			check(c.current_encounter() == same.current_encounter(),"seed reproducibility")
			var setup: Dictionary = c.battle.setup.duplicate(true)
			var order: Array = c.battle.human_order.duplicate()
			c.battle.unit("pale_knight").hp = 1
			c.retry()
			check(c.battle.setup == setup and c.battle.human_order == order,"retry no reroll")
			check(c.battle.unit("pale_knight").hp == 25 and c.battle.domination == 20 and c.battle.cap == 20,"full health and resources")
			for run in [c,same]:
				win(run.battle)
				run.resolve(run.battle)
				run.choose_reward("raise_0")
				if node < 10: check(run.advance() != null,"advance node")
				else: check(run.advance() == null and run.completed == 10,"route finished")
	# No duplicated corpse drops; recruitment prices and actual full-strength units.
	c = forced(c.encounter_pools[0],c.encounter_pools[0].encounters[0])
	var e = c.battle
	e.hit(e.unit("pale_knight"),e.unit("scavenger_0"),100,"test")
	e.hit(e.unit("pale_knight"),e.unit("scavenger_0_corpse"),100,"test")
	check(c.harvest_amount() == 1 and c.souls == 0,"corpse no double drop; no instant souls")
	win(e)
	c.resolve(e)
	c.choose_reward("raise_0")
	for archetype in c.economy:
		var d: Dictionary = c.definitions[archetype]
		var id: String = "bind_"+archetype
		c.roster.append({"id":id,"type":"hollow_"+archetype,"hp":1,"max_hp":1})
		var cost := int(c.economy[archetype].bind_cost)
		c.souls = cost-1
		check(not c.bind(id),"insufficient souls")
		c.souls = cost
		check(c.bind(id) and c.souls == 0 and not c.bind(id),"recruit exactly once")
		var member: Dictionary = c.roster[-1]
		check(member.type == "bound_"+archetype and member.hp == d.hp and c.definitions[member.type].damage == d.damage,"full strength binding")
	# More than nine members deploy without overlap; deaths persist across stages.
	var next = c.advance()
	var positions: Dictionary = {}
	for u in next.units:
		check(next.inside(Campaign.Rules.cell(u.position)) and not positions.has(str(u.position)),"valid nonoverlapping deployment")
		positions[str(u.position)] = true
	var lost: String = c.roster[-1].id
	next.die(next.unit(lost))
	win(next)
	c.resolve(next)
	check(c.roster.all(func(u): return u.id != lost),"permanent death")
	# Real menus share the selected encounter's rewards.
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	check(scene.flow.buttons.has("start"),"main menu")
	scene.start_campaign()
	check(scene.level == 101 and not scene.flow.visible,"start first node")
	win(scene.engine)
	scene.campaign.resolve(scene.engine)
	scene.show_rewards()
	var credited: int = scene.campaign.souls
	scene.show_rewards()
	check(scene.campaign.souls == credited,"reopening rewards never credits again")
	check(scene.flow.buttons.has("harvest") and scene.flow.buttons.has("raise_0"),"reward options")
	scene.flow.buttons.raise_0.pressed.emit()
	check(scene.campaign.state == "camp" and scene.flow.buttons.has("manage"),"camp after reward")
	scene.show_team(scene.campaign.roster[1].id)
	check(not scene.flow.buttons.bind.disabled,"automatic souls can fund immediate binding")
	scene.campaign.souls = 5
	scene.show_team(scene.campaign.roster[1].id)
	scene.flow.buttons.bind.pressed.emit()
	check(scene.campaign.souls == 0,"binding UI")
	await process_frame
	scene.queue_free()
	await process_frame
	print("Campaign pools: ",failures," failures; 17 encounters, 10 nodes, rewards, binding, deployment and menus")
	quit(1 if failures else 0)
