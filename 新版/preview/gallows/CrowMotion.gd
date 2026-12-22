extends Node3D

var anchor: Vector3
var facing: int
var size_factor: float
var role: int
var clock := 0.0

func configure(side:int,index:int,scale_factor:float):
	set_process(true)
	anchor = position
	facing = side
	role = index
	size_factor = scale_factor
	clock = [0.0, 4.2, 10.0][index]

func pulse(t:float,hold:float) -> float:
	return smoothstep(0.0,.42,t)*(1.0-smoothstep(hold,hold+.48,t))

func _process(delta):
	clock = fmod(clock+delta,16.4+role*1.83)
	var glance := .94*pulse(clock-.9,1.55)-.58*pulse(clock-10.7,1.14)
	var groom := pulse(clock-4.9,2.12)
	var stroke := .5+.5*sin((clock-5.3)*9.2)
	var dip := groom*(.47+.42*stroke)
	var peck := 0.0
	if role==1:
		peck = .2+.73*pulse(clock-12.9,1.6)*pow(sin(clock*5.1),4)
	# Turn over the near shoulder, then draw the beak down along the wing.
	var yaw := glance+groom*2.34
	basis = Basis(Vector3.UP,-facing*yaw)*Basis(Vector3.BACK,-facing*(dip+peck))
	position = anchor+size_factor*Vector3(-facing*.112*groom,-.026*peck-.016*dip,.047*groom)
