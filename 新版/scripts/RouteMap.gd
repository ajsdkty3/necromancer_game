extends Control
signal location_chosen(lane: int)
var campaign
var current_depth: int
var visible_rows: Dictionary = {}
const LANE_X = [190.0,570.0,950.0]
const ROW_HEIGHT := 95
const NODE_HEIGHT := 55
const CURRENT_Y := 321
const COLORS = {"战斗":Color("f28c84"),"树林":Color("83bfad"),"墓穴":Color("c59bd8"),"宝箱":Color("d6bb7c")}

func node_position(depth: int, lane: int) -> Vector2:
	var offset := float(posmod(depth*37+lane*71,73)-36)
	return Vector2(LANE_X[lane]+offset,CURRENT_Y-(depth-current_depth)*ROW_HEIGHT)

func build(c):
	campaign = c
	current_depth = c.stage-1
	custom_minimum_size = Vector2(1140,CURRENT_Y+NODE_HEIGHT)
	var lanes := [c.visited[current_depth]]
	for depth in range(current_depth,mini(current_depth+3,c.last_stage)+1):
		var places: Array = c.locations[depth].filter(func(place): return place.lane in lanes)
		visible_rows[depth] = places
		lanes = []
		for place in places:
			for lane in place.next:
				if lane not in lanes: lanes.append(lane)
	var available: Array = c.available_lanes()
	for depth in visible_rows:
		for place in visible_rows[depth]:
			var lane: int = place.lane
			var b := Button.new()
			b.position = node_position(depth,lane)-Vector2(132,0)
			b.size = Vector2(264,NODE_HEIGHT)
			if depth > current_depth+2:
				b.text = "？"
				b.disabled = true
				b.modulate = Color("87908c")
				add_child(b)
				continue
			var title: String = place.map_label
			b.text = "%02d  %s" % [depth,title]
			b.disabled = depth != c.stage or lane not in available
			if COLORS.has(title):
				var color: Color = COLORS[title]
				b.add_theme_color_override("font_color",color)
				b.add_theme_color_override("font_disabled_color",color.darkened(0.25))
			if c.visited.get(depth,-1) == lane:
				b.text = "✓ "+b.text
				b.modulate = Color("d6c18b")
			elif depth <= c.stage and b.disabled:
				b.modulate = Color("74817d")
			b.pressed.connect(func(): location_chosen.emit(lane))
			add_child(b)
	queue_redraw()

func _draw():
	if campaign == null: return
	var available: Array = campaign.available_lanes()
	for depth in visible_rows:
		if not visible_rows.has(depth+1): continue
		for place in visible_rows[depth]:
			for lane in place.next:
				var from_visited: bool = campaign.visited.get(depth,-1) == place.lane
				var chosen: bool = from_visited and campaign.visited.get(depth+1,-1) == lane
				var reachable: bool = from_visited and depth+1 == campaign.stage and lane in available
				var start := node_position(depth,place.lane)
				var end := node_position(depth+1,lane)+Vector2(0,NODE_HEIGHT)
				var path := PackedVector2Array()
				for step in range(9):
					var t := step/8.0
					path.append(Vector2(lerpf(start.x,end.x,smoothstep(0,1,t)),lerpf(start.y,end.y,t)))
				var color := Color("d6c18b") if chosen else (Color("83bfad") if reachable else Color("455450"))
				draw_polyline(path,color,3.0 if chosen or reachable else 1.5,true)
