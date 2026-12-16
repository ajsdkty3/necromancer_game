extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")

func fixture(kind := "hollow_ghoul"):
	var e = Rules.new(42,true,1,{"width":10,"height":10,"obstacles":[],"units":[
		{"id":"actor","type":kind,"team":"undead","autonomous":true,"position":[3,3]},
		{"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
		{"id":"a","type":"hollow_zombie","team":"undead","autonomous":true,"position":[4,2]},
		{"id":"b","type":"hollow_zombie","team":"undead","autonomous":true,"position":[4,4]},
		{"id":"enemy","type":"butcher","team":"human","faction":"bandit","position":[4,3]},
		{"id":"food","type":"scavenger","team":"human","faction":"bandit","position":[3,2]},
	]})
	e.undead_order = ["actor","lady","a","b"]
	return e

func _initialize():
	for kind in ["hollow_ghoul","hollow_zombie"]:
		for encircled in [false,true]:
			var e = fixture(kind)
			if not encircled: e.unit("b").position = [7,7]
			var damage: int = 3 + (1 if encircled else 0)
			e.execute({"actor":"actor","kind":"REND" if kind == "hollow_ghoul" else "SCRATCH","target":"enemy"})
			assert(e.unit("enemy").hp == 15-damage)
			assert(e.unit("actor").ap == (2 if kind == "hollow_ghoul" else 1))
	for order in [{},{"kind":"ORDER_ATTACK","cell":[9,9]},{"kind":"ORDER_DEFEND","cell":[9,9]},{"kind":"SCATTER"}]:
		var e = fixture()
		e.die(e.unit("food"))
		e.unit("food_corpse").hp = 7
		e.unit("actor").hp = 1
		e.hollow_command = order
		var action: Dictionary = Hollow.choose_action(e)
		assert(action.kind == "DEVOUR" and e.validate(action))
		e.execute(action)
		assert(e.unit("actor").hp == 8 and e.unit("actor").max_hp == 8)
		assert(e.unit("actor").ap == 2 and not e.unit("food_corpse").alive)
		assert(Hollow.adjacent_devour(e,e.unit("actor")).is_empty())
	for survives in [true,false]:
		var campaign = preload("res://scripts/Campaign.gd").new()
		campaign.state = "camp"
		campaign.stage = 4
		campaign.roster = [{"id":"actor","type":"hollow_ghoul","hp":9,"max_hp":9,"sacrifice_traits":["zombie"]},{"id":"lady","type":"pale_lady","hp":10,"max_hp":10}]
		var e = campaign.launch()
		e.undead_order = ["actor","lady"]
		e.undead_index = 0
		var victim: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
		e.die(victim)
		var corpse: Dictionary = e.unit(victim.id+"_corpse")
		corpse.position = [6,5]
		e.unit("actor").position = [5,5]
		e.unit("actor").hp = 2
		corpse.hp = 3
		e.execute({"actor":"actor","kind":"DEVOUR","target":corpse.id})
		assert(e.unit("actor").max_hp == 9 and e.unit("actor").hp == 5)
		assert(not corpse.alive)
		if not survives: e.die(e.unit("actor"))
		for u in e.units.duplicate():
			if u.team == "human" and not u.corpse and u.alive: e.die(u)
		assert(campaign.resolve(e))
		assert(campaign.trait_member("actor").max_hp == 9)
		assert(campaign.trait_member("actor").hp == 9)
		assert(campaign.confirm_rewards())
		var next = preload("res://tests/fixtures/StartingBattle.gd").next_battle(campaign)
		assert(next.unit("actor").max_hp == 9 and next.unit("actor").hp == 9)
		assert(not next.unit("actor").has("devour_growth"))
	print("Ghoul priority, damage and fixed-cap corpse healing passed")
	quit()
