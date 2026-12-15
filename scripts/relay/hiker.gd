extends Node3D
## Articulated field figure. All pose targets are local to the visual, never the simulation.
var body:MeshInstance3D
var head:MeshInstance3D
var arms:Array[MeshInstance3D]=[]
var sleeves:Array[MeshInstance3D]=[]
var legs:Array[MeshInstance3D]=[]
var shins:Array[MeshInstance3D]=[]
var boots:Array[MeshInstance3D]=[]
var phase:=0.0
static var outline:ShaderMaterial
var revealed:=false

func piece(mesh:Mesh,point:Vector3)->MeshInstance3D:
	var unit:=MeshInstance3D.new()
	unit.mesh=mesh
	unit.position=point
	add_child(unit)
	return unit

func build(parts:Dictionary,role:="Hiker"):
	var human:=role in ["Hiker","Warden","Visitor"]
	var outfit:="Warden" if role=="Visitor" else role
	body=piece(parts.HikerBody if role=="Visitor" else parts[outfit+"Body"],Vector3.ZERO)
	head=piece(parts[outfit+"Hood"],Vector3(0,1.142,0))
	for side in [-1,1]:
		var arm:=piece(parts[outfit+"Arm"],Vector3(side*.237,1.056,0))
		var thigh:=piece(parts.HikerLeg if human else parts[role+"Leg"],Vector3(side*.094,.625,0))
		arms.append(arm)
		legs.append(thigh)
		if human:
			sleeves.append(piece(parts[outfit+"Forearm"],arm.position+Vector3.DOWN*.25))
			shins.append(piece(parts.HikerShin,thigh.position+Vector3.DOWN*.3))
			boots.append(piece(parts.HikerBoot,thigh.position+Vector3.DOWN*.5))
	scale=Vector3.ONE*.89

func reveal(active:bool):
	if active==revealed:return
	if active and not outline:
		outline=ShaderMaterial.new()
		var shader=Shader.new()
		shader.code="""shader_type spatial;
render_mode unshaded,depth_test_disabled,depth_draw_never;
void fragment() {
	ALBEDO = mix(COLOR.rgb,vec3(.61,.41,.155),.21);
	ALPHA=.145 + .18 * (1.0 - abs(dot(NORMAL, VIEW)));
}"""
		outline.shader=shader
		outline.render_priority=60
	revealed=active
	for part in get_children():part.material_overlay=outline if active else null

# Closed-form two-bone placement. Clamp the reach so a missed target never stretches a limb.
func joint(a:Vector3,b:Vector3,pole:Vector3,upper:float,lower:float)->Vector3:
	var axis:=a.direction_to(b)
	var reach:=clampf(a.distance_to(b),absf(upper-lower)+.001,upper+lower)
	var along:=(reach*reach+upper*upper-lower*lower)/(2.*reach)
	return a+axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,upper*upper-along*along))

const PALM=Vector3(0,-.2125,.0625)
func grasp(i:int,goal:Vector3):
	var arm:=arms[i]
	var fore:=sleeves[i]
	var elbow:=joint(arm.position,goal,Vector3(.61 if i else -.61,-1.,-.4),.25,PALM.length())
	arm.quaternion=Quaternion(Vector3.DOWN,arm.position.direction_to(elbow))
	fore.position=elbow
	fore.quaternion=Quaternion(PALM.normalized(),elbow.direction_to(goal))

func walk(i:int,pace:float,travel:Vector2,lift:float):
	var sign_x:=1. if i else -1.
	var lateral:=sign_x*maxf(-.018,sign_x*travel.x*pace)
	var ankle:=Vector3(sign_x*.094+lateral,.125+lift,travel.y*pace)
	var thigh:=legs[i]
	thigh.position.y=.625+body.position.y
	var knee:=joint(thigh.position,ankle,Vector3(sign_x*.25,0.,1.),.3,.2)
	thigh.quaternion=Quaternion(Vector3.DOWN,thigh.position.direction_to(knee))
	shins[i].position=knee
	shins[i].quaternion=Quaternion(Vector3.DOWN,knee.direction_to(ankle))
	boots[i].position=ankle

func aim(direction:Vector2,speed:float,dt:float,travel:=Vector2.DOWN,crouch:=0.):
	if direction.length_squared()>.0001:rotation.y=atan2(direction.x,direction.y)
	var human:=not boots.is_empty()
	# Lengthen the stride before increasing cadence on a run. Preserve the
	# stance phase while reversing or sidestepping with a fixed facing.
	var cadence:=minf(speed,1.)*12.2+maxf(speed-1.,0.)*6. if human else speed*10.
	phase=fmod(phase+dt*cadence,TAU)
	var stride:=sin(phase)*speed
	# Lower the hips at full extension. The planted boot stays on the ground.
	var step:=stride*.184
	body.position.y=(-.5+sqrt(maxf(0.,.25-step*step))-crouch) if human else absf(stride)*.024
	for i in 2:
		var side:=1. if i else -1.
		var swing:=stride*side
		arms[i].position.y=1.056+body.position.y
		if human:
			walk(i,step*side,travel,maxf(0.,cos(phase)*side)*speed*.074)
			arms[i].rotation=Vector3(swing*.33+.07,0,0)
			sleeves[i].position=arms[i].transform*(Vector3.DOWN*.25)
			sleeves[i].rotation=Vector3(arms[i].rotation.x-.12,0,0)
		else:
			legs[i].rotation.x=-swing*.49
			arms[i].rotation.x=swing*.32
	head.position.y=1.142+body.position.y
	head.rotation.z=stride*.04
