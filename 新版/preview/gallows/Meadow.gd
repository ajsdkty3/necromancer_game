extends Node3D

var board := preload("res://preview/gallows/HeathBoard.gd").new(12)

func _ready():
	board.classic = true
	add_child(board)
	board.fills.fill(Color.TRANSPARENT)
	board.flush_tiles()

func _process(_delta):
	board.lens.size = get_viewport().get_visible_rect().size

func _unhandled_input(event):
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		board.pan(event.relative)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			board.magnify(1.15 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.15,event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE: board.reset_view()
		if event.keycode == KEY_V: board.switch_light()
