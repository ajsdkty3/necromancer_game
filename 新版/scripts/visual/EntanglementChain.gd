extends MultiMeshInstance3D
# A single instanced draw per tether; shared low-poly iron links.
const BRIDGE_LINKS := 18
const BELT_LINKS := 16
var previous_a := Vector3.INF
var previous_b := Vector3.INF

func _init():
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("b8bec7")
	iron.metallic = 0.65
	iron.roughness = 0.5
	var ring := TorusMesh.new()
	ring.inner_radius = 0.025
	ring.outer_radius = 0.047
	ring.rings = 8
	ring.ring_segments = 6
	ring.material = iron
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ring
	multimesh.instance_count = BRIDGE_LINKS + BELT_LINKS*2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func bind_between(a: Vector3, b: Vector3):
	if a.is_equal_approx(previous_a) and b.is_equal_approx(previous_b): return
	previous_a = a
	previous_b = b
	var waist := Vector3.UP*0.52
	var direction := (b-a).normalized()
	var start := a+waist+direction*0.23
	var end := b+waist-direction*0.23
	for i in BRIDGE_LINKS:
		var t := float(i)/(BRIDGE_LINKS-1)
		var point := start.lerp(end,t)-Vector3.UP*sin(t*PI)*0.09
		place_link(i,point,direction,i%2 == 0)
	for belt in 2:
		var center := (a if belt == 0 else b)+waist
		for i in BELT_LINKS:
			var angle := TAU*i/BELT_LINKS
			var radial := Vector3(cos(angle),0,sin(angle))
			place_link(BRIDGE_LINKS+belt*BELT_LINKS+i,center+radial*0.25,Vector3(-sin(angle),0,cos(angle)),i%2 == 0)

func place_link(index: int, point: Vector3, tangent: Vector3, alternating: bool):
	var x := tangent.normalized()
	var z := x.cross(Vector3.UP).normalized()
	var basis := Basis(x,Vector3.UP,z)
	if alternating: basis = basis.rotated(x,PI*0.5)
	multimesh.set_instance_transform(index,Transform3D(basis.scaled_local(Vector3(1.4,1,1)),point))
