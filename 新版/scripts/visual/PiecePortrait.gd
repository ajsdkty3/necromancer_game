extends TextureRect
## UI portrait rendered from the same model factory as the current battlefield.
const Board = preload("res://preview/gallows/HeathBoard.gd")
static var cache := {}
var unit_type := ""
var team := "undead"
var tier := 1

func _ready():
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := unit_type+":"+team+":"+str(tier)
	if cache.has(key):
		texture = cache[key]
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(192,192)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.65
	camera.position = Vector3(-1.7,2.5,4.0)
	camera.look_at(Vector3(0,0.48,0))
	camera.current = true
	var factory := Board.new(14,10)
	factory.campaign_figures = true
	factory.painted_busts = true
	factory.carved = true
	factory.material_test = true
	factory.relief_test = true
	factory.camera.transform = camera.transform
	var piece: Node3D = factory.make_piece({"type":unit_type,"team":team,"corpse":false},tier)
	factory.remove_child(piece)
	viewport.add_child(piece)
	factory.sun.free()
	factory.camera.free()
	factory.lens.free()
	factory.free()
	texture = viewport.get_texture()
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport): return
	var rendered := ImageTexture.create_from_image(viewport.get_texture().get_image())
	cache[key] = rendered
	texture = rendered
	viewport.queue_free()
