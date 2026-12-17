extends Control
## Orthographic route map: all three paths in the next layer are reachable.
signal location_chosen(lane: int)
var campaign
const X = [190.0,570.0,950.0]
func build(c):
	campaign = c
	custom_minimum_size = Vector2(1140,1190)
	for depth in range(1,13):
		for lane in 3:
			var n: Dictionary = c.locations[depth][lane]
			var b := Button.new()
			b.position = Vector2(X[lane]-132,36+(depth-1)*95)
			b.size = Vector2(264,55)
			var title: String = "启程 · 获得两名仆从" if depth == 1 else n.title
			b.text = "%02d  %s" % [depth,title]
			b.disabled = c.state != "map" or depth != c.stage
			if depth == 1 and lane != 1: continue
			if c.visited.get(depth,-1) == lane:
				b.text = "✓ "+b.text
				b.modulate = Color("d6c18b")
			elif depth < c.stage: b.modulate = Color("53635f")
			if depth == c.stage: b.add_theme_color_override("font_color",Color("ffe3a0"))
			b.pressed.connect(func(): location_chosen.emit(lane))
			add_child(b)
	queue_redraw()
func _draw():
	if campaign == null: return
	for depth in range(1,12):
		for a in 3:
			if depth == 1 and a != 1: continue
			for b in 3:
				var chosen: bool = campaign.visited.get(depth,-1) == a and campaign.visited.get(depth+1,-1) == b
				draw_line(Vector2(X[a],91+(depth-1)*95),Vector2(X[b],36+depth*95),Color("d6c18b") if chosen else Color("2e4742"),3.0 if chosen else 1.0,true)
