extends RefCounted
## Human gait in the actor's horizontal plane. The simulation supplies actual
## travel and facing. Pelvis rotation and foot placement never move the actor.
const HIP_Y:=.625
const ANKLE_Y:=.125
const WAIST:=Vector3(0,.685,0)
const TURN_START:=.66
var initialized:=false
var heading:=0.
var hips_yaw:=0.
var pivoting:=false
var pivot:=0.
var pivot_sign:=1.
var drive:=Vector2.ZERO
var pace:=0.
var depth:=0.
var run:=0.
var breath:=0.
var sway:=0.
var push:=0.
var turn:=0.
var gaze:=0.
var braced:=false
var carry:=0.
var raise_progress:=0.
var focus:=0.
var tuck:=0.
var run_lowering:=0.

# Keep the visual pose separate from the instantaneous aim / action lock.
func hold(active:bool,aiming:bool,lowered:bool,dt:float):
	var weight:=1. if active else 0.
	carry=move_toward(carry,weight,dt*8.) if initialized else weight
	var lift:=1. if active and aiming and not lowered else 0.
	raise_progress=move_toward(raise_progress,lift,dt*6.8) if initialized else lift
	focus=smoothstep(0.,1.,raise_progress)
	var target:=1. if active and lowered else 0.
	tuck=move_toward(tuck,target,dt*10.) if initialized else target

func orient(fig,face:Vector2,travel:Vector2,speed:float,dt:float,locked:bool):
	braced=locked
	var desired:=atan2(face.x,face.y) if face.length_squared()>.0001 else heading
	if not initialized:
		heading=desired
		hips_yaw=desired+carry*.22
		initialized=true
	var change:=angle_difference(heading,desired)
	# The eyes lead, shoulders follow, then the planted feet take a step.
	heading=desired if locked else rotate_toward(heading,desired,dt*17.)
	gaze=clampf(angle_difference(heading,desired)*.53,-.46,.46)
	turn=lerpf(turn,clampf(change*2.,-1.,1.),1.-exp(-dt*15.))
	fig.rotation.y=heading
	var target:=heading+carry*.22
	var moving:=speed>.04 and travel.length_squared()>.001
	if moving:
		# Bias the belt towards the path on a diagonal, but backpedal when
		# travelling away from the gaze. Never spin 180 degrees to walk back.
		var path_angle:=atan2(travel.x,absf(travel.y))
		var backing:=smoothstep(.02,.78,-travel.y)
		target=heading+clampf(path_angle,-1.04,1.04)*lerpf(1.,-.88,backing)
		pivoting=false
	elif absf(angle_difference(hips_yaw,heading))>TURN_START:
		pivoting=true
	var gap:=angle_difference(hips_yaw,target)
	if pivoting and absf(gap)<.025:pivoting=false
	if pivoting:pivot_sign=signf(gap)
	pivot=move_toward(pivot,1. if pivoting else 0.,dt*9.)
	if moving or pivoting:
		hips_yaw=rotate_toward(hips_yaw,target,dt*(8.6 if moving else 10.))
	# A hard turn may need a catch-up step even during a short attack.
	var twist:=clampf(angle_difference(heading,hips_yaw),-1.34,1.34)
	hips_yaw=heading+twist
	var local:=travel.rotated(hips_yaw-desired) if moving else Vector2.ZERO
	drive=drive.lerp(local,1.-exp(-dt*22.))
	pace=move_toward(pace,speed if moving else 0.,dt*11.)
	run=move_toward(run,clampf((pace-1.)/.46,0.,1.),dt*9.)
	# Keep the prop from snapping up and down on successive sprint frames.
	run_lowering=move_toward(run_lowering,0. if braced else run,dt*9.)
	breath=fmod(breath+dt*2.64,TAU)

func ankle(fig,i:int,t:float)->float:
	var side:=1. if i else -1.
	var forward:=drive.y
	var back:=maxf(-forward,0.)
	var lateral:=absf(drive.x)
	var amount:=minf(1.,pace)
	var reach:=amount*(.269+.044*run-.012*back+.019*depth)
	# Stance travels across the ground at almost constant speed. During
	# recovery the heel folds up early, then reaches forward for contact.
	var swing:=maxf(0.,(t-.5)*2.)
	var arc:=sin(swing*PI)
	var sweep:=1.-4.*t
	var stride:=sweep*(1.15-.15*sweep*sweep) if t<.5 else smoothstep(0.,1.,swing)*2.-1.
	var turn_step:=pivot*pivot_sign*side
	var planted:=carry*(1.-amount)
	var width:=.108+amount*.023+lateral*amount*.037+planted*.034
	var x:=side*width+drive.x*reach*.90*stride
	var z:=forward*reach*stride+side*(drive.x*.046*amount-planted*.07)
	x=side*maxf(.081,x*side)
	z-=turn_step*.10*stride
	var height:=arc*(amount*(.096+run*.077-back*.026)+pivot*.081)
	height+=arc*(1.-swing)*run*.045
	var toe:=arc*((.48-.84*swing)*forward*(.65+run)+.12*lateral)*amount
	var boot:MeshInstance3D=fig.boots[i]
	boot.rotation=Vector3(toe,side*.075+drive.x*.19*amount+turn_step*arc*.37,0.)
	boot.position=Vector3(x,ANKLE_Y+height,z)
	var dx:=x-side*.094
	return boot.position.y+sqrt(maxf(0.,.25-dx*dx-z*z))-HIP_Y

func animate(fig,face:Vector2,travel:Vector2,speed:float,dt:float,crouch:float,locked:bool):
	orient(fig,face,travel,speed,dt,locked)
	var amount:=minf(1.,pace)
	var cadence:=amount*(13.6+run*4.7+absf(drive.x)*1.95+maxf(-drive.y,0.)*.94+depth*2.4)
	fig.phase=fposmod(fig.phase+dt*maxf(cadence,pivot*20.),TAU)
	var cycle:float=fig.phase/TAU
	var left:=ankle(fig,0,cycle)
	var right:=ankle(fig,1,fposmod(cycle+.5,1.))
	var cross_step:=cos(fig.phase)
	var transfer:=sin(fig.phase)
	var contact:=cross_step*cross_step
	var shift:=amount+.58*pivot
	var compression:float=minf(left,right)-crouch-.014-.024*shift*(1.-contact)
	var lift:=clampf(compression-.018*carry-.023*focus,-.31,0.)
	var twist:=cross_step*amount*(.106+.052*run)*drive.y
	fig.lower.rotation.y=angle_difference(heading,hips_yaw)+twist
	fig.hips.position.y=.7+lift
	fig.hips.rotation.z=transfer*shift*.066
	for i in 2:
		fig.bend_leg(i,lift)
	# The spine pivots at the belt. Shoulder counter-rotation and load
	# transfer remain visible even when both hands are on the carried prop.
	var side_bend:float=drive.x*amount*(.12+.065*run)
	var lean:float=drive.y*amount*(.076+.154*run)
	var weight:=transfer*shift
	# Fade the shoulder offset on a cross-body step so the spine does not
	# twist through the belt. The planted feet still turn on their own clock.
	var across:=smoothstep(-1.12,-.36,fig.lower.rotation.y)
	var angle:float=(.57*carry+.16*focus)*(1.-.57*tuck-.36*run)*(.48+.52*across)
	var pitch:=.035+lean+contact*.027*amount+.045*carry+.062*focus
	var yaw:float=angle-twist*(.57-.31*focus)+turn*.086
	var bank:float=weight*.038-side_bend-turn*.092+.042*carry
	var spine:Node3D=fig.upper
	spine.rotation=Vector3(pitch,yaw,bank)
	var center:=Vector3(-weight*.024,lift+.006*sin(breath),0.)
	spine.position=center+WAIST-spine.basis*WAIST
	fig.head.basis=spine.basis.transposed()*Basis.from_euler(Vector3(pitch*.55,gaze+.2*(yaw-angle),bank*.38-.112*focus))
	fig.head.position=Vector3(0,1.142,0)+spine.basis.transposed()*Vector3(.022*focus,-.026*focus,.044*focus)
	push=amount*drive.y*cross_step
	sway=weight
	for i in 2:
		var side:=1. if i else -1.
		var arm:MeshInstance3D=fig.arms[i]
		var elbow:MeshInstance3D=fig.sleeves[i]
		var pump:=push*side
		arm.rotation=Vector3(.12+pump*(.53+.38*run),0.,side*.078+drive.x*cross_step*amount*.17)
		elbow.position=arm.transform*(Vector3.DOWN*.25)
		elbow.rotation=Vector3(arm.rotation.x-.29-.62*run-.18*absf(pump),0.,arm.rotation.z)
