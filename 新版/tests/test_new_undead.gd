extends "res://tests/test_encirclement_actions.gd"
const Campaign = preload("res://scripts/Campaign.gd")
const HollowAI = preload("res://scripts/HollowPolicy.gd")
func make(kind: String):
	var e := fixture([entry("actor",kind,"undead",[3,4]),entry("target","brute","human",[4,4],"bandit"),entry("reserve","brute","human",[9,7],"bandit")])
	e.unit("target").hp = 15
	e.unit("target").max_hp = 15
	e.undead_order = ["actor"]
	return e
func run():
	var e = make("hollow_maggot")
	e.unit("actor").hp = 1
	e.unit("actor").blessing = 2
	attack(e,"actor","SCRATCH","target")
	assert(e.unit("actor").hp == 4 and e.unit("actor").ap == 1)
	assert(e.unit("target").hp == 12 and e.unit("target").wounds == 3)
	assert(e.unit("actor").growth_hits == 1)
	e.finish_unit(e.unit("target"))
	assert(e.unit("actor").growth_hits == 1)
	# 零伤害的合法进攻计数，直接选中友军或尸体的非法动作不计。
	for victim_kind in ["corpse","friend","zero"]:
		e = make("hollow_maggot")
		if victim_kind == "corpse": e.unit("target").corpse = true
		if victim_kind == "friend": e.unit("target").team = "undead"
		if victim_kind == "zero": e.unit("actor").bruises = 1
		e.execute({"actor":"actor","kind":"SCRATCH","target":"target"})
		assert(e.unit("actor").get("growth_hits",0) == (1 if victim_kind == "zero" else 0))
		e.execute({"actor":"actor","kind":"SCRATCH","target":"target"})
		assert(e.unit("actor").get("growth_hits",0) == (1 if victim_kind == "zero" else 0)) # 剩余1AP，第二次攻击无效。
	e = make("hollow_bloodkin")
	attack(e,"actor","SCRATCH","target")
	assert(e.unit("target").wounds == 3)
	e = make("hollow_zombie")
	attack(e,"actor","SCRATCH","target")
	assert(e.unit("actor").max_hp == 15 and e.unit("actor").ap == 1 and e.unit("target").wounds == 0)
	e = make("hollow_skeleton")
	attack(e,"actor","SCRATCH","target")
	assert(e.unit("target").position == [4,4] and e.unit("target").rooted)
	assert(e.unit("actor").max_hp == 8 and e.unit("actor").ap == 2)
	e = make("hollow_skeleton_bow")
	e.unit("target").position = [8,4]
	attack(e,"actor","SHOOT","target")
	assert(e.unit("target").hp == 13 and e.unit("actor").ap == 2)
	e = make("hollow_skeleton_spear")
	attack(e,"actor","SCRATCH","target")
	assert(e.unit("target").position == [5,4] and e.unit("target").hp == 12 and e.unit("actor").ap == 2)
	e = make("hollow_skeleton_sword")
	attack(e,"actor","SLASH","target")
	assert(e.unit("actor").max_hp == 12 and e.unit("actor").ap == 2 and e.unit("actor").speed == 4)
	assert(e.unit("target").hp == 12 and e.unit("target").position == [4,4])
	e = fixture([entry("archer","ambusher","human",[1,4],"bandit"),entry("sword","hollow_skeleton_sword","undead",[4,4]),entry("brute","brute","human",[5,4],"bandit")],"human")
	e.human_order = ["archer","brute"]
	attack(e,"archer","SHOOT","sword")
	assert(e.unit("sword").hp == 11)
	e.execute({"kind":"END_UNIT","actor":"archer"})
	attack(e,"brute","CRUSH_ADVANCE","sword")
	assert(e.unit("sword").hp == 7)
	e.unit("sword").wounds = 1
	e.finish_unit(e.unit("sword"))
	assert(e.unit("sword").hp == 6 and e.unit("sword").wounds == 0)
	for kind in ["hollow_skeleton","hollow_skeleton_bow","hollow_skeleton_spear","hollow_skeleton_sword"]:
		assert(Campaign.Traits.hp_bonus([Campaign.Traits.source(kind)]) == 1)
	e = make("hollow_wraith")
	var friend: Dictionary = e.unit("target").duplicate(true)
	friend.id = "friend"
	friend.team = "undead"
	friend.position = [3,3]
	e.units.append(friend)
	var remains: Dictionary = friend.duplicate(true)
	remains.id = "remains"
	remains.corpse = true
	remains.team = "neutral"
	remains.position = [2,4]
	e.units.append(remains)
	assert(HollowAI.area_action(e,e.unit("actor")).kind == "SCREAM")
	e.execute({"actor":"actor","kind":"SCREAM"})
	assert(e.unit("target").hp == 14 and e.unit("target").morale == 7)
	assert(friend.hp == 15 and friend.morale == 10 and remains.hp == 15)
	e = make("hollow_skull")
	e.unit("actor").sacrifice_traits = ["skull","abomination"]
	e.execute({"actor":"actor","kind":"DETONATE"})
	assert(not e.unit("actor").alive and e.unit("actor_corpse").is_empty())
	assert(e.unit("target").hp == 8 and e.unit("target").wounds == 0)
	assert(e.unit("target").morale == 3) # 自爆受伤1＋额外士气5＋死亡献祭受伤1。
	assert(e.units.filter(func(u): return u.corpse).is_empty())
	e = make("hollow_abomination")
	e.die(e.unit("actor"))
	assert(e.unit("actor_corpse").is_empty() and e.unit("actor_extra_corpse_0").alive)
	e = make("hollow_skull")
	e.unit("target").corpse = true
	assert(HollowAI.area_action(e,e.unit("actor")).is_empty())
	e = make("hollow_rotfly")
	e.unit("target").position = [6,4]
	attack(e,"actor","SHOOT","target")
	assert(e.unit("target").hp == 13 and e.unit("target").wounds == 2)
	assert(e.unit("actor").growth_hits == 1)
	for victim_kind in ["corpse","friend","zero"]:
		e = make("hollow_rotfly")
		if victim_kind == "corpse": e.unit("target").corpse = true
		if victim_kind == "friend": e.unit("target").team = "undead"
		if victim_kind == "zero": e.unit("actor").bruises = 2
		e.execute({"actor":"actor","kind":"SHOOT","target":"target"})
		assert(e.unit("actor").get("growth_hits",0) == (1 if victim_kind == "zero" else 0))
		e.execute({"actor":"actor","kind":"SHOOT","target":"target"})
		assert(e.unit("actor").get("growth_hits",0) == (1 if victim_kind == "zero" else 0)) # 剩余2AP，非法攻击不计数。
	e = make("hollow_flydemon")
	e.unit("actor").hp = 1
	e.unit("target").position = [4,5]
	e.unit("reserve").position = [5,4]
	var outside_hp: int = e.unit("reserve").hp
	e.execute({"actor":"actor","kind":"PLAGUE"})
	assert(e.unit("target").hp == 13 and e.unit("target").wounds == 2 and e.unit("actor").hp == 3)
	assert(e.unit("reserve").hp == outside_hp and e.unit("reserve").wounds == 0)
	var c := Campaign.new(2)
	c.start_new(22)
	assert(c.last_stage == 10 and c.node().offers.size() == 2)
	for key in c.nodes:
		if c.nodes[key].kind == "choice":
			for offer in c.nodes[key].offers:
				var n := 0
				for value in offer.values(): n += int(value)
				assert(n == 2)
	c.grant_followers({"maggot":1})
	var m: Dictionary = c.roster[-1]
	m.growth_hits = 4
	m.sacrifice_traits = ["zombie"]
	m.max_hp = 9
	assert(c.choose_followers(0))
	c.advance()
	e = c.battle
	e.unit(m.id).growth_hits = 5
	assert(m.type == "hollow_maggot")
	for u in e.units.duplicate():
		if u.team == "human": e.die(u)
	var member_count: int = c.roster.size()
	assert(c.resolve(e))
	assert(c.roster.size() == member_count)
	assert(m.type == "hollow_rotfly" and m.growth_hits == 0 and m.max_hp == 16 and m.sacrifice_traits == ["zombie"])
	assert(c.last_evolutions.size() == 1)
	assert(c.confirm_rewards())
	c.advance()
	assert(c.choose_followers(0))
	c.advance()
	assert(c.battle.unit(m.id).growth_hits == 0)
	c.battle.unit(m.id).growth_hits = 10
	for u in c.battle.units.duplicate():
		if u.team == "human": c.battle.die(u)
	assert(c.resolve(c.battle))
	assert(m.type == "hollow_flydemon" and m.max_hp == 21 and m.growth_hits == 0)
	e = make("hollow_maggot")
	e.unit("actor").sacrifice_traits = ["rotfly"]
	e.unit("actor").hp = 1
	e.begin_phase("undead")
	assert(e.unit("actor").hp == 2)
	e = make("hollow_skeleton_spear")
	e.obstacles.append([5,4])
	attack(e,"actor","SCRATCH","target")
	assert(not e.unit("target").stunned and e.unit("target").position == [4,4] and e.unit("target").hp == 11)
	e = make("hollow_skull")
	e.unit("target").corpse = true
	e.unit("target").hp = 10
	e.execute({"actor":"actor","kind":"DETONATE"})
	assert(e.unit("target").hp == 5 and e.unit("target").wounds == 0)
	assert(Campaign.DEPLOYMENT_LIMITS == [9,3])
	print("New undead, scaled effects, death chains, evolution and route rewards passed")
	quit()
