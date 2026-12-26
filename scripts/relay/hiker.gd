extends Node3D
## Articulated field figure. All pose targets are local to the visual, never the simulation.
var upper:Node3D
var lower:Node3D
var hips:MeshInstance3D
const Stride=preload("res://scripts/relay/stride.gd")
var gait:Stride
var surfaces:Array[MeshInstance3D]=[]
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

func piece(mesh:Mesh,point:Vector3,parent:Node3D=null)->MeshInstance3D:
	var unit:=MeshInstance3D.new()
	unit.mesh=mesh
	unit.position=point
	if not parent:parent=upper if upper else self
	parent.add_child(unit)
	surfaces.append(unit)
	return unit

func build(parts:Dictionary,role:="Hiker"):
	var human:=role in ["Hiker","Warden","Visitor"]
	var outfit:="Warden" if role=="Visitor" else role
	if human:
		gait=Stride.new()
		upper=Node3D.new()
		lower=Node3D.new()
		upper.name="Torso"
		lower.name="Pelvis"
		add_child(upper)
		add_child(lower)
		hips=piece(parts.HikerHips if role=="Visitor" else parts[outfit+"Hips"],Vector3.UP*.7,lower)
	body=piece(parts.HikerBody if role=="Visitor" else parts[outfit+"Body"],Vector3.ZERO)
	head=piece(parts[outfit+"Hood"],Vector3(0,1.142,0))
	for side in [-1,1]:
		var arm:=piece(parts[outfit+"Arm"],Vector3(side*.237,1.056,0))
		var thigh:=piece(parts.HikerLeg if human else parts[role+"Leg"],Vector3(side*.094,.625,0),lower)
		arms.append(arm)
		legs.append(thigh)
		if human:
			sleeves.append(piece(parts[outfit+"Forearm"],arm.position+Vector3.DOWN*.25))
			shins.append(piece(parts.HikerShin,thigh.position+Vector3.DOWN*.3,lower))
			boots.append(piece(parts.HikerBoot,thigh.position+Vector3.DOWN*.5,lower))
	scale=Vector3.ONE*.89

	# 首次被挡时只切换材质。在玩家装配阶段让渲染器先准备共享着色器。
	if role=="Hiker":player_outline().get_rid()

static func player_outline()->ShaderMaterial:
	if not outline:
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
	return outline

func reveal(active:bool):
	if active==revealed:return
	revealed=active
	var overlay:=player_outline() if active else null
	for part in surfaces:part.material_overlay=overlay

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
	var pole:=Vector3(.61 if i else -.61,-1.,-.4)
	if gait.carry>0.:
		var hint:=Vector3(1.1,-.86,-.18) if i else Vector3(-.38,-1.,-.12)
		pole=pole.lerp(upper.basis.transposed()*hint,gait.carry)
	var elbow:=joint(arm.position,goal,pole,.25,PALM.length())
	arm.quaternion=Quaternion(Vector3.DOWN,arm.position.direction_to(elbow))
	fore.position=elbow
	fore.quaternion=Quaternion(PALM.normalized(),elbow.direction_to(goal))

func react(pitch:float):
	# Keep head, pack, sleeves and props in the same frame during a dodge or hit.
	var pivot:Vector3=upper.transform*Stride.WAIST
	upper.rotation.x+=pitch
	upper.position=pivot-upper.basis*Stride.WAIST
	head.rotation.x-=pitch*.22

func bend_leg(i:int,lift:float):
	var side:=1. if i else -1.
	var ankle:=boots[i].position
	var thigh:=legs[i]
	thigh.position=Vector3(side*.094+hips.position.x,.625+lift,hips.position.z)
	# A planted dodge can lower the belt while the other boot is mid-swing.
	# Limit the lifted foot before the knee folds past its minimum reach.
	ankle.y=minf(ankle.y,thigh.position.y-.105)
	boots[i].position=ankle
	var pole:=Vector3(side*.26+gait.drive.x*.25,0.,1.)
	var knee:=joint(thigh.position,ankle,pole,.3,.2)
	thigh.quaternion=Quaternion(Vector3.DOWN,thigh.position.direction_to(knee))
	shins[i].position=knee
	shins[i].quaternion=Quaternion(Vector3.DOWN,knee.direction_to(ankle))

func aim(direction:Vector2,speed:float,dt:float,travel:=Vector2.DOWN,crouch:=0.,locked:=false):
	if gait:
		gait.animate(self,direction,travel,speed,dt,crouch,locked)
		return
	if direction.length_squared()>.0001:rotation.y=atan2(direction.x,direction.y)
	phase=fmod(phase+dt*speed*10.,TAU)
	var stride:=sin(phase)*speed
	body.position.y=absf(stride)*.024
	for i in 2:
		var swing:=stride*(1. if i else -1.)
		arms[i].position.y=1.056+body.position.y
		legs[i].rotation.x=-swing*.49
		arms[i].rotation.x=swing*.32
	head.position.y=1.142+body.position.y
	head.rotation.z=stride*.04
