extends RefCounted

var rng := RandomNumberGenerator.new()
var grass := SurfaceTool.new()
var rocks := SurfaceTool.new()
var extent:Vector2
var lightweight := false

func build(board):
	lightweight = board.campaign_figures
	extent = board.center
	rng.seed = 2418
	landmarks(board)
	scatter()
	finish_meshes(board)

func landmarks(board):
	# Keep the tall silhouettes behind the playing surface.
	board.add_prop(4,Vector2(-2.6,-8.6),3.65)
	board.add_prop(4,Vector2(-14.1,2.8),2.8)
	board.add_prop(4,Vector2(14.4,-4.6),3.3)
	var contacts := PackedVector3Array()
	for tree in board.scenery:
		var foot:Vector3 = tree.get_meta("foot")
		contacts.append(Vector3(foot.x,foot.z,tree.mesh.size.x*0.62))
	contacts.resize(8)
	board.soil.set_shader_parameter("contacts",contacts)
	board.gibbet(Vector3(-6.9,0,-8.15))
	board.split_fence(Vector3(13.08,0,-0.5))
	board.split_fence(Vector3(-13.24,0,-4.2))

func scatter():
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for site in [Vector3(-4.1,0.63,-8.4),Vector3(4.5,0.85,-8.7),
			Vector3(13.7,0.98,3.6),Vector3(-13.6,0.68,1.6),
			Vector3(-7.4,0.43,8.5),Vector3(2.1,0.62,8.9),Vector3(9.7,0.52,8.5)]:
		outcrop(Vector2(site.x,site.z),site.y)
	# Small islands of straw with bare ground between them.
	var reach := extent+Vector2.ONE*9
	for i in 1900:
		var p := Vector2(rng.randf_range(-reach.x,reach.x),rng.randf_range(-reach.y,reach.y))
		if margin(p)<0.22: continue
		if margin(p)>2.6 and i%29==0:
			outcrop(p,rng.randf_range(0.32,0.9))
		if i%3==0:
			stone(p,rng.randf_range(0.055,0.21))
		var height := rng.randf_range(0.12,0.34)
		var color := Color("786444").lerp(Color("c4a468"),rng.randf())
		for j in rng.randi_range(3,10):
			var q := p+Vector2(rng.randfn()*0.36,rng.randfn()*0.19)
			if margin(q)>0.12:
				tuft(q,height*rng.randf_range(0.48,1.2),color)

func finish_meshes(board):
	var straw := StandardMaterial3D.new()
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	straw.vertex_color_use_as_albedo = true
	board.put(board,grass.commit(),straw,Vector3.ZERO)
	var shale := straw.duplicate() as StandardMaterial3D
	shale.albedo_texture = preload("res://preview/gallows/moor.png")
	shale.uv1_triplanar = true
	shale.uv1_scale = Vector3.ONE*0.28
	board.put(board,rocks.commit(),shale,Vector3.ZERO)

func margin(p:Vector2) -> float:
	var d := p.abs()-extent
	return maxf(d.x,d.y)

func ground(p:Vector2) -> Vector3:
	# Same low bank as earth.gdshader.
	var y := smoothstep(0.04,1.6,margin(p))*(0.12+0.08*sin(p.x*4+p.y)*cos(p.y*3))
	return Vector3(p.x,y-0.012,p.y)

func tuft(p:Vector2,height:float,color:Color):
	var foot := ground(p)
	grass.set_normal(Vector3.UP)
	for i in 18:
		var v := Vector3(rng.randf()-0.5,0,rng.randf()-0.5)
		var a := foot+v*0.21
		var w := Vector3(0.009,0,0.004)
		grass.set_color(color.darkened(0.64))
		grass.add_vertex(a-w)
		grass.add_vertex(a+w)
		grass.set_color(color.darkened(rng.randf()*0.23))
		grass.add_vertex(a+(v*1.18+Vector3.RIGHT*0.29+Vector3.UP*rng.randf_range(0.5,1.12))*height)

func outcrop(p:Vector2,size:float):
	stone(p,size)
	for i in 8:
		var offset := Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.6,1.55)
		var q := p+offset*size
		if margin(q)>size*0.56:
			stone(q,size*rng.randf_range(0.15,0.55))
			tuft(q+Vector2(0,0.14),0.24,Color("b39864"))

func stone(p:Vector2,size:float):
	var foot := ground(p)
	var angle := rng.randf_range(-0.8,0.45)
	var height := size*rng.randf_range(0.36,0.8)
	var peak := foot+Vector3(-0.18*size,height,0)
	var base := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in 7:
		var dir := Vector3(cos(i*TAU/7),0,0.64*sin(i*TAU/7)).rotated(Vector3.UP,angle)
		var side := dir*size*rng.randf_range(0.74,1.14)
		base.append(foot+side-Vector3.UP*size*0.24)
		rim.append(peak+side*0.72-Vector3.UP*height*rng.randf_range(0.1,0.56))
	stone_faces(peak,base,rim,size)

func stone_faces(peak:Vector3,base:PackedVector3Array,rim:PackedVector3Array,_size:float):
	for i in 7:
		face(peak,rim[i],rim[i-1])
		face(rim[i],base[i],base[i-1])
		face(rim[i],base[i-1],rim[i-1])

func face(a:Vector3,b:Vector3,c:Vector3):
	var normal := (b-a).cross(c-a).normalized()
	var light := clampf(normal.dot(Vector3(-0.42,0.88,0.2)),0,1)
	rocks.set_normal(normal)
	rocks.set_color(Color("51515a").lerp(Color("bcdaff"),light))
	rocks.add_vertex(a)
	rocks.add_vertex(c)
	rocks.add_vertex(b)
