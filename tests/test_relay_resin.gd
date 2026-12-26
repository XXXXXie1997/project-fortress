extends "res://tests/test_relay_shutter.gd"
const Strip=preload("res://scripts/world/enemies/resin_strip.gd")
const Warnings=preload("res://scripts/relay/warnings.gd")
var emitter
var origin:Vector2
var goal:Vector2
var dry:Vector2
var hp:float

func bind_field():
	a=shell.arena
	actor=a.player
	actor.handling.refocus()
	state=c.state
	stage=a.geometry.scenery.stage
	crew=stage.people
	emitter=null
	for e in a.targets:
		e.set_physics_process(false)
		if e.kind=="spitter":
			assert(emitter==null)
			emitter=e
	if not a.has_meta("resin_listening"):
		a.presentation_sound.connect(func(event,_pt,_spatial,_id):reports.append(event))
		a.set_meta("resin_listening",true)

func capture(tag:String):
	if OS.get_environment("CHECKROOT").is_empty():return
	await RenderingServer.frame_post_draw
	assert(game.get_texture().get_image().save_png(OS.get_environment("CHECKROOT")+"/"+tag+".png")==OK)

func ready_strip(target:Vector2):
	var r:Dictionary=emitter.record()
	r.erase("resin")
	r.cooldown=0.
	r.attack_left=0.
	place(emitter,origin)
	emitter.push=Vector2.ZERO
	emitter.velocity=Vector2.ZERO
	actor.position=target
	actor.velocity=Vector2.ZERO
	actor.handling.refocus()
	point(origin-target-Vector2(0,36))
	emitter.hear(target,true)
	reports.clear()
	await frames(6)
	assert(emitter.visible_to_player())
	await physics_frame
	emitter.set_physics_process(true)
	await physics_frame
	assert(emitter.record().has("resin") and is_equal_approx(emitter.record().attack_left,.9),str([target,origin,r]))

func protection():
	var checked:=0
	for region in a.catalog.values():
		var saved:String=a.loaded_map
		a.loaded_map=region.id
		for node in region.points.values()+region.events+region.objectives:
			var pos:=Strip.point(node.position)
			assert(Strip.protected(a,pos+Vector2(78,0),pos+Vector2(174,0),28.*sqrt(2.)))
			checked+=1
		a.loaded_map=saved
	assert(checked==26)
	var pad:=28.*sqrt(2.)
	var escape:=w(100,1720)
	assert(Strip.protected(a,escape+Vector2(108,0),escape+Vector2(225,0),pad))
	var camp:=w(2040,240)
	assert(Strip.protected(a,camp+Vector2(128,0),camp+Vector2(248,0),pad))
	var cache:=w(1320,1190)
	assert(Strip.protected(a,cache+Vector2(102,0),cache+Vector2(200,0),pad))
	var door:=w(1680,612)
	assert(Strip.protected(a,door+Vector2(123,0),door+Vector2(199,0),pad))
	assert(not Strip.protected(a,goal,goal+Vector2(38,0),pad))
	print("RESIN_PROTECTION_PASS ",checked," markers, expanded reach, cache, door")

func line_test():
	await ready_strip(goal)
	var mark:Dictionary=emitter.record().resin.duplicate(true)
	assert(reports.count("resin_draw")==1 and Tools.active_zones(a).is_empty())
	var idle:float=crew.views[emitter.get_instance_id()].sac.scale.x
	var clocks:int=a.telemetry.attacks_total
	for i in 53:
		if i==8:
			actor.position=dry
			point(origin-dry-Vector2(0,36))
		if i==35:
			var info:Dictionary=a.geometry.scenery.indicators.warnings.panels
			assert(info[emitter.get_instance_id()].cue==Warnings.Cue.RESIN)
			assert(crew.views[emitter.get_instance_id()].sac.scale.x>idle+.17)
			assert(stage.patches.patches.size()==1)
			assert(emitter.record().resin==mark)
			await capture("wind")
		if i==45:
			var drops:Array=stage.patches.patches.values().front().get_children()
			assert(drops.size()==9 and drops.filter(func(d):return d.visible).size()==9)
			await capture("jet")
		await physics_frame
		assert(Tools.pace(a,goal)==1. and emitter.record().attack_left>0.,str(i))
	await physics_frame
	emitter.set_physics_process(false)
	assert(Tools.pace(a,goal)==.7 and Tools.pace(a,dry)==1.)
	assert(a.telemetry.attacks_total==clocks+1 and not emitter.record().has("resin"))
	var zone=Tools.active_zones(a).front()
	assert(zone.strip_start==mark.strip_start and zone.strip_end==mark.strip_end)
	assert(reports.count("resin_land")==1 and state.player.vitals.hp==hp)
	await frames(4)
	await capture("land")
	assert(stage.patches.patches.size()==1)
	var patch:MeshInstance3D=stage.patches.patches.values().front()
	var expected:=Vector2(152,56)/48.
	assert(patch.mesh.size.is_equal_approx(expected))
	assert(stage.flat(goal).distance_to(patch.position)<.1 and patch.material_override.get_shader_parameter("life")>3.)
	for pair in [[Vector2(0,27.9),.7],[Vector2(0,28.1),1.],[Vector2(75.9,0),.7],[Vector2(76.1,0),1.],
		[Vector2(67,19),.7],[Vector2(69,20),1.],[Vector2(-65,23),1.]]:
		var at:Vector2=goal+a.projection.logical_vector_to_world(pair[0])
		var hit:bool=Tools.pace(a,at)==.7
		assert(hit==(pair[1]==.7),str([pair,at,zone]))
		var p:Vector3=patch.to_local(stage.flat(at))*48.
		var v:=Vector2(maxf(0.,absf(p.x)-48.),p.z)
		assert(hit==(v.length()<=28.))
	print("RESIN_LOCK_54_MESH_ELLS_PASS ",zone)

func movement():
	var fast
	for e in a.targets:
		if e.kind=="fast":fast=e
	var home:Vector2=fast.position
	place(fast,goal)
	fast.record().mode="investigate"
	fast.record().alerted=false
	fast.record().last_known=[origin.x,origin.y]
	fast.path=PackedVector2Array([origin])
	fast.path_timer=.4
	fast._physics_process(1./60.)
	assert(is_equal_approx(fast.velocity.length(),fast.spec.speed*.7),str(fast.velocity))
	place(fast,home)
	actor.position=dry
	assert(inv.spawn(state,"glue_flask","bag").has("id"))
	assert(Tools.toss(a,goal,"glue_flask"))
	await frames(18)
	assert(Tools.active_zones(a).size()==2 and Tools.pace(a,goal)==.7)
	actor.position=goal
	actor.handling.refocus()
	Input.action_press("move_right")
	await frames(2)
	assert(is_equal_approx(actor.velocity.length(),126.))
	Input.action_release("move_right")
	assert(ActionRules.dodge(state.player.combat,Vector2.RIGHT,Vector2.RIGHT,actor.effective_config(),actor.action_stamina_factor()))
	await frames(2)
	assert(is_equal_approx(actor.velocity.length(),500.))
	await frames(20)
	Tools.tick(a,5.)
	await frames(2)
	assert(Tools.pace(a,goal)==1. and stage.patches.patches.is_empty())
	print("RESIN_PLAYER_PURSUER_OVERLAP_DODGE_EXPIRE_PASS")

func walls_and_space():
	shell.preferences.set_value("video","low_particles",true)
	shell.preferences.set_value("video","low_flash",true)
	await ready_strip(goal)
	var mark:Dictionary=emitter.record().resin.duplicate(true)
	var radius:float=Tools.Radius.glue_flask
	await frames(46)
	var patch:MeshInstance3D=stage.patches.patches.values().front()
	assert(patch.get_child_count()==2 and patch.get_child(0).visible)
	assert(patch.material_override.get_shader_parameter("reduced") and actor.handling.impacts.fx.dim)
	await capture("reduced")
	var block:=slab(origin.lerp(goal,.32))
	await frames(3)
	assert(not Strip.safe(emitter,mark,radius))
	assert(patch.get_children().all(func(d):return not d.visible))
	block.collision_layer=8
	await frames(2)
	assert(not Strip.safe(emitter,mark,radius))
	await frames(8)
	emitter.set_physics_process(false)
	assert(not emitter.record().has("resin") and Tools.active_zones(a).is_empty() and not reports.has("resin_land"))
	block.queue_free()
	shell.preferences.set_value("video","low_particles",false)
	shell.preferences.set_value("video","low_flash",false)
	var left=a.geometry.solid(Rect2(1110,438,190,4),true)
	await frames(3)
	assert(Strip.safe(emitter,mark,radius))
	var right=a.geometry.solid(Rect2(1110,338,190,4))
	await frames(3)
	assert(not Strip.safe(emitter,mark,radius))
	right.queue_free()
	var edge=a.geometry.solid(Rect2(1240,416,8,7))
	await frames(3)
	assert(not Strip.safe(emitter,mark,radius))
	edge.queue_free()
	await frames(3)
	assert(Strip.safe(emitter,mark,radius))
	var saved:Dictionary=state.expedition.maps[a.loaded_map]
	saved.zones=[{"kind":"glue_flask","at":[goal.x,goal.y],"left":3.}]
	assert(not Strip.safe(emitter,mark,radius))
	saved.erase("zones")
	left.queue_free()
	await frames(4)
	assert(Strip.safe(emitter,mark,radius))
	print("RESIN_REDUCED_WALL_FLANK_AND_NO_SEAL_PASS")

func cross_region(gate:String):
	assert(a.exploration.exit_map(state,gate))
	await a.rebuild_map()
	bind_field()
	await frames(4)

func persist_strip():
	await ready_strip(goal)
	await frames(11)
	var remaining:float=emitter.record().attack_left
	var pending:Dictionary=emitter.record().resin.duplicate(true)
	shell.show_pause()
	await frames(14)
	assert(paused and remaining==emitter.record().attack_left)
	shell.cancel_overlay()
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind_field()
	assert(emitter.record().resin==pending and emitter.record().attack_left<=remaining and emitter.record().attack_left>0.)
	assert(stage.patches.patches.size()==1)
	emitter.set_physics_process(true)
	actor.position=dry
	await frames(54)
	emitter.set_physics_process(false)
	assert(Tools.active_zones(a).size()==1 and Tools.pace(a,goal)==.7 and Tools.pace(a,dry)==1.)
	assert(reports.count("resin_land")==1 and reports.count("resin_draw")==1)
	var ttl:float=Tools.active_zones(a).front().left
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind_field()
	assert(Tools.active_zones(a).size()==1 and Tools.pace(a,goal)==.7)
	assert(Tools.active_zones(a).front().left<=ttl and Tools.active_zones(a).front().left>ttl-1.)
	await cross_region("armory_road")
	assert(emitter==null and Tools.active_zones(a).is_empty() and stage.patches.patches.is_empty())
	var frozen:float=state.expedition.maps.suburbs.zones[0].left
	await frames(18)
	assert(state.expedition.maps.suburbs.zones[0].left==frozen)
	await cross_region("road")
	assert(Tools.active_zones(a).size()==1 and Tools.pace(a,goal)==.7)
	Tools.tick(a,5.)
	await ready_strip(goal)
	await frames(21)
	await cross_region("armory_road")
	assert(stage.patches.patches.is_empty())
	await cross_region("road")
	assert(not emitter.record().has("resin") and emitter.record().attack_left==0.)
	await frames(42)
	assert(not reports.has("resin_land") and Tools.active_zones(a).is_empty())
	print("RESIN_PAUSE_SAVE_TTL_CROSS_CANCEL_PASS")

func interrupt():
	equip("sniper_basic")
	await ready_strip(goal)
	point(Body.center(emitter)-actor.position)
	await frames(12)
	actor.bloom=0.
	actor.cooldown=0.
	await strike()
	await frames(58)
	assert(emitter.record().vitals.hp==0. and not emitter.record().has("resin"),str(emitter.record()))
	assert(stage.patches.patches.is_empty() and Tools.active_zones(a).is_empty() and not reports.has("resin_land"))
	var box:String=state.expedition.maps.suburbs.containers.loot_s_resin.container_id
	assert(inv.items_in(state,box).size()==1 and inv.items_in(state,box).front().definition_id=="scrap")
	assert(not a.exploration.kill(state,"s_resin") and not a.exploration.enemy_loot(state,"s_resin",[]))
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind_field()
	assert(emitter==null and state.expedition.maps.suburbs.enemies.s_resin.dead)
	assert(Tools.active_zones(a).is_empty() and inv.items_in(state,box).size()==1)
	print("RESIN_SHOT_INTERRUPT_SINGLE_LOOT_SAVE_PASS")

func mixed(night:bool):
	await cross_region("city_road")
	assert(emitter.enemy_id=="c_10" and emitter.position.distance_to(w(1008,2140))<1.)
	var runner
	for e in a.targets:
		if e.enemy_id=="c_1":runner=e
	assert(runner.position.distance_to(w(1300,2120))<1. and runner.kind=="fast")
	origin=emitter.position
	goal=w(1154,2140)
	dry=w(1060,2140)
	actor.position=goal
	actor.handling.refocus()
	point(origin-goal-Vector2(0,36))
	await frames(10)
	assert(a.targets.size()==(15 if night else 11))
	if night:
		assert(a.ambient_brightness==.13)
		a.emit_player_noise("gunshot",goal)
		assert(emitter.record().mode=="investigate")
		assert(inv.spawn(state,"light_stick","bag").has("id"))
		assert(Tools.toss(a,goal+Vector2(64,-20),"light_stick"))
		await frames(17)
		assert(a.illumination_at(goal)==1.)
	runner.set_physics_process(true)
	emitter.set_physics_process(true)
	for i in 110:
		if emitter.record().has("resin"):break
		await physics_frame
	assert(emitter.record().has("resin"),str([night,emitter.record()]))
	var mark:Dictionary=emitter.record().resin.duplicate(true)
	assert(Strip.point(mark.at).distance_to(goal)<1.)
	await frames(21)
	await capture("night" if night else "mixed")
	actor.position=dry
	point(origin-dry-Vector2(0,36))
	await frames(35)
	assert(Tools.pace(a,goal)==.7 and Tools.pace(a,dry)==1.)
	assert(stage.patches.patches.size()==(2 if night else 1))
	var slow:=0
	for i in 114:
		if Tools.pace(a,runner.position)==.7 and is_equal_approx(runner.velocity.length(),runner.spec.speed*.7):
			slow+=1
			if slow==5:await capture("chase_night" if night else "chase")
		await physics_frame
	assert(slow>=5,str([runner.position,runner.record(),slow]))
	runner.set_physics_process(false)
	emitter.set_physics_process(false)
	print("RESIN_MIXED_CHASE_PASS night=",night," slow_frames=",slow)

func run():
	await setup_world()
	assert(c.services.exploration.unlock_map(state,"city"))
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	bind_field()
	assert(emitter!=null and emitter.enemy_id=="s_resin" and emitter.spec.hp==55. and a.targets.size()==10)
	origin=w(1050,390)
	goal=w(1210,390)
	dry=w(1210,490)
	actor.item().energy=actor.item().capacity
	hp=state.player.vitals.hp
	assert(emitter.position.distance_to(origin)<1.)
	protection()
	await line_test()
	await movement()
	await walls_and_space()
	await persist_strip()
	await interrupt()
	await mixed(false)
	await cross_region("road")
	actor.position=Strip.point(a.catalog.suburbs.points.escape.position)
	await frames(4)
	assert(a.nearby().get("id","")=="escape")
	a.interact()
	await frames(6)
	await mounted()
	assert(c.begin_night("explore",true,"suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	bind_field()
	await mixed(true)
	print("RESIN_END")
	shell.request_exit()
