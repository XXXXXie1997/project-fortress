extends SceneTree
## Check the exported pivots in the actual actor library, independently of pathfinding.
const Figure=preload("res://scripts/relay/hiker.gd")
const Crew=preload("res://scripts/relay/people.gd")
const Blocks=preload("res://assets/runtime/relay/blocks.glb")

func _initialize():
	call_deferred("run")

func run():
	var parts:={}
	for source in [Blocks,Crew.Library]:
		var scene=source.instantiate()
		for part in scene.get_children():
			if part is MeshInstance3D:parts[part.name]=part.mesh
		scene.free()
	var crew=Crew.new()
	var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/content/items.json"))
	var count:=0
	for key in book.items:
		if book.items[key].category in ["melee","ranged"]:
			assert(Crew.Gear.has(key))
			assert(parts.has("Carry"+str(Crew.Gear[key])))
			count+=1
	var poses:=0
	for role in ["Hiker","Warden","Visitor"]+Crew.Roles.values():
		var actor=Figure.new()
		root.add_child(actor)
		actor.build(parts,role)
		var human:bool=role in ["Hiker","Warden","Visitor"]
		assert((actor.boots.size()==2)==human)
		var prop=actor.piece(parts.Carry0,Vector3.ZERO)
		for i in 16:
			var face:=Vector2.from_angle(i*PI/8.)
			for travel in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:
				for pace in [0.,1.,1.46]:
					actor.aim(face,pace,.041,travel)
					assert(actor.position.is_zero_approx())
					if human:
						crew.pose_gear(actor,prop,false)
						verify_feet(actor)
						for k in 2:
							var grip:Vector3=Crew.GRIPS[k]
							var hand:Vector3=actor.sleeves[k].transform*Figure.PALM
							assert(hand.distance_to(prop.transform*grip)<.001)
						actor.aim(face,pace,0.,travel,.22)
						verify_feet(actor)
						crew.pose_gear(actor,prop,true,.72,1.)
					for piece in actor.get_children():assert(piece.transform.is_finite())
					poses+=1
		actor.free()
	for fps in [30,60,120]:
		verify_locomotion(parts,crew,fps)
		verify_support(parts,fps)
		verify_two_handed(parts,crew,fps)
	print("RELAY_RIG_CONTACT_PASS poses=",poses," equipment=",count)
	quit()

# Measure world-space slide while the same boot remains on the ground.
func verify_support(parts:Dictionary,fps:int):
	var dt:=1./fps
	for depth in [0.,1.]:
		for speed in [1.,1.46]:
			var worst:=0.
			for travel in [Vector2.DOWN,Vector2.UP]:
				var fig=Figure.new()
				root.add_child(fig)
				fig.build(parts)
				fig.gait.depth=depth
				var rate:float=180.*(1.65 if speed>1. else speed)*(1.+depth)/(48.*sqrt(2.))
				fig.gait.ground_speed=rate
				var slip:=0.
				var distance:=0.
				for tick in fps*3:
					var boot:Node3D=fig.boots[0]
					var old:=boot.global_position
					var grounded:=boot.position.y<=.12501
					fig.position.z+=travel.y*dt*rate
					fig.aim(Vector2.DOWN,speed,dt,travel)
					assert((boot.transform*boot.mesh.get_aabb()).position.y>-.001)
					var ankle:Vector3=fig.shins[0].global_transform*Vector3(0,-.2,0)
					assert(ankle.distance_to(boot.global_position)<.001)
					if tick>=fps/2 and grounded and boot.position.y<=.12501:
						distance+=rate*dt
						slip+=old.distance_to(boot.global_position)
				assert(distance>rate*.18)
				worst=maxf(worst,slip/distance)
				fig.free()
			print("SUPPORT ",fps," depth=",depth," pace=",speed," slide=",worst)
			assert(worst<.08)

func verify_feet(actor):
	var planted:=false
	for i in 2:
		var sole:float=actor.boots[i].position.y+actor.boots[i].mesh.get_aabb().position.y
		assert(sole>-.001)
		if absf(sole)<.001:planted=true
		var knee:Vector3=actor.legs[i].transform*Vector3(0,-.3,0)
		var ankle:Vector3=actor.shins[i].transform*Vector3(0,-.2,0)
		assert(knee.distance_to(actor.shins[i].position)<.001)
		assert(ankle.distance_to(actor.boots[i].position)<.001)
	assert(planted and actor.boots[0].position.x+.14<actor.boots[1].position.x)

func verify_locomotion(parts:Dictionary,crew,fps:int):
	var fig=Figure.new()
	root.add_child(fig)
	fig.build(parts)
	var prop=fig.piece(parts.Carry0,Vector3.ZERO)
	assert(fig.hips.get_parent()==fig.lower and fig.body.get_parent()==fig.upper)
	assert(fig.lower!=fig.upper and prop.get_parent()==fig.upper)
	var dt:=1./fps
	fig.aim(Vector2.DOWN,0.,dt)
	var foot:Vector3=fig.boots[0].global_position
	for step in fps/3:fig.aim(Vector2(.4,1.).normalized(),0.,dt)
	assert(fig.boots[0].global_position.distance_to(foot)<.0001)
	assert(fig.body.global_rotation.y>.31)
	var pivot_height:=0.
	for step in fps:
		fig.aim(Vector2(-.25,-1.).normalized(),0.,dt)
		for boot in fig.boots:pivot_height=maxf(pivot_height,boot.position.y-.125)
	assert(pivot_height>.05 and not fig.gait.pivoting)
	assert(absf(angle_difference(fig.lower.global_rotation.y,fig.rotation.y))<.04)
	var samples:=0
	var clearance:=INF
	var slip:=0.
	var swing_error:=0.
	var height:={}
	for travel in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2(1,-1).normalized()]:
		for speed in [1.,1.46]:
			var peak:=0.
			for step in fps:
				var face:=Vector2.DOWN
				fig.aim(face,speed,dt,travel,0.,true)
				crew.pose_gear(fig,prop,false)
				var ground:=INF
				for i in 2:
					var boot:MeshInstance3D=fig.boots[i]
					var sole:float=(boot.transform*boot.mesh.get_aabb()).position.y
					ground=minf(sole,ground)
					peak=maxf(peak,boot.position.y-.125)
					var grip:Vector3=Crew.GRIPS[i]
					var hand:Vector3=fig.sleeves[i].global_transform*Figure.PALM
					slip=maxf(slip,hand.distance_to(prop.global_transform*grip))
					var knee:Vector3=fig.legs[i].global_transform*Vector3(0,-.3,0)
					var ankle:Vector3=fig.shins[i].global_transform*Vector3(0,-.2,0)
					assert(knee.distance_to(fig.shins[i].global_position)<.001)
					assert(ankle.distance_to(boot.global_position)<.001)
				clearance=minf(clearance,ground)
				for kick in [0.,.65,1.29]:
					crew.pose_gear(fig,prop,true,kick)
					var palm:Vector3=fig.sleeves[1].global_transform*Figure.PALM
					swing_error=maxf(swing_error,palm.distance_to(prop.global_position))
				assert(ground<.001 and fig.position.is_zero_approx())
				if step>fps/2:
					if travel==Vector2.UP:assert(fig.gait.drive.y<-.95)
					if absf(travel.x)>.99:
						assert(signf(fig.lower.global_rotation.y)==signf(travel.x))
						assert(absf(angle_difference(fig.lower.global_rotation.y,fig.upper.global_rotation.y))>.8)
				samples+=1
			if travel==Vector2.DOWN:height[speed]=peak
	assert(height[1.46]>height[1.]+.05)
	print("STRIDE_METRICS ",fps," samples=",samples," clearance=",clearance," grip=",slip," pivot=",pivot_height," swing_error=",swing_error)
	assert(clearance>-.001 and slip<.001 and swing_error<.001)
	fig.free()
	print("STRIDE_PASS ",fps)

func verify_two_handed(parts:Dictionary,crew,fps:int):
	var dt:=1./fps
	var worst:=0.
	var height_gap:=INF
	var shoulder_error:=0.
	var samples:=0
	for role in ["Hiker","Warden"]:
		var fig=Figure.new()
		root.add_child(fig)
		fig.build(parts,role)
		var prop=fig.piece(parts.Carry0,Vector3.ZERO)
		for direction in 8:
			var face:=Vector2.from_angle(direction*PI/4.)
			var waist:=0.
			var step_start:=Vector3.ZERO
			for raised in [false,true,false]:
				# A shot locks visual heading but must not trigger the raised pose.
				for tick in fps/2:
					fig.gait.hold(true,raised,false,dt)
					fig.aim(face,0.,dt,Vector2.ZERO,0.,true)
					crew.pose_gear(fig,prop,false,.12 if tick<3 else 0.)
					var root_pose:Transform3D=fig.upper.transform*prop.transform
					if tick>=ceili(fps*.13):
						assert(fig.gait.tuck==0. and fig.gait.run_lowering==0.)
						assert(absf(root_pose.basis.z.x)<.001 and root_pose.basis.z.z>.96)
					worst=maxf(worst,grip_error(fig,prop))
					if tick==0 and raised:
						step_start=fig.boots[0].global_position
						assert(fig.gait.focus>0. and fig.gait.focus<1.)
					samples+=1
				var y:float=(fig.upper.transform*prop.position).y
				var head:Transform3D=fig.upper.transform*fig.head.transform
				assert(absf(head.basis.z.x)<.001)
				assert(fig.upper.rotation.y>.49 and fig.upper.rotation.y<.82)
				if raised:
					var rear:Vector3=prop.transform*Vector3(0.,0.,prop.mesh.get_aabb().position.z)
					assert(rear.distance_to(Crew.SHOULDER_CONTACT)<.001)
					assert(absf(rear.y-fig.arms[1].position.y)<.015 and y<head.origin.y-.034)
					assert(fig.boots[0].global_position.distance_to(step_start)<.0001)
					height_gap=minf(height_gap,y-waist)
				else:
					waist=y
					assert(y>fig.hips.position.y+.1 and y<fig.hips.position.y+.23)
			prop.mesh=parts["Carry"+str(direction%3)]
			for travel in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
				for tick in fps:
					var t:=tick*dt
					var dodge:=t>.8
					var focus:=t>.25 and t<.68
					fig.gait.hold(true,focus,dodge,dt)
					fig.aim(face.rotated(t*2.),.54 if focus else 1.46,dt,travel,.19 if dodge else 0.,focus)
					fig.react(.33 if dodge else -.19 if tick%7==0 else 0.)
					crew.pose_gear(fig,prop,false,.139 if tick%5==0 else 0.,1. if dodge else 0.)
					worst=maxf(worst,grip_error(fig,prop))
					if fig.gait.focus==1.:
						var rear:Vector3=prop.transform*Vector3(0.,0.,prop.mesh.get_aabb().position.z)
						shoulder_error=maxf(shoulder_error,rear.distance_to(Crew.SHOULDER_CONTACT))
					verify_feet(fig)
					samples+=1
		fig.free()
	print("CARRY_METRICS ",fps," samples=",samples," height_gap=",height_gap," grip=",worst," shoulder=",shoulder_error)
	assert(height_gap>.12 and worst<.001 and shoulder_error<.001)
	print("CARRY_PASS ",fps)

func grip_error(fig,prop)->float:
	var error:=0.
	for i in 2:
		var palm:Vector3=fig.sleeves[i].transform*Figure.PALM
		error=maxf(error,palm.distance_to(prop.transform*Crew.GRIPS[i]))
		var elbow:Vector3=fig.arms[i].transform*(Vector3.DOWN*.25)
		assert(elbow.distance_to(fig.sleeves[i].position)<.001)
	return error
