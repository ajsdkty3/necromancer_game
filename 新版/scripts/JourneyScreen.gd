extends Control
## 主菜单、战后抉择与营地共用的全屏界面。
var body: VBoxContainer
var buttons: Dictionary = {}
const GOLD = Color("d6c18b")

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color("0b1218")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var accent := ColorRect.new()
	accent.color = Color("24483f")
	accent.position = Vector2(70,70)
	accent.size = Vector2(4,760)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(accent)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(105,65)
	scroll.size = Vector2(1230,770)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",20)
	scroll.add_child(body)

func reset(kicker: String, title: String, description: String):
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	buttons.clear()
	label(kicker,16,GOLD)
	label(title,38,Color("e7eee7"))
	label(description,18,Color("9faeae"))
	show()

func label(text: String, font_size := 18, color := Color.WHITE, parent: Node = null) -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size",font_size)
	item.add_theme_color_override("font_color",color)
	(parent if parent != null else body).add_child(item)
	return item

func row() -> HBoxContainer:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation",18)
	body.add_child(container)
	return container

func card(title: String, text: String, parent: Node = null) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("15222a")
	style.border_color = Color("365449")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel",style)
	(parent if parent != null else body).add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",14)
	panel.add_child(content)
	label(title,23,GOLD,content)
	label(text,17,Color("bbc8c7"),content)
	return content

func button(key: String, title: String, action: Callable, parent: Node = null, disabled := false) -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size = Vector2(240,50)
	item.add_theme_font_size_override("font_size",19)
	item.disabled = disabled
	item.pressed.connect(action)
	(parent if parent != null else body).add_child(item)
	buttons[key] = item
	return item

func route_progress(completed: int, current: int):
	var line := row()
	for number in range(1,10):
		var node := Label.new()
		node.text = "%02d\n%s" % [number,"已完成" if number <= completed else ("当前" if number == current else ("待前往" if number <= 9 else "未开放"))]
		node.text += "\n"+{1:"集结",2:"战斗",3:"集结",4:"战斗",5:"祭坛",6:"集结",7:"战斗",8:"商店",9:"终战"}[number]
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.custom_minimum_size = Vector2(100,60)
		node.add_theme_color_override("font_color",GOLD if number <= completed or number == current else Color("5a6c72"))
		line.add_child(node)
