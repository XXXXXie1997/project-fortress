extends SceneTree
## 按真实角色缩放推进根节点，直接量靴子、膝关节和骨盆的世界变换。
const Figure=preload("res://scripts/relay/hiker.gd")
const Crew=preload("res://scripts/relay/people.gd")
const Blocks=preload("res://assets/runtime/relay/blocks.glb")
var parts:={}
var samples:=0
var worst_slip:=0.
var worst_jump:=0.
var least_clearance:=1.
var ankle_error:=0.

func _initialize():
	call_deferred("run")

func run():
	for source in [Blocks,Crew.Library]:
		var scene=source.instantiate()
		for part in scene.get_children():
			if part is MeshInstance3D:parts[part.name]=part.mesh
		scene.free()
	for hz in [30,60,120]:
		for d in 8:
			var path:=Vector2.DOWN.rotated(d*PI/4.)
			travel(hz,path,.6)
			travel(hz,path,1.)
			travel(hz,path,1.46)
		pivot(hz)
		duplicate_render(hz)
		print("MOTION ",hz," samples=",samples," slip=",worst_slip," jump=",worst_jump,
			" floor=",least_clearance," ankle=",ankle_error)
		assert(worst_slip<.0001 and worst_jump<.014)
		assert(least_clearance>-.0001 and ankle_error<.001)
	print("RELAY_MOTION_PASS")
	quit()

func new_rig():
	var fig=Figure.new()
	root.add_child(fig)
	fig.build(parts)
	fig.position=Vector3(23,0,31)
	return fig

func planted(boot:MeshInstance3D)->bool:
	return boot.position.y<=.12501 and absf(boot.rotation.x)<.0001

func joint_check(fig,i:int):
	var boot:MeshInstance3D=fig.boots[i]
	least_clearance=minf(least_clearance,(boot.global_transform*boot.mesh.get_aabb()).position.y)
	var ankle:Vector3=fig.shins[i].global_transform*Vector3(0,-.2,0)
	ankle_error=maxf(ankle_error,ankle.distance_to(boot.global_position))
	samples+=1

func travel(hz:int,path:Vector2,pace:float):
	var fig=new_rig()
	var dt:=1./hz
	var focus:=pace<1.
	var stance_times:=[0,0]
	var air_times:=[0,0]
	var load_min:=1.
	var load_max:=-1.
	var depth:=absf(path.x)
	var rate:float=180.*(1.65 if pace>1. else pace)*(1.+depth)/(48.*sqrt(2.))
	fig.gait.depth=depth
	for frame in 3*hz:
		var speed:=pace if frame<2*hz else 0.
		var direction:=path if frame<hz else -path
		var velocity:=direction*rate if speed>0. else Vector2.ZERO
		var old:=[fig.boots[0].global_position,fig.boots[1].global_position]
		var grounded:=[planted(fig.boots[0]),planted(fig.boots[1])]
		var previous:Vector3=fig.position
		fig.position+=Vector3(velocity.x,0.,velocity.y)*dt
		fig.gait.ground_speed=velocity.length()
		fig.gait.hold(true,focus,false,dt)
		fig.aim(Vector2.DOWN,speed,dt,direction if speed>0. else Vector2.ZERO,0.,focus)
		for i in 2:
			var boot:MeshInstance3D=fig.boots[i]
			joint_check(fig,i)
			if frame==0:continue
			if planted(boot) and grounded[i]:
				worst_slip=maxf(worst_slip,old[i].distance_to(boot.global_position))
			# 人物相对脚位一帧的改变量，扣除根位移和最大允许摆速。
			var change:Vector3=(boot.global_position-fig.position)-(old[i]-previous)
			worst_jump=maxf(worst_jump,change.length()-dt*maxf(5.,1.18*velocity.length()))
			if frame>hz/4 and frame<2*hz:
				if planted(boot):stance_times[i]+=1
				if boot.position.y>.174:air_times[i]+=1
				load_min=minf(load_min,fig.hips.position.x)
				load_max=maxf(load_max,fig.hips.position.x)
			if frame>2.45*hz:assert(planted(boot))
	assert(stance_times.min()>.12*hz and air_times.min()>.21*hz)
	assert(load_max-load_min>.017)
	fig.free()

func pivot(hz:int):
	var dt:=1./hz
	var fig=new_rig()
	fig.gait.ground_speed=0.
	var planted_frames:=0
	var steps:=[0,0]
	for frame in 2*hz:
		var old:=[fig.boots[0].global_position,fig.boots[1].global_position]
		var prev:=[planted(fig.boots[0]),planted(fig.boots[1])]
		var yaw:=2.7*smoothstep(.15,.45,frame*dt)
		fig.gait.hold(true,true,false,dt)
		fig.aim(Vector2(sin(yaw),cos(yaw)),0.,dt,Vector2.ZERO,0.,true)
		assert(absf(angle_difference(fig.rotation.y,yaw))<.0001)
		var support:=false
		for i in 2:
			var boot:MeshInstance3D=fig.boots[i]
			joint_check(fig,i)
			if not planted(boot):steps[i]+=1
			elif prev[i] and old[i].distance_to(boot.global_position)<.0001:support=true
		if frame>0 and support:planted_frames+=1
		if frame>hz:
			assert(planted(fig.boots[0]) and planted(fig.boots[1]))
	assert(steps.min()>0 and planted_frames>1.88*hz)
	fig.free()

# 两个绘制帧共享一次物理位移时，支撑足和相位均不可二次前进。
func duplicate_render(hz:int):
	var fig=new_rig()
	var delta:=.5/hz
	fig.gait.ground_speed=3.
	var fixed_count:=0
	for frame in hz*2:
		fig.position.z+=3./hz
		fig.aim(Vector2.DOWN,1.,delta)
		var old:=[fig.boots[0].global_position,fig.boots[1].global_position]
		var prev:=[planted(fig.boots[0]),planted(fig.boots[1])]
		var phase:float=fig.phase
		fig.aim(Vector2.DOWN,1.,delta)
		assert(is_equal_approx(fig.phase,phase))
		for i in 2:
			if frame>hz/2 and prev[i] and planted(fig.boots[i]):
				assert(old[i].distance_to(fig.boots[i].global_position)<.0001)
				fixed_count+=1
	assert(fixed_count>hz*.4)
	fig.free()
