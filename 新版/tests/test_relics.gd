extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const StartingBattle = preload("res://tests/fixtures/StartingBattle.gd")
const Rules = preload("res://scripts/Rules.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func _initialize():
	var first = Rules.new(42,true,1,{"width":10,"height":10,"obstacles":[],"relics":["jade_blood","corpse_stone"],"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[1,1],"hp":5,"max_hp":10},
		{"id":"enemy","type":"scavenger","team":"human","position":[8,8]},
		{"id":"body","type":"hollow_zombie","team":"neutral","position":[2,2],"corpse":true,"hp":4}
	]})
	assert(first.unit("lady").hp == 6 and first.relic_round == 1)
	assert(not first.unit("body").alive)
	assert(first.units.any(func(u): return u.alive and not u.corpse and u.get("temporary",false)))
	var c = Campaign.new()
	c.start_new(42)
	c.choose_followers(0)
	c.relics = ["jade_blood","corpse_stone","soul_talisman"]
	var e = StartingBattle.next_battle(c)
	assert(e.relic_round == 1 and e.relics.size() == 3)
	e.unit("pale_lady").hp = 2
	e.trigger_relics()
	assert(e.unit("pale_lady").hp == 2) # Once per faction turn, not per unit.
	var enemy: Dictionary = e.unit(e.human_order[0])
	e.die(enemy)
	e.hollow_command = {"actor":"pale_lady","kind":"ORDER_ATTACK","cell":[13,5],"origin":[3,5]}
	e.round_number = 2
	e.begin_phase("undead")
	assert(e.unit("pale_lady").hp == 3)
	var summons: Array = e.units.filter(func(u): return u.alive and not u.corpse and u.get("temporary",false))
	assert(summons.size() == 1 and summons[0].hp == 10 and summons[0].ap == 6 and summons[0].autonomous)
	assert(not e.unit(enemy.id+"_corpse").alive)
	assert(summons[0].id in e.undead_order and summons[0].id in e.undead_base_order)
	var cloned = Planner.restore(e.observation())
	assert(cloned.relic_round == 2 and cloned.relics == e.relics)
	e.undead_index = e.undead_order.find(summons[0].id)
	assert(e.validate(Hollow.choose_action(e)))
	var permanent_count: int = c.roster.size()
	for u in e.units.duplicate():
		if u.team == "human" and u.alive and not u.corpse: e.die(u)
	assert(c.resolve(e))
	assert(c.last_reward.zombie == 1)
	assert(c.roster.size() == permanent_count+1) # Talisman only; the fixture has no encounter reward.
	assert(c.trait_member(summons[0].id).is_empty())
	assert(not c.resolve(e))

	# Summoning is not capped at the nine deployment slots.
	c.start_new(43)
	c.choose_followers(0)
	c.grant_followers({"zombie":10})
	c.relics = ["corpse_stone"]
	e = StartingBattle.next_battle(c)
	assert(e.units.filter(func(u): return u.team == "undead" and u.autonomous).size() == 9)
	e.die(e.unit(e.human_order[0]))
	e.round_number = 2
	e.begin_phase("undead")
	assert(e.units.filter(func(u): return u.team == "undead" and u.autonomous and u.alive and not u.corpse).size() == 10)
	e.round_number = 3
	e.begin_phase("undead")
	assert(e.units.filter(func(u): return u.alive and not u.corpse and u.get("temporary",false)).size() == 1)
	# Full inventory requires a discard; no reroll, duplication or second payment.
	c.stage = 5
	c.state = "relic"
	c.relics = c.relic_definitions.keys()
	var ids: Array = c.roster.filter(func(m): return m.type != "pale_lady").slice(0,3).map(func(m): return m.id)
	assert(c.sacrifice_for_relic(ids) and c.pending_relic != "")
	assert(not c.sacrifice_for_relic(ids) and not c.choose_followers(0))
	assert(c.accept_relic("incoming") and c.relics.size() == 3 and c.state == "camp")
	print("Relics: first round, healing, temporary summons, uncapped deployment, snapshot and reward uniqueness passed")
	quit()
