extends "res://scripts/Campaign.gd"
## A run is generated once. Every path respects the encounter count of each interval.
const BOSS_ENEMIES = {"gor":1,"brute":1,"executioner":1,"headhunter":1,"whipper":6}
const EVENT_NAMES = ["亲信宝箱","仆从宝箱","献祭宝箱","召唤宝箱","仆从宝箱","异士之墓","屠戮之墓","恐惧之墓","禁锢之墓","腐尸之墓"]
const EVENT_DIMENSIONS = ["冥王","冥王","石头","石头","仆从","仆从","仆从","仆从","仆从","仆从"]
const ENEMY_POOLS = [["scavenger","vagrant","dog"],["raider","whipper","butcher"],["brute","executioner","headhunter"]]
const SYSTEM_NAMES = ["野兽系","吸血鬼系","幽灵系","骷髅系","血肉傀儡系"]
const SYSTEM_POOLS = [["ghoul","maggot"],["bloodkin"],["wraith","skull"],Rules.SKELETON_TYPES,["zombie","abomination"]]
var selected_system := -1
var locations: Dictionary = {}
var visited: Dictionary = {}

var event_result := ""

func _init(selected_route := 3):
	super()
	route_id = selected_route
	route_name = "路线二 · 荒野歧途" if route_id == 2 else "路线三 · 荒野歧途"
	last_stage = 12
	uses_branching_map = true

func start_new(seed_value: int = -1):
	if seed_value < 0: route_rng.randomize()
	else: route_rng.seed = seed_value
	locations.clear()
	visited.clear()
	selected_system = -1
	event_result = ""
	var battle_depths_by_lane := {}
	for start in [3,6,9]:
		var counts := [1,1,1]
		if start != 9:
			var minimum := 0 if start == 3 else 1
			counts = [minimum,minimum+1,route_rng.randi_range(minimum,minimum+1)]
		var depths := [start,start+1,start+2]
		for i in [2,1]:
			var j := route_rng.randi_range(0,i)
			var value: int = depths[i]
			depths[i] = depths[j]
			depths[j] = value
		var lane_offset := route_rng.randi_range(0,2)
		var lane_depths := [[],[],[]]
		for lane in 3:
			for encounter in counts[(lane+lane_offset)%3]:
				lane_depths[lane].append(depths[(lane+encounter)%3])
		battle_depths_by_lane[start] = lane_depths
	nodes = {}
	encounter_pools = []
	for depth in range(1,13):
		var choices: Array = []
		var lanes := [1] if depth in [1,2,12] else [0,1,2]
		for lane in lanes:
			var n := {"kind":"event","title":"","depth":depth,"lane":lane,"next":[]}
			var window_start := depth - posmod(depth-3,3)
			var is_battle: bool = depth in [2,12] or (depth > 2 and depth in battle_depths_by_lane[window_start][lane])
			if depth == 1:
				n.kind = "choice"
				n.title = "荒野召集"
				n.offers = []
				for system in SYSTEM_POOLS.size():
					n.offers.append(system_recruits(system,2))
			elif is_battle:
				n.kind = "battle"
				n.title = "捕人者·戈尔" if depth == 12 else "强盗伏击"
				var counts: Array = [2,0,0] if depth == 2 else ([3,1,0] if depth <= 5 else ([3,3,0] if depth <= 8 else ([4,3,2] if depth < 12 else [0,6,3])))
				var enemies := {}
				for tier in 3:
					var pool: Array = ENEMY_POOLS[tier].duplicate()
					for count in counts[tier]:
						var index := route_rng.randi_range(0,pool.size()-1)
						var kind: String = pool[index]
						enemies[kind] = int(enemies.get(kind,0))+1
						if depth == 2: pool.remove_at(index)
				if depth == 12: enemies = BOSS_ENEMIES.duplicate()
				n.encounters = [{"enemies":enemies}]
			else:
				# Different places in the same row; contents are fixed for the run.
				var used: Array = choices.map(func(c): return c.get("event",-1))
				var events := [1,5,6,7,8,9]
				var event: int = events[route_rng.randi_range(0,events.size()-1)]
				while event in used: event = events[route_rng.randi_range(0,events.size()-1)]
				n.event = event
				n.title = EVENT_NAMES[event]
				n.dimension = EVENT_DIMENSIONS[event]

			choices.append(n)
		locations[depth] = choices
	build_connections(battle_depths_by_lane)
	place_shops()
	for depth in range(1,13):
		for place in locations[depth]:
			place.map_label = map_location_label(place)
		nodes[str(depth)] = locations[depth][0].duplicate(true)
	# Reset ordinary campaign state without regenerating this map.
	var result = super.start_new(seed_value)
	visited[1] = 1
	return result

func system_recruits(system: int, count: int) -> Dictionary:
	var bundle := {}
	var pool: Array = SYSTEM_POOLS[system]
	for i in count:
		var kind: String = pool[route_rng.randi_range(0,pool.size()-1)]
		bundle[kind] = int(bundle.get(kind,0))+1
	return bundle

func choose_followers(index: int) -> bool:
	if not super.choose_followers(index): return false
	selected_system = index
	for depth in range(3,last_stage):
		for place in locations[depth]:
			if place.kind == "event" and int(place.event) >= 5:
				place.recruit_reward = system_recruits(selected_system,2 if place.event == 8 else 1)
	return true

func place_shops():
	var options := []
	for depth in range(3,last_stage):
		for place in locations[depth]:
			if place.kind == "event": options.append(place)
	for count in route_rng.randi_range(1,2):
		var shop: Dictionary = options[route_rng.randi_range(0,options.size()-1)]
		shop.kind = "shop"
		shop.title = "商店"
		shop.goods = []
		for pool in ENEMY_POOLS:
			shop.goods.append(pool[route_rng.randi_range(0,pool.size()-1)])
		options = options.filter(func(place): return place.depth != shop.depth)

func summon_pool() -> Array:
	return SYSTEM_POOLS[selected_system] if selected_system >= 0 else []

func map_location_label(place: Dictionary) -> String:
	if place.depth == 1: return "启程"
	if place.depth == last_stage or place.kind == "shop": return place.title
	if place.depth == 2: return "战斗"
	if place.kind == "battle": return ["战斗","树林","墓穴"][route_rng.randi_range(0,2)]
	if int(place.event) >= 5: return "墓穴"
	return "树林" if route_rng.randi_range(0,1) == 0 else "宝箱"

func build_connections(battle_depths_by_lane: Dictionary):
	for depth in range(1,12):
		var row: Array = locations[depth]
		var next_row: Array = locations[depth+1]
		var start := depth - posmod(depth-3,3)
		for place in row:
			for destination in next_row:
				if row.size() == 1 or next_row.size() == 1 or place.lane == destination.lane:
					place.next.append(destination.lane)
				elif absi(place.lane-destination.lane) == 1:
					# Changing branches preserves the number of fights already completed in this interval.
					var boundary := depth in [5,8]
					var depths: Array = battle_depths_by_lane[start]
					var completed_here: int = depths[place.lane].filter(func(battle_depth): return battle_depth <= depth).size()
					var completed_there: int = depths[destination.lane].filter(func(battle_depth): return battle_depth <= depth).size()
					var same_progress := completed_here == completed_there
					if (boundary or same_progress) and (boundary or route_rng.randi_range(0,1) == 1):
						place.next.append(destination.lane)

func available_lanes() -> Array:
	if state != "map" or visited.has(stage): return []
	return nodes[str(stage-1)].next.duplicate()

func pool_for(depth: int) -> Array:
	return nodes[str(depth)].get("encounters",[])

func advance():
	if state == "shop":
		completed = stage
		state = "camp"
	if state != "camp" or completed != stage or stage >= 12: return null
	stage += 1
	state = "map"
	battle = null
	return null

func choose_location(lane: int) -> bool:
	if lane not in available_lanes(): return false
	var place: Dictionary = locations[stage].filter(func(n): return n.lane == lane)[0]
	nodes[str(stage)] = place.duplicate(true)
	visited[stage] = lane
	event_result = ""
	shop_bought.clear()
	state = "camp"
	launch()
	return true

func event_description() -> String:
	if state != "event": return ""
	match int(node().event):
		1: return "随机两名队员（包括候补）最大生命值+1。"
		8: return "你发现两具被封印的躯壳。献上一名仆从的灵魂，可以唤醒它们。"
		9: return "你在一处坟墓发现一具还残留灵魂的尸体。你要如何处置它？"
		_: return "获得%s，来自你选择的体系。超出出战名额则进入候补。" % bundle_label(node().recruit_reward)

func apply_event(_recipient_id := "", _replace_slot := -1) -> bool:
	if state != "event": return false
	var event := int(node().event)
	if event in [0,2,3,4,8,9]: return false
	event_result = node().title
	if event == 1:
		var members := roster.duplicate()
		for count in mini(2,members.size()):
			var index := route_rng.randi_range(0,members.size()-1)
			var member: Dictionary = members[index]
			member.max_hp += 1
			member.hp = member.max_hp
			members.remove_at(index)
			event_result += " · "+definitions[member.type].name+" 最大生命+1"
	else:
		grant_followers(node().recruit_reward)
	completed = stage
	state = "camp"
	return true

func resolve_binding_grave(donor_id := "") -> bool:
	if state != "event" or int(node().event) != 8: return false
	if donor_id.is_empty():
		event_result = "禁锢之墓：你没有触碰那两具躯壳"
	else:
		if not valid_payment([donor_id],1) or formation_row(trait_member(donor_id)) != 0: return false
		consume_payment([donor_id])
		grant_followers(node().recruit_reward)
		event_result = "禁锢之墓："+bundle_label(node().recruit_reward)+"加入队伍"
	completed = stage
	state = "camp"
	return true

func resolve_corpse_grave(revive: bool) -> bool:
	if state != "event" or int(node().event) != 9: return false
	if revive:
		grant_followers(node().recruit_reward)
		event_result = "腐尸之墓："+bundle_label(node().recruit_reward)+"加入队伍"
	else:
		var confidants := roster.filter(func(member): return is_confidant(member))
		if confidants.is_empty(): return false
		var member: Dictionary = confidants[route_rng.randi_range(0,confidants.size()-1)]
		member.max_hp += 1
		member.hp += 1
		event_result = "腐尸之墓：%s 最大生命+1" % definitions[member.type].name
	completed = stage
	state = "camp"
	return true

func abandon_event() -> bool:
	if state != "event" or int(node().event) not in [0,4]: return false
	event_result = "放弃本次宝箱强化"
	completed = stage
	state = "camp"
	return true

func configure_battle_terrain(setup: Dictionary):
	setup.terrain = "wasteland"
	setup.scenery = []
	var terrain_rng := RandomNumberGenerator.new()
	terrain_rng.seed = int(setup.seed) ^ 0x172B
	var deployed_columns := range(1,4) if route_id == 2 else range(ALLY_REAR_COLUMN,ALLY_FRONT_COLUMN+1)
	deployed_columns.append_array(range(bandit_front_column(),bandit_front_column()+(3 if route_id == 2 else 2*BANDIT_GROUP_WIDTH)))
	for unit in setup.units:
		var column := Rules.cell(unit.position).x
		if column not in deployed_columns: deployed_columns.append(column)
	var candidates: Array[Vector2i] = []
	for y in range(1,int(setup.height)-1):
		for x in range(1,int(setup.width)-1):
			if x not in deployed_columns:
				candidates.append(Vector2i(x,y))
	var props := ["tree","gallows","cart","rock","fence"]
	var count := terrain_rng.randi_range(5,8)
	if route_id == 2: count = ceili((count+1)*0.5)-1 # Include the final obstacle in the halved total.
	for i in count+1:
		if candidates.is_empty(): break
		var cell := candidates[terrain_rng.randi_range(0,candidates.size()-1)]
		var position := Rules.packed(cell)
		var kind: String = "banner" if i == count else props[terrain_rng.randi_range(0,props.size()-1)]
		setup.obstacles.append(position)
		setup.scenery.append({"kind":kind,"position":position})
		# Leave at least two steps between obstacles for movement lanes.
		candidates = candidates.filter(func(other):
			return absi(other.x-cell.x)+absi(other.y-cell.y) >= 3)

func scattered_bandit_deployment(enemies: Dictionary, rows: int, seed_value: int) -> Array:
	if not enemies.has("gor"):
		return super.scattered_bandit_deployment(enemies,rows,seed_value)
	# Facing the player on the left: front, melee, then ranged.
	var front := bandit_front_column()
	var center := floori(float(rows)/2.0)
	var deployment_rng := RandomNumberGenerator.new()
	deployment_rng.seed = seed_value
	var boss_cell := [front,0] if deployment_rng.randi_range(0,1) == 0 else [front+1,rows-1]
	var entries: Array = []
	var positions := {"gor":[boss_cell],"brute":[[front+1,center-1]],"executioner":[[front+1,center+1]],
		"headhunter":[[front+2,center]],"whipper":[[front+2,center-3],[front+2,center-2],[front+2,center-1],[front+2,center+1],[front+2,center+2],[front+2,center+3]]}
	for kind in enemies:
		for number in int(enemies[kind]):
			entries.append({"id":"%s_%d" % [kind,number],"name":definitions[kind].name,"type":kind,"team":"human","faction":"bandit","position":positions[kind][number].duplicate()})
	return entries
