extends Node3D
## Modular field scout. The pilot's foot point is authoritative.
var body:MeshInstance3D
var head:MeshInstance3D
var arms:Array[MeshInstance3D]=[]
var legs:Array[MeshInstance3D]=[]
var phase:=0.0
var outline:ShaderMaterial
var revealed:=false

func piece(mesh:Mesh,point:Vector3)->MeshInstance3D:
	var unit:=MeshInstance3D.new()
	unit.mesh=mesh
	unit.position=point
	add_child(unit)
	return unit

func build(parts:Dictionary):
	body=piece(parts.HikerBody,Vector3.ZERO)
	head=piece(parts.HikerHood,Vector3(0,1.142,0))
	for side in [-1,1]:
		arms.append(piece(parts.HikerArm,Vector3(side*.248,1.056,0)))
		legs.append(piece(parts.HikerLeg,Vector3(side*.094,.625,0)))
	scale=Vector3.ONE*.89
	outline=ShaderMaterial.new()
	var shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded,depth_test_disabled,depth_draw_never;
void fragment() {
	ALBEDO = mix(COLOR.rgb,vec3(.75,.56,.21),.27);
	ALPHA=.47;
}"""
	outline.shader=shader
	outline.render_priority=60

func reveal(active:bool):
	if active==revealed:return
	revealed=active
	for part in get_children():part.material_overlay=outline if active else null

func aim(direction:Vector2,speed:float,dt:float):
	if direction.length_squared()>.0001:rotation.y=atan2(direction.x,direction.y)
	phase+=dt*speed*11.
	var stride=sin(phase)*speed
	for i in 2:
		var swing=stride*(i*2-1)
		legs[i].rotation.x=swing*.49
		arms[i].rotation.x=-swing*.32
		arms[i].position.y=1.056+absf(stride)*.024
	body.position.y=absf(stride)*.024
	head.position.y=1.142+body.position.y
	head.rotation.z=stride*.04
