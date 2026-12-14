extends Node3D
## Temporary fixed-camera comparison model. The pilot's foot point is authoritative.
var body:MeshInstance3D
var head:MeshInstance3D
var arms:Array[MeshInstance3D]=[]
var legs:Array[MeshInstance3D]=[]
var phase:=0.0

func piece(mesh:Mesh,point:Vector3)->MeshInstance3D:
	var unit:=MeshInstance3D.new()
	unit.mesh=mesh
	unit.position=point
	add_child(unit)
	return unit

func build(parts:Dictionary):
	body=piece(parts.HikerBody,Vector3.ZERO)
	head=piece(parts.HikerHood,Vector3(0,.60,0))
	for side in [-1,1]:
		arms.append(piece(parts.HikerArm,Vector3(side*.258,.485,0)))
		legs.append(piece(parts.HikerLeg,Vector3(side*.095,.265,0)))
	scale=Vector3.ONE*.82

func aim(direction:Vector2,speed:float,dt:float):
	if direction.length_squared()>.0001:rotation.y=atan2(direction.x,direction.y)
	phase+=dt*speed*11.
	var stride=sin(phase)*speed
	for i in 2:
		var swing=stride*(i*2-1)
		legs[i].rotation.x=swing*.54
		arms[i].rotation.x=-swing*.44
		arms[i].position.y=.485+absf(stride)*.024
	body.position.y=absf(stride)*.024
	head.position.y=.60+body.position.y
	head.rotation.z=stride*.04
