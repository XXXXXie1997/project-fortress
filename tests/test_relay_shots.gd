extends "res://tests/test_relay_poses.gd"
## A private pointer for repeatable input, including headless runs. No OS mouse warping.
const Projectile=preload("res://scripts/game/projectile.gd")
const Body=preload("res://scripts/combat/body_geometry.gd")
var game:=SubViewport.new()
var worst:=0.
var samples:=0

func setup_world():
	game.size=Vector2i(root.get_visible_rect().size)
	game.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(game)
	shell=load("res://scenes/relay/main.tscn").instantiate()
	game.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-shots-%d"%Time.get_ticks_usec())
	assert(c.create_world(131).ok)
	await mounted()
	game.size=Vector2i(root.get_visible_rect().size)
	await frames(5)
	bind()
	connect_view()
	seed(321)
	print("GAME ",game.size," root=",root.get_visible_rect()," stage=",stage.get_viewport().size," zoom=",actor.camera.zoom)

func point(offset:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=Vector2(game.size)*.5+offset*actor.handling.Layout.world_scale()
	e.global_position=e.position
	game.push_input(e,true)

func toggle_aim(pressed:bool):
	if pressed:Input.action_press("aim")
	else:Input.action_release("aim")

func equip(kind:String):
	if kind!=actor.item().definition_id:
		var next:=inv.spawn(state,kind,"warehouse")
		var previous:String=actor.item().id
		assert(inv.equip(state,next.id,"weapon_1").ok)
		assert(inv.move(state,previous,"warehouse").ok)
	actor.item().energy=50.

func lens_check():
	var h=actor.handling
	for hz in [30,60,120]:
		var dt:=1./float(hz)
		h.reset_lens()
		for i in hz:
			var prev:Vector2=h.lens
			h.update_lens(dt,true,.75)
			assert(h.amount>=prev.x and h.amount<=1. and absf(h.lens.y+.25*h.amount-1.)<.001)
		assert(h.amount==1. and h.lens.y==.75)
		for i in hz:
			var prev:Vector2=h.lens
			h.update_lens(dt,false,1.)
			assert(h.amount<=prev.x and h.amount>=0. and absf(h.lens.y+.25*h.amount-1.)<.001)
		assert(h.lens==Vector2(0,1))
		# Interrupt the zoom, reverse, then change to another view while still aiming.
		for i in int(.1*hz):h.update_lens(dt,true,.75)
		for aiming in [false,true]:
			var prev:Vector2=h.lens
			h.update_lens(.0001,aiming,.75)
			assert(h.lens.distance_to(prev)<.001)
		var zoom:float=h.lens.y
		h.update_lens(dt,true,1.)
		assert(h.lens.y>zoom and h.lens.y<1.)
		h.reset_lens()
	print("LENS_REVERSE_SWITCH_PASS 30 60 120")

func screen_tip()->Vector2:
	var mesh=crew.carried
	var front:=Vector3(0,.0125,mesh.mesh.get_aabb().end.z)
	return stage.camera.unproject_position(mesh.to_global(front))*Vector2(game.size)/Vector2(stage.get_viewport().size)

func verify_origin():
	var shown:=screen_tip()
	var actual:Vector2=actor.get_canvas_transform()*actor.shot_origin(actor.visual.aim)
	var error:=shown.distance_to(actual)
	assert(error<.15,str([error,actual,shown,actor.item().definition_id]))
	worst=maxf(worst,error)
	samples+=1
	assert(stage.flash.position.distance_to(crew.flash_point())<.0001)

func check_equipment():
	for kind in ["rifle_basic","scatter_basic","sniper_basic","rifle_advanced","scatter_advanced","sniper_advanced","arc","pulse"]:
		equip(kind)
		for aim in [true,false]:
			toggle_aim(aim)
			for i in 8:
				point(Vector2.from_angle(i*PI/4.)*244.)
				await frames(20 if i==0 else 9)
				await physics_frame
				assert(state.player.combat.aiming==aim)
				verify_origin()
			assert(is_equal_approx(actor.handling.amount,float(aim)))
			var before:float=actor.item().energy
			var spec:Dictionary=actor.arena.weapons[kind]
			actor.cooldown=0.
			# A 180 degree turn and attack on the same tick.
			point(Vector2(-212,212))
			await physics_frame
			Input.action_press("fire")
			await physics_frame
			Input.action_release("fire")
			assert(actor.item().energy==before-spec.energy_cost)
			assert(crew.shots.active.size()==int(spec.get("pellets",1)))
			var first:Dictionary=crew.shots.active[0]
			if not first.clipped:
				assert((actor.get_canvas_transform()*first.origin).distance_to(screen_tip())<2.,str([first,actor.get_canvas_transform()*first.origin,screen_tip(),actor.visual.aim]))
				assert(first.end.x<first.origin.x)
			var saved:Vector2=first.origin
			point(Vector2(190,-120))
			await frames(2)
			assert(first.origin==saved)
			await frames(17 if kind=="pulse" else 8)
			assert(actor.burst.is_empty() and crew.shots.active.is_empty())
	print("MESH_ORIGIN_PASS samples=",samples," max_px=",worst)

func check_range():
	var arena=actor.arena
	for hz in [30,60,120]:
		var bullet=Projectile.new()
		bullet.arena=arena
		bullet.position=Vector2(-8000.,-8000.)
		var start:Vector2=bullet.position
		arena.add_child(bullet)
		bullet.launch_fast(1./float(hz))
		var steps:=1
		while not bullet.is_queued_for_deletion() and steps<9:
			bullet.advance(1./float(hz))
			steps+=1
		assert(steps==ceili(1400.*hz/Projectile.FAST_SPEED))
		assert(absf(start.distance_to(bullet.position)-1400.)<.01)
	var legacy=Projectile.new()
	assert(legacy.speed==700. and legacy.lifetime==2.)
	legacy.free()
	print("FAST_RANGE_PASS 1400")

func gate_lanes():
	var arena=actor.arena
	# Three real first-night positions where the two silhouettes were
	# visible through the entrance, but shots hit the gate's upper flank.
	var lanes:=[
		[Vector2(584.5713,739.004),Vector2(859.6722,848.9717)],
		[Vector2(557.5772,684.2361),Vector2(853.6289,868.4205)],
		[Vector2(606.4316,732.6334),Vector2(859.2795,849.4651)]]
	for lane in lanes:
		actor.position=lane[0]
		var target:Vector2=lane[1]-Vector2(0,36)
		var tip:Vector2=actor.shot_origin(actor.aim_origin().direction_to(target))
		assert(arena.clear_line(actor.position,lane[1],41))
		assert(Body.player_ray(actor,tip,target).is_empty())
	# Adjacent wall sections must still stop shots from both sides.
	for y in [360.,570.]:
		var inside:Vector2=arena.grid.logical_to_world(Vector2(1070,y))-Vector2(0,36)
		var outside:Vector2=arena.grid.logical_to_world(Vector2(1230,y))-Vector2(0,36)
		for pair in [[inside,outside],[outside,inside]]:
			var hit:=Body.player_ray(actor,pair[0],pair[1])
			assert(not hit.is_empty() and arena.perimeter_walls.has(hit.collider))
	print("GATE_OPEN_AND_SOLID_PASS")

func check_contacts():
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	var arena=shell.arena
	state=c.state
	actor=arena.player
	stage=arena.geometry.scenery.stage
	crew=stage.people
	for enemy in arena.targets:enemy.set_physics_process(false)
	var victim=arena.targets[0]
	actor.position=Vector2(400,400)
	victim.position=actor.position+Vector2(170.,-10.)
	equip("rifle_basic")
	actor.cooldown=0.
	actor.bloom=0.
	point(Body.center(victim)-actor.position)
	await frames(18)
	verify_origin()

	var hp:float=victim.record().vitals.hp
	var wall:=StaticBody2D.new()
	var shape:=CollisionShape2D.new()
	shape.shape=RectangleShape2D.new()
	shape.shape.size=Vector2(2,210)
	wall.add_child(shape)
	arena.add_child(wall)
	for distance in [90.,29.]:
		wall.position=actor.position+Vector2(distance,0)
		await frames(12)
		await strike()
		assert(victim.record().vitals.hp==hp)
		print("WALL ",distance," traces=",crew.shots.active)
		assert(not crew.shots.active.is_empty())
		var shot:Dictionary=crew.shots.active.front()
		assert(shot.contact and shot.clipped==(distance==29.),str(shot))
		assert(absf(shot.end.x-wall.position.x+1.)<.3)
	# 枪管碰门框，但胸前到准星畅通。左右两侧均须能沿开口开火。
	point(Vector2(170,-36))
	shape.shape.size=Vector2(4,18)
	for side in [-1.,1.]:
		wall.position=actor.position+Vector2(20,side*18)
		await frames(12)
		var chest:Vector2=actor.position-Body.TO_FLOOR
		var tip:=chest+Vector2(40,side*36)
		var cursor:Vector2=actor.get_global_mouse_position()
		assert(Body.ray(actor,actor.position,tip+Body.TO_FLOOR,9).collider==wall)
		var start:=Body.safe_muzzle(actor,tip,Body.TO_FLOOR)
		assert(start.distance_to(chest)<30 and start.x>chest.x)
		assert(Body.player_ray(actor,start,cursor).get("collider")==victim)
	print("DOORWAY_BOTH_EDGES_PASS")
	wall.queue_free()
	await frames(15)
	actor.bloom=0.
	# The same real actor and pointer, no obstacle. Damage on the firing tick.
	Input.action_press("fire")
	await physics_frame
	await physics_frame
	Input.action_release("fire")
	var after:float=victim.record().vitals.hp
	assert(after<hp and crew.shots.active[0].contact)
	await frames(12)
	assert(victim.record().vitals.hp==after)
	victim.position=actor.position+Vector2(24,-9)
	await frames(4)
	await strike()
	assert(crew.shots.active[0].clipped and victim.record().vitals.hp<after)
	print("CONTACTS_WALL_NEAR_ONCE_PASS ",hp," -> ",after," -> ",victim.record().vitals.hp)

func run():
	await setup_world()
	lens_check()
	await check_range()
	await check_equipment()
	gate_lanes()
	await check_contacts()
	print("RELAY_SHOTS_END ",root.size)
	shell.request_exit()
