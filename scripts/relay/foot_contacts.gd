extends RefCounted
## 足印存在场景水平面，身体转动不会连带转动已着地的靴子。
## 所有计算在角色模型单位进行。没有把根运动写回碰撞体。
const Ankle:=.125
const Hip:=.625
const Separation:=.094
var soles:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var angles:Array[float]=[0.,0.]
var supports:Array[bool]=[true,true]
var initialized:=false
var previous_root:=Vector3.ZERO
var previous_path:=Vector3.ZERO
var moving:=false
var step_index:=-1
var step_time:=0.
var step_from:=Vector3.ZERO
var step_angle:=0.
var shift:=Vector3.ZERO
var lift:=-.044
var transfer:=0.
var braking:=0.
var push_off:=0.
var previous_speed:=0.
var dodge_time:=0.

func ready_point(side:float,carry:float)->Vector3:
	return Vector3(side*(.129+.028*carry),Ankle,-side*(.073+.024*carry))

func reset(root:Vector3,yaw:float,carry:float):
	previous_root=root
	lift=-.044
	shift=Vector3.ZERO
	transfer=0.
	push_off=0.
	braking=0.
	dodge_time=0.
	previous_speed=0.
	for i in 2:
		var side:=1. if i else -1.
		soles[i]=root+ready_point(side,carry).rotated(Vector3.UP,yaw)
		angles[i]=yaw+side*.128
		supports[i]=true
	step_index=-1
	moving=false
	initialized=true
	previous_path=Vector3.ZERO

func settle(root:Vector3,yaw:float,carry:float,dt:float):
	# 转向、刹停均为先支撑、再换脚，不将两只靴子同时吸回站姿。
	var ends:Array[Vector3]=[root+ready_point(-1.,carry).rotated(Vector3.UP,yaw),
		root+ready_point(1.,carry).rotated(Vector3.UP,yaw)]
	if step_index<0:
		var cost:=.038
		for i in 2:
			var gap:=soles[i].distance_to(ends[i])
			gap+=absf(angle_difference(angles[i],yaw+(.128 if i else -.128)))*.08
			if gap>cost:
				cost=gap
				step_index=i
		if step_index>=0:
			step_time=0.
			step_from=soles[step_index]
			step_angle=angles[step_index]
	if step_index<0:return
	var i:=step_index
	var other:=1-i
	if soles[other].y>Ankle:
		soles[other].y=move_toward(soles[other].y,Ankle,dt*1.55)
		supports[other]=soles[other].y<=Ankle
	step_time=minf(1.,step_time+dt*7.8)
	var u:=smoothstep(0.,1.,step_time)
	var arc:=sin(step_time*PI)
	var side:=1. if i else -1.
	var height:=clampf(step_from.distance_to(ends[i])*.32,.032,.094)
	soles[i]=step_from.lerp(ends[i],u)+Vector3.UP*height*arc
	angles[i]=lerp_angle(step_angle,yaw+side*.128,u)
	supports[i]=step_time>=1.
	if supports[i]:
		soles[i]=ends[i]
		step_index=-1

# 限制相对骨盆的脚速。把移动平台般的根位移先扣掉，否则冲刺时靴子会落后。
func reach_foot(i:int,goal:Vector3,root:Vector3,dt:float):
	var advance:=root-previous_root
	var stride_limit:=maxf(dt*5.4,advance.length()*1.17)
	var start:=soles[i]+advance
	soles[i]=start+(goal-start).limit_length(stride_limit)
	if soles[i].distance_squared_to(goal)>.000001:
		soles[i].y=maxf(Ankle+.019,soles[i].y)

func swing(fig,gait,root:Vector3,path:Vector3,dt:float,amount:float):
	var back:=maxf(-gait.drive.y,0.)
	var run:float=gait.run
	var speed:=clampf(gait.ground_speed/fig.scale.z,.01,11.)
	var lateral:=absf(gait.drive.x)
	var reach:float=lerpf(.128,.221,amount)+.063*run-.021*back+.019*gait.depth
	var frequency:=clampf(1.46+.126*speed+.24*run+.13*back+.12*lateral,1.48,3.17)
	var stance:=clampf(2.*reach*frequency/speed,.145,.54)
	reach=minf(reach,stance*speed/(2.*frequency))
	gait.stance=stance
	gait.reach=reach
	var distance:=root.distance_to(previous_root)
	var reversed:=previous_path.dot(path)<-.16
	if not moving or reversed:
		# 从当前脚位起步。先跨出沿运动方向靠后的那条腿。
		var first:int=0 if (soles[0]-soles[1]).dot(path)<0. else 1
		fig.phase=(stance+.09+.5*first)*TAU
		step_index=-1
	elif distance>.000001:
		# 视图可以在两个物理帧间画多次，走过的距离只结算一次。
		fig.phase=fposmod(fig.phase+TAU*frequency*distance/speed,TAU)
	previous_path=path
	var yaw:float=gait.hips_yaw
	var axis:Vector3=path.rotated(Vector3.UP,-yaw)
	var width:float=.111+.05*lateral+.028*gait.focus
	var phase:float=fig.phase/TAU
	for i in 2:
		var side:=1. if i else -1.
		var t:=fposmod(phase+i*.5,1.)
		var u:=clampf((t-stance)/(1.-stance),0.,1.)
		var air:=sin(PI*u)
		var stride:=1.-2.*t/stance if t<stance else 2.*smoothstep(0.,1.,u)-1.-.13*sin(TAU*u)
		var goal:=Vector3(side*width,Ankle,side*axis.x*.078)+axis*reach*stride
		# 横移时两腿走各自的通道，后撤的脚先抬前掌，跑动则先折膝抬跟。
		goal.x=side*maxf(.069,goal.x*side)
		var heel:=air*(1.+(.29+.16*run)*cos(u*PI))
		var toe:=air*(.62-1.24*u)*(.68+.54*run)*axis.z
		goal.y+=maxf(heel*(.082+.111*run-.022*back+.015*lateral),.18*absf(sin(toe)))
		if t>=stance:goal.y=maxf(goal.y,Ankle+.0002)
		var world:=root+goal.rotated(Vector3.UP,yaw)
		var target_angle:=yaw+side*.081+axis.x*.27
		var fixed:bool=t<stance and supports[i]
		if not fixed:
			reach_foot(i,world,root,dt)
			angles[i]=rotate_toward(angles[i],target_angle,dt*12.)
		supports[i]=t<stance and soles[i].y<=Ankle+.00001
		fig.boots[i].rotation.x=toe
	transfer=lerpf(transfer,-cos(fig.phase-PI*stance)*amount,1.-exp(-dt*24.))

func update(fig,gait,direction:Vector3,dt:float,crouch:float,twist:float):
	var root:Vector3=fig.position/fig.scale
	root.y=0.
	var yaw:float=gait.hips_yaw
	if not initialized or previous_root.distance_to(root)>.72:reset(root,yaw,gait.carry)
	var amount:=minf(1.,gait.pace)
	var path:=direction.normalized()
	var walking:bool=gait.ground_speed>.04 and path.length_squared()>.5
	var pace_delta:float=gait.pace-previous_speed
	push_off=clampf(push_off*exp(-12.*dt)+maxf(0.,pace_delta),0.,1.)
	braking=clampf(braking*exp(-11.*dt)+maxf(0.,-pace_delta),0.,1.)
	previous_speed=gait.pace
	for boot in fig.boots:boot.rotation.x=0.
	if gait.evading:
		# 闪避向一侧蹬出，前脚够地，后膝折起。
		dodge_time=minf(1.,dodge_time+dt*4.65)
		var side_axis:=path.rotated(Vector3.UP,-yaw)
		for i in 2:
			var side:=1. if i else -1.
			var lead:=side*(side_axis.x+.34*side_axis.z)>=0.
			var lunge:=lerpf(.04,.29,smoothstep(0.,1.,dodge_time)) if lead else -.24
			var pos:=Vector3(side*.15,Ankle+sin(PI*dodge_time)*(.066 if lead else .148),0.)+side_axis*lunge
			pos.x=side*maxf(.068,pos.x*side)
			reach_foot(i,root+pos.rotated(Vector3.UP,yaw),root,dt)
			angles[i]=rotate_toward(angles[i],yaw+side*.15,dt*12.)
			supports[i]=false
		step_index=-1
	else:
		dodge_time=0.
		if walking:swing(fig,gait,root,path,dt,amount)
		else:
			settle(root,yaw,gait.carry,dt)
			var support:=0. if step_index<0 else (-1. if step_index else 1.)*sin(PI*step_time)
			transfer=lerpf(transfer,support,1.-exp(-dt*17.))
	moving=walking
	previous_root=root
	var cycle:float=fig.phase-PI*gait.stance
	var load:=.5+.5*cos(2.*cycle)
	var aim:float=gait.focus
	var force:float=gait.reach_weight
	var follow:float=gait.follow
	var offset:=Vector3(.032*transfer-.023*follow,0.,.051*force+.027*follow-.018*gait.recover)
	offset+=Vector3(gait.drive.x,0,gait.drive.y)*(.024*push_off-.036*braking+.016*amount)
	shift=shift.lerp(offset,1.-exp(-20.*dt))
	var angle:float=yaw+twist
	var bias:=shift.rotated(Vector3.UP,-twist)
	var ceiling:=0.
	for i in 2:
		var side:=1. if i else -1.
		var local:Vector3=(soles[i]-root).rotated(Vector3.UP,-angle)
		var joint:=bias+Vector3(side*Separation,0.,0.)
		# 急停也要给膝盖留出弯曲空间。
		var delta:=Vector3(local.x-joint.x,0.,local.z-joint.z)
		var bounded:=delta.limit_length(.33)
		if delta.distance_squared_to(bounded)>.000001:
			local.x=joint.x+bounded.x
			local.z=joint.z+bounded.z
			local.y=maxf(local.y,Ankle+.014)
			soles[i]=root+local.rotated(Vector3.UP,angle)
			supports[i]=false
		var boot:MeshInstance3D=fig.boots[i]
		local.y=maxf(local.y,Ankle+.18*absf(sin(boot.rotation.x)))
		boot.position=local
		boot.rotation.y=angle_difference(angle,angles[i])
		ceiling=minf(ceiling,local.y+sqrt(maxf(0.,.249-bounded.length_squared()))-Hip)
	var target:float=-.038-.013*gait.carry-.020*aim-.014*amount-.015*gait.run
	target+=amount*(.022+.021*gait.run)*(.5-load)
	target-=crouch+.031*force+.023*follow+.052*braking+.022*push_off+.014*absf(transfer)
	lift=minf(ceiling,lerpf(lift,clampf(target,-.295,0.),1.-exp(-dt*28.)))
	fig.hips.position=Vector3(0,.7+lift,0)+bias
	fig.hips.rotation.z=-transfer*.065-.059*follow
