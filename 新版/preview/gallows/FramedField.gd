extends "res://preview/gallows/WaylayField.gd"

func landmarks(board):
	super.landmarks(board)
	board.soil.set_shader_parameter("raised_banks",variant == 0)

# Match earth.gdshader so the turf and roots sit on the raised lip.
# Leave the two road mouths, tent floor and sunken carcass undisturbed.
func ground(p:Vector2) -> Vector3:
	var foot := super.ground(p)
	if variant == 0 and margin(p)>.22:
		var shoulder := smoothstep(.22,1.52,margin(p))
		var opening := smoothstep(.72,2.35,absf(p.y+.32*p.x))
		var hollow := smoothstep(1.8,3.9,p.distance_to(Vector2(1.56,6.83)))
		var camp := smoothstep(2.8,4.1,p.distance_to(Vector2(10.26,-2.19)))
		foot.y += shoulder*opening*hollow*camp*(.245+.055*sin(p.x*1.7+p.y))
	return foot

func scatter():
	super.scatter()
	if variant!=0: return
	var saved := rng.state
	rng.seed = 827
	# Long axes follow the rim. Break each shelf into a high shoulder,
	# small slips and pockets of straw instead of lining up loose stones.
	for run in [
		Vector4(-3.45,-6.27,-.74,-5.78),Vector4(-.15,-6.48,3.26,-6.11),
		Vector4(4.23,-6.03,6.44,-5.91),Vector4(7.98,-5.61,8.16,-4.37),
		Vector4(8.37,-.69,7.89,1.94),Vector4(8.14,3.47,7.66,5.23),
		Vector4(6.88,5.98,4.43,6.25),Vector4(-.36,6.16,-3.84,5.85),
		Vector4(-4.7,6.06,-6.18,5.92),Vector4(-8.48,5.05,-8.34,4.05),
		Vector4(-8.35,1.32,-7.97,-.86),Vector4(-8.17,-1.68,-8.44,-4.37)]:
		shelf(Vector2(run.x,run.y),Vector2(run.z,run.w))
	# Low broken shelf behind the exposed ribs.
	shelf(Vector2(-.31,6.04),Vector2(2.12,5.73),.78)
	shelf(Vector2(2.28,5.80),Vector2(4.34,5.89),.71)
	shelf(Vector2(1.19,6.08),Vector2(3.34,6.02),.93)
	# A broken trunk rounds the near corner, with a short snapped fork.
	var a := ground(Vector2(-8.18,3.02))+Vector3.UP*.13
	var b := ground(Vector2(-7.82,3.86))+Vector3.UP*.20
	var c := ground(Vector2(-7.56,4.52))+Vector3.UP*.14
	var d := ground(Vector2(-6.86,5.37))+Vector3.UP*.09
	var frame := Transform3D.IDENTITY
	limb(frame,[a,b,c,d,ground(Vector2(-5.96,5.41))],.255,.046)
	limb(frame,[b,b+Vector3(-.13,.33,.25),b+Vector3(-.02,.50,.47)],.123,.049)
	limb(frame,[c,c+Vector3(-.23,.24,.13),c+Vector3(-.42,.27,.44)],.094,.022)
	limb(frame,[a,a+Vector3(-.27,.13,-.18),ground(Vector2(-8.82,2.89))],.123,.037)
	outer_heath()
	rng.state = saved

func outer_heath():
	# Overlap the old scatter limit at z=-11. The low camera sees farther
	# behind the oak, so thin the cover gradually across the second bank.
	for patch in [
		Vector4(-7.8,-10.7,2.0,1.5),Vector4(-5.7,-13.8,2.3,1.25),
		Vector4(-2.4,-12.0,2.1,1.55),Vector4(.8,-13.1,2.7,1.3),
		Vector4(-3.1,-16.0,3.3,1.65),Vector4(-.4,-18.8,3.1,1.55),
		Vector4(3.3,-16.0,2.7,1.3),Vector4(3.6,-21.2,3.9,1.55),
		Vector4(-3.6,-22.4,2.7,2.5),Vector4(.2,-25.4,3.9,2.2)]:
		var deep:bool = patch.y < -17
		for i in (25 if deep else 49):
			var p := Vector2(patch.x+patch.z*rng.randfn()*.72,patch.y+patch.w*rng.randfn()*.72)
			if p.y> -9.1: continue
			var tint := Color("665844").lerp(Color("968462"),rng.randf())
			var height := rng.randf_range(.16,.37)*(.72 if p.x< -2 and p.y> -16 else .91)
			for j in 4:
				var q := p+Vector2(rng.randfn()*.29,rng.randfn()*.17)
				tuft(q,height*rng.randf_range(.7,1.15),tint)
	for ledge in [Vector3(-7.42,-11.63,.48),Vector3(-2.31,-13.32,.56),
			Vector3(-1.63,-13.03,.35),Vector3(-5.92,-16.45,.38),
			Vector3(1.81,-17.85,.57),Vector3(-1.32,-20.71,.41),Vector3(4.77,-22.6,.53)]:
		outcrop(Vector2(ledge.x,ledge.y),ledge.z)

	for i in 86:
		var q := Vector2(-5.93+rng.randfn()*1.13,-18.7+rng.randfn()*1.56)
		tuft(q,rng.randf_range(.18,.33),Color("77664e"))

func shelf(a:Vector2,b:Vector2,relief:=1.0):
	var axis := a.direction_to(b)
	var across := axis.orthogonal()
	var span := a.distance_to(b)
	var offset := .0
	var cuts := [[.39,.28,.19,.14],[.13,.32,.43,.12],[.21,.48,.31],[.3,.18,.12,.4]]
	for fraction:float in cuts[rng.randi_range(0,cuts.size()-1)]:
		var half := fraction*span*.5
		var p := a+axis*(offset+half)+across*rng.randf_range(-.22,.22)
		var width := minf(half*.52+.11,margin(p)*.69)
		var height := width*rng.randf_range(.75,1.14)*relief
		var heading := axis.rotated(rng.randf_range(-.4,.4))
		stone_origin = ground(p)
		var peak := stone_origin+Vector3(heading.x*.12,height,heading.y*.12)
		var base := PackedVector3Array()
		var rim := PackedVector3Array()
		for i in 7:
			var angle := i*TAU/7
			var q := heading*half*1.32*cos(angle)-heading.orthogonal()*width*sin(angle)
			q *= rng.randf_range(.84,1.13)
			var radial := Vector3(q.x,0,q.y)
			base.append(stone_origin+radial-Vector3.UP*.31)
			rim.append(peak+radial*.85-Vector3.UP*height*rng.randf_range(.08,.32))
		stone_faces(peak,base,rim,width)
		for i in 13:
			var q := p+axis*rng.randf_range(-half,half)+across*width*rng.randf_range(.81,1.45)*(-1 if i%2 else 1)
			if margin(q)<.25: continue
			if i%4==0: stone(q,width*rng.randf_range(.26,.54))
			else: tuft(q,rng.randf_range(.19,.42),Color("96845e"))
		offset += half*2
