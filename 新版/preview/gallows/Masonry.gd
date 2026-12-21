extends RefCounted

var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()

# Three chipped courses and a thin scenic plinth on each blocked square.
func build(board):
	rng.seed = 12345
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in board.wall_cells:
		var foot: Vector3 = board.world(Vector2(cell[0]+0.5,cell[1]+0.5))
		block(foot,0.86,1.02,0.055,Color("534534"))
		for row in 3:
			var z := -0.5
			while z < 0.49:
				var width := rng.randf_range(0.31,0.49)
				if row==1 and z==-0.5: width=0.22
				if z+width>0.32: width=0.5-z
				var origin := foot+Vector3(rng.randf_range(-0.024,0.024),0.05+row*0.163,z+width*0.5)
				var tone := Color("657180").lerp(Color("958979"),rng.randf_range(0.0,0.65))
				block(origin,0.39-row*0.018,width,0.169+rng.randf_range(0,0.075 if row==2 else 0.018),tone)
				z+=width
		for i in 36:
			var p := foot+Vector3(rng.randf_range(0.235,0.395)*(-1 if i%2 else 1),0.043,rng.randf_range(-0.45,0.45))
			var w := rng.randf_range(0.03,0.114)
			block(p,w,w*1.3,w*0.72,Color("74685a"))
			if i%12==0:
				for blade in 32:
					var v := Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))
					var root := p+v*0.036
					mesh.set_color(Color("684727"))
					mesh.add_vertex(root-Vector3.RIGHT*0.008)
					mesh.add_vertex(root+Vector3.RIGHT*0.008)
					mesh.set_color(Color("e1b360"))
					mesh.add_vertex(root+v*0.115+Vector3.UP*rng.randf_range(0.08,0.26))
	mesh.generate_normals()
	var mat = board.finish(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = preload("res://preview/gallows/moor.png")
	mat.albedo_color = Color(1.03,1.23,1.50)
	board.put(board,mesh.commit(),mat,Vector3.ZERO)

func block(at:Vector3,w:float,d:float,h:float,color:Color):
	var points := PackedVector3Array()
	var bevel := minf(h*0.23,0.032)
	for layer in 3:
		var x := w*0.5-(bevel if layer==2 else 0.0)
		var z := d*0.5-(bevel if layer==2 else 0.0)
		var y:float = [0.0,h-bevel,h][layer]
		for corner in [Vector2(-x,-z+bevel),Vector2(-x+bevel,-z),Vector2(x-bevel,-z),Vector2(x,-z+bevel),Vector2(x,z-bevel),Vector2(x-bevel,z),Vector2(-x+bevel,z),Vector2(-x,z-bevel)]:
			points.append(at+Vector3(corner.x,y,corner.y)+Vector3(rng.randf(),rng.randf(),rng.randf())*bevel*0.55)
	for i in 8:
		var j := (i+1)%8
		for k in [0,8]:
			mesh.set_color(color if k==0 else color.lightened(0.13))
			for index in [i,j,i+8,j,j+8,i+8]:
				vertex(points[k+index])
		mesh.set_color(color.lightened(0.09))
		vertex(at+Vector3.UP*h)
		vertex(points[16+i])
		vertex(points[16+j])

func vertex(p:Vector3):
	mesh.set_uv(Vector2(0.5,0.5)+Vector2(p.x+p.y*0.65,p.z+p.y*0.92)*0.072)
	mesh.add_vertex(p)
