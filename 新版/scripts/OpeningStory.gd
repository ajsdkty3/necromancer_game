extends Control
## 路线一开场。图片留空，文字与分幕可独立替换。
signal finished
const PANELS = [
	"我曾是一名死灵法师，因追寻亵渎之力，被神庭处以绞刑。",
	"我的尸体被弃于荒野，本该被野狗与秃鹫啃食殆尽……",
	"但在黑暗中，我再次睁开了双眼。一个身材高大，面色阴沉的中年男人站在我的面前。",
	"他将一块漆黑的石头交给了我。",
	"「拿着它，我的信徒。它会赐予你力量。」",
	"「去征服，去奴役，去为这个世界带来寂静。」",
	"说罢，他便转身离去。"
]
var panel_index := 0
var ended := false
var caption: Label
var progress_label: Label
var hint: Label
var next_button: Button

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("080d12")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,100)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,40)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",24)
	margin.add_child(column)
	progress_label = Label.new()
	progress_label.add_theme_color_override("font_color",Color("d6c18b"))
	progress_label.add_theme_font_size_override("font_size",18)
	column.add_child(progress_label)
	# 预留每幕插画位置，目前不使用占位文字或其他图像。
	var artwork := TextureRect.new()
	artwork.name = "Artwork"
	artwork.size_flags_vertical = Control.SIZE_EXPAND_FILL
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(artwork)
	caption = Label.new()
	caption.custom_minimum_size.y = 180
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",27)
	caption.add_theme_color_override("font_color",Color("e7e0d2"))
	column.add_child(caption)
	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",17)
	hint.add_theme_color_override("font_color",Color("9faeae"))
	column.add_child(hint)
	next_button = Button.new()
	next_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	next_button.flat = true
	next_button.focus_mode = Control.FOCUS_NONE
	for style in ["normal","hover","pressed","focus"]:
		next_button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	next_button.pressed.connect(advance)
	add_child(next_button)
	update_panel()

func update_panel():
	caption.text = PANELS[panel_index]
	progress_label.text = "序幕 · %d / %d" % [panel_index+1,PANELS.size()]
	hint.text = "点击开始路线一" if panel_index == PANELS.size()-1 else "点击继续"

func advance():
	if ended: return
	panel_index += 1
	if panel_index == PANELS.size():
		ended = true
		next_button.disabled = true
		finished.emit()
		queue_free()
	else:
		update_panel()
