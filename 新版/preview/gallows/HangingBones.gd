extends "res://preview/gallows/BoneGuard.gd"

const ROPE = Color("846544")

func hang(board,anchor:Vector3,muted:=false):
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 10
	ball.rings = 5
	rod.radial_segments = 8
	rod.height = 1
	rod.bottom_radius = 1
	rod.top_radius = 1
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	bead(Vector3.ZERO,8.5,ROPE)
	bar(Vector3.ZERO,Vector3(0,-70,-4),1.75,ROPE)
	for i in 5:
		bead(Vector3(0,-63-i*2,-4),3.1,ROPE)
	frame = Transform3D(Basis(Vector3.RIGHT,0.23)*Basis(Vector3.FORWARD,0.22),Vector3(0,-57,6))
	skull()
	frame = Transform3D(Basis.IDENTITY,Vector3(0,-73,0))
	solid(rod,Vector3.ZERO,Vector3(6,3,6),ROPE)
	bar(Vector3.UP*8,Vector3.DOWN*48,2.3,SHADE)
	for i in 10:
		bead(Vector3(0,-i*4,0),3.0,BONE)
	for side:int in [-1,1]:
		var shoulder := Vector3(side*18,-6,0)
		bar(Vector3(0,-6,4),shoulder,1.9,BONE)
		for i in 6:
			var width := 11.0+4.0*sin(i*0.65)
			var back := Vector3(0,-6-i*3.9,0)
			var outer := back+Vector3(side*width,-2,5)
			bar(back,outer,1.3,SHADE)
			bar(outer,back+Vector3(side*width*0.73,-5,12),1.25,BONE)
			bar(back+Vector3(side*width*0.73,-5,12),back+Vector3(0,-4,13),1.1,BONE)
		var elbow := Vector3(side*21,-36,2)
		var wrist := Vector3(side*18,-61,7)
		long_bone(shoulder,elbow,1.8)
		for offset:int in [-1,1]:
			bar(elbow+Vector3.RIGHT*offset,wrist+Vector3.RIGHT*offset,0.95,BONE)
		solid(ball,wrist,Vector3(2,4,3),SHADE)
		for i in 4:
			bar(wrist+Vector3.BACK*(i-2),wrist+Vector3(-side,-8,i-1),0.62,BONE)
		var hip := Vector3(side*10,-49,0)
		solid(ball,hip+Vector3(-side*2,5,0),Vector3(7,8,4),BONE)
		var knee := Vector3(side*6,-87,4+side*3)
		var ankle := Vector3(side*5,-123,-4+side*3)
		long_bone(hip,knee,2.5)
		long_bone(knee,ankle,1.9)
		bar(knee+Vector3.RIGHT*side*3,ankle+Vector3.RIGHT*side*2,1,SHADE)
		bar(ankle,ankle+Vector3(side*3,-10,8),2.5,BONE)
	st.index()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://preview/gallows/carved.gdshader")
	mat.set_shader_parameter("grain",preload("res://preview/gallows/heath.png"))
	mat.set_shader_parameter("scenery",true)
	mat.set_shader_parameter("pigment",Color("bcb9b4"))
	mat.set_shader_parameter("muted_verge",muted)
	mat.set_shader_parameter("field_extent",Vector2(7,5))
	var bones:MeshInstance3D = board.put(board,st.commit(),mat,anchor)
	bones.name = "Road_HangingBones"
	bones.scale = Vector3.ONE*0.92
	bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rest := Vector3(-.0025,-.175,.0035)
	var arc := Vector3(.0225,-.065,-.0555)
	if board.framed_field: arc *= .55
	bones.rotation = rest+arc
	var sway := bones.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(bones,"rotation",rest-arc,1.51)
	sway.tween_property(bones,"rotation",rest+arc,1.51)

func long_bone(a:Vector3,b:Vector3,r:float):
	bar(a,b,r,BONE)
	bead(a,r*1.47,SHADE)
	bead(b,r*1.47,BONE)
