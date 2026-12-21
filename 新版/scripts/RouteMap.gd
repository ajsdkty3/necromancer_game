extends Control

signal location_chosen(lane: int)

const PAPER_SHADER = preload("res://scripts/RouteParchment.gdshader")
const NECROMANCER = preload("res://assets/characters/necromancer/necromancer.png")
const TOKEN_REGION := Rect2(190,9,870,1245)
const ROW_HEIGHT := 100.0
const NODE_HEIGHT := 43.0
const CURRENT_Y := 389.0
const INK := Color("503321")
const COLORS := {"战斗":Color("783e2c"),"树林":Color("3f5540"),"墓穴":Color("4d435a"),"宝箱":Color("694821"),"商店":Color("5f4d28")}

var campaign
var current_depth: int
var visible_rows: Dictionary = {}
var nodes: Array[Button] = []
var paper: ColorRect
var token_overlay: Control
var token_lane: int
var travel_lane := -1
var travel_progress := 0.0

func node_position(depth: int, lane: int) -> Vector2:
	var offset := float(posmod(depth*37+lane*71,73)-36)
	return Vector2(maxf(size.x,1020.0)*(0.18+0.32*lane)+offset,CURRENT_Y-(depth-current_depth)*ROW_HEIGHT)

func build(c):
	campaign = c
	current_depth = c.stage-1
	token_lane = c.visited[current_depth]
	custom_minimum_size = Vector2(1020,460)
	paper = ColorRect.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.show_behind_parent = true
	var material := ShaderMaterial.new()
	material.shader = PAPER_SHADER
	paper.material = material
	add_child(paper)
	var lanes := [token_lane]
	for depth in range(current_depth,mini(current_depth+2,c.last_stage)+1):
		var places: Array = c.locations[depth].filter(func(place): return place.lane in lanes)
		visible_rows[depth] = places
		lanes = []
		for place in places:
			for lane in place.next:
				if lane not in lanes: lanes.append(lane)
	if current_depth+3 <= c.last_stage: visible_rows[current_depth+3] = [{"lane":1}]

	var available: Array = c.available_lanes()
	for depth in visible_rows:
		for place in visible_rows[depth]:
			var lane: int = place.lane
			var button := Button.new()
			button.set_meta("depth",depth)
			button.set_meta("lane",lane)
			button.add_theme_font_size_override("font_size",20)
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if depth > current_depth+2:
				button.text = "？"
				button.disabled = true
				button.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
				button.add_theme_color_override("font_disabled_color",Color("424b43"))
			else:
				var title: String = place.map_label
				button.text = "%02d  %s" % [depth,title] if depth != current_depth else "当前 · %s" % title
				button.disabled = depth != c.stage or lane not in available
				style_node(button,COLORS.get(title,INK),depth == current_depth)
				if not button.disabled: button.pressed.connect(travel.bind(lane))
			add_child(button)
			nodes.append(button)
	token_overlay = Control.new()
	token_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token_overlay.draw.connect(draw_army_token)
	add_child(token_overlay)
	resized.connect(layout_map)
	layout_map()

func style_node(button: Button, ink: Color, current: bool):
	for state in ["normal","hover","pressed","disabled","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("e3c995")
		if state == "hover": style.bg_color = Color("f5dfac")
		elif state == "pressed": style.bg_color = Color("d1af74")
		elif state == "disabled": style.bg_color = Color("d7ba80") if current else Color("d8be90")
		style.border_color = Color(ink,0.82 if state != "disabled" or current else 0.45)
		style.set_border_width_all(2 if state == "hover" or current else 1)
		style.set_corner_radius_all(4)
		button.add_theme_stylebox_override(state,style)
	for state in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_focus_color"]:
		button.add_theme_color_override(state,ink)

func layout_map():
	var width := maxf(size.x,1020)
	paper.size = Vector2(width,maxf(size.y,460))
	paper.material.set_shader_parameter("paper_size",paper.size)
	paper.material.set_shader_parameter("fog_depth",0.29 if visible_rows.has(current_depth+3) else 0.0)
	for button in nodes:
		button.size = Vector2(174,NODE_HEIGHT)
		button.position = node_position(button.get_meta("depth"),button.get_meta("lane"))-Vector2(button.size.x/2,NODE_HEIGHT/2)
	queue_redraw()
	token_overlay.queue_redraw()

func travel(lane: int):
	if travel_lane >= 0: return
	travel_lane = lane
	for button in nodes: button.disabled = true
	var tween := create_tween()
	tween.tween_method(func(value: float):
		travel_progress = value
		token_overlay.queue_redraw()
	,0.0,1.0,0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func(): location_chosen.emit(lane))

func path_point(start: Vector2, end: Vector2, t: float) -> Vector2:
	return Vector2(lerpf(start.x,end.x,smoothstep(0.0,1.0,t)),lerpf(start.y,end.y,t))

func _draw():
	if campaign == null: return
	var map_size := Vector2(maxf(size.x,1020),maxf(size.y,460))
	for inset in [11.0,17.0]:
		draw_rect(Rect2(Vector2.ONE*inset,map_size-Vector2.ONE*inset*2.0),Color(INK,0.45),false,1.0)
	draw_map_etching(Vector2(map_size.x*0.083,236),1.0)
	draw_map_etching(Vector2(map_size.x*0.925,319),-1.0)
	for depth in visible_rows:
		if not visible_rows.has(depth+1) or depth >= current_depth+2: continue
		for place in visible_rows[depth]:
			for lane in place.next:
				var start := node_position(depth,place.lane)-Vector2(0,NODE_HEIGHT/2)
				var end := node_position(depth+1,lane)+Vector2(0,NODE_HEIGHT/2)
				var reachable: bool = depth == current_depth
				var segments := maxi(5,roundi(start.distance_to(end)/13.0))
				for i in segments:
					draw_line(path_point(start,end,float(i)/segments),path_point(start,end,(float(i)+0.60)/segments),Color(INK,0.85 if reachable else 0.50),2.6 if reachable else 1.5,true)

func draw_army_token():
	var foot := node_position(current_depth,token_lane)+Vector2(0,-12)
	if travel_lane >= 0:
		var destination := node_position(current_depth+1,travel_lane)+Vector2(0,-12)
		foot = path_point(foot,destination,travel_progress)
		foot.y -= 6.0*sin(PI*travel_progress)
	var token_size := Vector2(46,66)
	token_overlay.draw_set_transform(foot,0,Vector2(1,0.30))
	token_overlay.draw_circle(Vector2.ZERO,28,Color("61402c"),true,-1.0,true)
	token_overlay.draw_circle(Vector2.ZERO,24,Color("3c4141"),true,-1.0,true)
	token_overlay.draw_set_transform(Vector2.ZERO)
	token_overlay.draw_texture_rect_region(NECROMANCER,Rect2(foot-Vector2(token_size.x/2,token_size.y),token_size),TOKEN_REGION)

func draw_map_etching(anchor: Vector2, direction: float):
	# Sparse hand-drawn ridges sit outside the route lanes.
	for i in 3:
		var base := anchor+Vector2(i*20.0*direction,i*7.0)
		var ridge := PackedVector2Array([base-Vector2(22,0),base+Vector2(-9,-10),base+Vector2(0,-30-i*3),base+Vector2(11,-13),base+Vector2(24,0)])
		draw_polyline(ridge,Color(INK,0.42),1.4,true)
		for h in 3:
			var start := base+Vector2(h*4.0,-21+h*5.0)
			draw_line(start,start+Vector2(8,12),Color(INK,0.27),1.1,true)
