extends "res://scripts/Campaign.gd"
## A run is generated once. Each path crosses exactly five combat layers.
const BOSS_ENEMIES = {"gor":1,"brute":1,"executioner":1,"headhunter":1,"ambusher":6}
const EVENT_NAMES = ["亲信祭坛","生命之泉","献祭圣所","召唤圣所","仆从祭坛","异士之墓","屠戮之墓","恐惧之墓","禁锢之墓","腐尸之墓"]
const ENEMY_POOLS = [["scavenger","vagrant","dog"],["raider","ambusher","butcher"],["brute","executioner","headhunter"]]
const GRAVES = [["ghoul","zombie","maggot"],["bloodkin"],["wraith","skull"],["skeleton"],["abomination"]]
var locations: Dictionary = {}
var visited: Dictionary = {}
var combat_depths: Array = []
var event_result := ""

func _init():
	super(2)
	route_id = 3
	route_name = "路线三 · 荒野歧途"
	last_stage = 12

func start_new(seed_value: int = -1):
	if seed_value < 0: route_rng.randomize()
	else: route_rng.seed = seed_value
	locations.clear()
	visited.clear()
	event_result = ""
	combat_depths = [2,route_rng.randi_range(3,5),route_rng.randi_range(6,8),route_rng.randi_range(9,11),12]
	nodes = {}
	encounter_pools = []
	for depth in range(1,13):
		var choices: Array = []
		for lane in 3:
			var n := {"kind":"event","title":"","depth":depth,"lane":lane}
			if depth == 1:
				n.kind = "choice"
				n.title = "荒野召集"
				n.offers = []
				while n.offers.size() < 2:
					var bundle := {}
					for count in 2:
						var kind: String = TIER_ONE[route_rng.randi_range(0,TIER_ONE.size()-1)]
						bundle[kind] = int(bundle.get(kind,0))+1
					if bundle not in n.offers: n.offers.append(bundle)
			elif depth in combat_depths:
				n.kind = "battle"
				n.title = "捕人者·戈尔" if depth == 12 else "强盗伏击"
				n.random_recruits = 2
				var counts: Array = [2,0,0] if depth == 2 else ([4,1,0] if depth <= 5 else ([5,4,0] if depth <= 8 else ([6,4,2] if depth < 12 else [0,6,3])))
				var enemies := {}
				for tier in 3:
					for count in counts[tier]:
						var kind: String = ENEMY_POOLS[tier][route_rng.randi_range(0,3-1)]
						enemies[kind] = int(enemies.get(kind,0))+1
				if depth == 12: enemies = BOSS_ENEMIES.duplicate()
				n.encounters = [{"enemies":enemies,"reward":{}}]
			else:
				# Different places in the same row; contents are fixed for the run.
				var used: Array = choices.map(func(c): return c.event)
				var event := route_rng.randi_range(0,9)
				while event in used: event = route_rng.randi_range(0,9)
				n.event = event
				n.title = EVENT_NAMES[event]
				n.trait_source = TIER_ONE[route_rng.randi_range(0,TIER_ONE.size()-1)]
				if event >= 5:
					var pool: Array = GRAVES[event-5]
					n.recruit = pool[route_rng.randi_range(0,pool.size()-1)]
			choices.append(n)
		locations[depth] = choices
		nodes[str(depth)] = choices[0].duplicate(true)
	# Reset ordinary campaign state without regenerating this map.
	var result = super.start_new(seed_value)
	visited[1] = 1
	return result

func pool_for(depth: int) -> Array:
	return nodes[str(depth)].get("encounters",[])

func advance():
	if state != "camp" or completed != stage or stage >= 12: return null
	stage += 1
	state = "map"
	battle = null
	return null

func choose_location(lane: int) -> bool:
	if state != "map" or lane < 0 or lane > 2 or visited.has(stage): return false
	nodes[str(stage)] = locations[stage][lane].duplicate(true)
	visited[stage] = lane
	state = "camp"
	launch()
	return true

func event_description() -> String:
	if state != "event": return ""
	match int(node().event):
		0,4: return "选择一名%s，获得：%s。槽位满时可替换；也可放弃。" % ["亲信" if node().event == 0 else "仆从",Traits.EFFECTS[node().trait_source].text]
		1: return "随机两名队员（包括候补）最大生命值+1。"
		2: return "增加两次献祭进度，跨过本轮需求后余数累积到下一轮。"
		3: return "召唤进度+2，最多5；满额后先领取一名亲信，再开始下一轮。"
		_: return "获得一名%s；超出出战名额则进入候补。" % definitions["hollow_"+node().recruit].name

func apply_event(recipient_id := "", replace_slot := -1) -> bool:
	if state != "event": return false
	var event := int(node().event)
	event_result = node().title
	if event in [0,4]:
		var recipient := trait_member(recipient_id)
		if recipient.is_empty() or formation_row(recipient) != (1 if event == 0 else 0): return false
		var slots: Array = recipient.get("sacrifice_traits",[]).duplicate()
		if replace_slot < -1 or replace_slot >= slots.size(): return false
		if replace_slot == -1 and slots.size() >= Traits.capacity(recipient): return false
		var hp_before := Traits.hp_bonus(slots)
		if replace_slot == -1: slots.append(node().trait_source)
		else: slots[replace_slot] = node().trait_source
		recipient.sacrifice_traits = slots
		recipient.max_hp += Traits.hp_bonus(slots)-hp_before
		recipient.hp = recipient.max_hp
		event_result += "："+definitions[recipient.type].name+" 获得 "+Traits.EFFECTS[node().trait_source].text
	elif event == 1:
		var members := roster.duplicate()
		for count in mini(2,members.size()):
			var index := route_rng.randi_range(0,members.size()-1)
			var member: Dictionary = members[index]
			member.max_hp += 1
			member.hp = member.max_hp
			members.remove_at(index)
			event_result += " · "+definitions[member.type].name+" 最大生命+1"
	elif event == 2:
		add_resurrection_progress(2)
		event_result += "：每场%d次，当前累计%d/%d" % [resurrection_limit,resurrection_progress,resurrection_limit+1]
	elif event == 3:
		elite_sacrifice_progress = mini(5,elite_sacrifice_progress+2)
		event_result += "：%d/5" % elite_sacrifice_progress
	else:
		grant_followers({node().recruit:1})
	completed = stage
	state = "camp"
	return true

func abandon_event() -> bool:
	if state != "event" or int(node().event) not in [0,4]: return false
	event_result = "放弃本次祭坛强化"
	completed = stage
	state = "camp"
	return true

func scattered_bandit_deployment(enemies: Dictionary, rows: int, seed_value: int) -> Array:
	if not enemies.has("gor"):
		return super.scattered_bandit_deployment(enemies,rows,seed_value)
	# Facing the player on the left: x=13 front, x=14 melee, x=15 ranged.
	var center := floori(float(rows)/2.0)
	var deployment_rng := RandomNumberGenerator.new()
	deployment_rng.seed = seed_value
	var boss_cell := [13,0] if deployment_rng.randi_range(0,1) == 0 else [14,rows-1]
	var entries: Array = []
	var positions := {"gor":[boss_cell],"brute":[[14,center-1]],"executioner":[[14,center+1]],
		"headhunter":[[15,center]],"ambusher":[[15,center-3],[15,center-2],[15,center-1],[15,center+1],[15,center+2],[15,center+3]]}
	for kind in enemies:
		for number in int(enemies[kind]):
			entries.append({"id":"%s_%d" % [kind,number],"name":definitions[kind].name,"type":kind,"team":"human","faction":"bandit","position":positions[kind][number].duplicate()})
	return entries
