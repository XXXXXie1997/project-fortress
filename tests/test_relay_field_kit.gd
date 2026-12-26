extends "res://tests/test_relay_shutter.gd"
const Kit=preload("res://scripts/relay/field_kit_icons.gd")
const Controls=preload("res://scripts/relay/handling.gd")

func capture(tag:String):
	if DisplayServer.get_name()=="headless" or OS.get_environment("CHECKROOT").is_empty():return
	await RenderingServer.frame_post_draw
	assert(game.get_texture().get_image().save_png(OS.get_environment("CHECKROOT")+"/"+tag+".png")==OK)

func fit_kit():
	await setup_world()
	var shop=c.services.workstation
	var current:String=actor.item().id
	for id in Kit.Parts:
		var image:Image=Supplies.icon(id).get_image()
		assert(image.get_size()==Vector2i(40,40) and image.get_used_rect().get_area()>650)
		if not inv.definitions[id].has("slot"):continue
		var part:String=inv.spawn(state,id,"warehouse").id
		assert(shop.modify(state,Station,current,"install",part))
	actor.item().energy=60.
	var h:=Controls.new()
	for hz in [30,60,120]:
		h.reset_lens()
		var dt:float=1./hz
		h.update_lens(dt,true,.83,true)
		assert(is_equal_approx(h.duration,.098))
		for i in ceili(hz*.11):h.update_lens(dt,true,.83,true)
		assert(h.lens.is_equal_approx(Vector2(.75,.83)))
		for aiming in [true,false,true]:
			var before:Vector2=h.lens
			h.update_lens(.00001,aiming,.84,false)
			assert(h.lens.distance_to(before)<.001)
			h.update_lens(dt,aiming,.84,false)
		for i in hz:h.update_lens(dt,true,.84,false)
		assert(h.lens.is_equal_approx(Vector2(1.,.84)))
	h.free()
	for key in shell.arena.weapons:
		var wpn:Dictionary=shell.arena.weapons[key]
		if wpn.kind!="ranged":continue
		for aim in [true,false]:
			var base:float=WeaponRules.spread(wpn,0.,false,aim,.8)
			assert(is_equal_approx(WeaponRules.spread(wpn,.019,false,aim,.8,true),base*.75+.019))
			assert(is_equal_approx(WeaponRules.spread(wpn,.019,true,aim,.8,true),base+1.35*wpn.move_spread+.019))
	point(Vector2(-200,-120))
	toggle_aim(true)
	await frames(18)
	var spec:Dictionary=shell.arena.weapons[actor.item().definition_id]
	var direct:Vector2=actor.handling.lead(game.get_mouse_position(),Vector2(game.size))
	assert(is_equal_approx(actor.handling.amount,.75))
	assert((actor.camera.position*actor.camera.zoom).distance_to(direct*.75)<.1)
	var bloom:float=actor.bloom
	var stationary:float=actor.handling.spread_angle
	var baseline_spread:=WeaponRules.spread(spec,bloom,false,true,actor.growth_bridge.spread_factor(state))
	assert(is_equal_approx(stationary,baseline_spread*.75))
	Input.action_press("move_right")
	await frames(5)
	assert(is_equal_approx(actor.handling.spread_angle,baseline_spread+1.35*spec.move_spread))
	Input.action_release("move_right")
	await frames(7)
	verify_origin()
	Input.action_press("fire")
	await physics_frame
	await physics_frame
	Input.action_release("fire")
	assert(not crew.shots.active.is_empty())
	var shot:Dictionary=crew.shots.active[0]
	var ray:Vector2=shot.end-shot.origin
	var target:Vector2=actor.get_global_mouse_position()-shot.origin
	assert(ray.length_squared()>.01 and absf(ray.angle_to(target))<=stationary+.0001)
	toggle_aim(false)
	await frames(16)
	assert(actor.handling.lens.is_equal_approx(Vector2(0.,1.)))
	print("KIT_AIM_SPREAD_RETICLE_30_60_120_PASS ",stationary)

func press_quick(index:int):
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=KEY_1+index
		event.keycode=event.physical_keycode
		event.pressed=down
		game.push_input(event,true)
	await frames(2)

func load_field(area:String,spawn:String):
	if area not in state.world.exploration.unlocked:state.world.exploration.unlocked.append(area)
	assert(c.to_dusk().ok)
	assert(c.begin_night("explore",true,area,spawn).ok)
	shell.queue_mount()
	await mounted()
	await connect_field()

func connect_field():
	state=c.state
	a=shell.arena
	actor=a.player
	stage=a.geometry.scenery.stage
	crew=stage.people
	for enemy in a.targets:enemy.set_physics_process(false)
	await frames(7)

func inspect_case(id:String):
	var box:Dictionary=a.exploration.box(state,id)
	var target:=Vector2(box.position[0],box.position[1])
	# Box searches take priority over field records. Never steal their F radius.
	for record in a.catalog[state.expedition.map_id].objectives+a.catalog[state.expedition.map_id].events:
		var position2:=Vector2(record.position[0],record.position[1])
		assert(target.distance_to(position2)>=64.+70.,str([id,record.id,target.distance_to(position2)]))
	var path:PackedVector2Array=a.find_path(actor.position,target)
	assert(path.size()>1 and path[-1].distance_to(target)<64.,str([id,path.size(),target]))
	actor.position=path[-1]
	await frames(10)
	assert(a.nearby_boxes().has(id))
	var away:Vector2=target+Vector2(-48.,23.)
	if a.clear_line(away,target,9):
		actor.position=away
		await frames(9)
	assert(a.nearby_boxes().has(id))
	await capture(id)
	print("CASE_REACHABLE ",id," ",path.size())

func field_effects():
	await inspect_case("calibration_case")
	var origin:=w(1192,1128)
	var glow:=w(1310,1128)
	var occluded:=w(1460,1128)
	var spill:=w(1090,1104)
	actor.position=origin
	for enemy in a.targets:place(enemy,w(450,520))
	await frames(12)
	assert(a.projection.world_to_logical(glow).distance_to(a.projection.world_to_logical(occluded))<Tools.Radius.light_stick and not a.clear_line(glow,occluded,1))
	var before:float=a.illumination_at(origin)
	assert(before<.5)
	assert(not inv.spawn(state,"light_stick","bag",2).is_empty())
	assert(not inv.spawn(state,"glue_flask","bag",2).is_empty())
	state.player.quick[2]="light_stick"
	state.player.quick[3]="glue_flask"
	assert(not Tools.toss(a,occluded,"light_stick") and not Tools.toss(a,Vector2.INF,"glue_flask"))
	assert(not Tools.toss(a,glow,"medical_needle"))
	assert(inv.count(state,"light_stick")==2 and inv.count(state,"glue_flask")==2)
	point(glow-origin)
	await frames(5)
	await press_quick(2)
	assert(actor.handling.throw_kind=="light_stick" and actor.handling.throw_map=="armory")
	click(MOUSE_BUTTON_RIGHT)
	await frames(4)
	assert(actor.handling.throw_map.is_empty() and inv.count(state,"light_stick")==2)
	await press_quick(3)
	await press_quick(2)
	click(MOUSE_BUTTON_LEFT)
	await frames(3)
	assert(inv.count(state,"light_stick")==1 and a.illumination_at(origin)==before)
	await frames(19)
	var zones:=Tools.active_zones(a)
	assert(zones.size()==1 and zones[0].kind=="light_stick")
	assert(a.illumination_at(origin)==1. and a.perceived_brightness(origin)==1.)
	assert(a.illumination_at(occluded)==before and a.illumination_at(w(1072,1128))==before)
	assert(not reports.has("rattle") and state.expedition.maps.armory.get("decoys",[]).is_empty())
	assert(stage.patches.patches.size()==1)
	await capture("light")
	var victim=a.targets[0]
	place(victim,spill)
	victim.record().mode="idle"
	victim.record().alerted=false
	victim.record().meter=0.
	victim._physics_process(.01)
	var lit:float=victim.record().meter
	zones[0].left+=1.
	victim.record().meter=0.
	victim._physics_process(.01)
	var dark:float=victim.record().meter
	zones[0].left-=1.
	assert(lit>dark and dark>0. and not victim.record().alerted)
	print("LIGHT_CLEAR_OCCLUDED_AI_PASS ",before," -> 1, meter ",dark," -> ",lit)
	assert(Tools.toss(a,spill,"glue_flask"))
	await frames(19)
	assert(Tools.pace(a,spill)==.70 and Tools.pace(a,glow)==1.)
	assert(Tools.pace(a,w(1090,1183))==.70 and Tools.pace(a,w(1090,1185))==1.)
	var previous:float=zones[1].left
	assert(Tools.toss(a,spill,"glue_flask"))
	await frames(19)
	zones=Tools.active_zones(a)
	assert(zones.size()==3 and zones[1].left<previous and zones[1].left<zones[2].left)
	assert(Tools.pace(a,spill)==.7 and stage.patches.patches.size()==2)
	assert(not Tools.toss(a,spill,"glue_flask"))
	await capture("zones")
	place(victim,spill)
	victim.record().mode="investigate"
	victim.record().alerted=false
	victim.record().last_known=[glow.x,glow.y]
	victim.path=PackedVector2Array([glow])
	victim.path_timer=1.
	victim._physics_process(.016)
	assert(is_equal_approx(victim.velocity.length(),victim.spec.speed*.7),str([victim.velocity,victim.spec.speed]))
	place(victim,w(600,660))
	actor.position=spill
	Input.action_press("move_right")
	await frames(2)
	assert(is_equal_approx(actor.velocity.length(),126.),str(actor.velocity))
	Input.action_release("move_right")
	assert(ActionRules.dodge(state.player.combat,Vector2.RIGHT,Vector2.RIGHT,actor.effective_config(),actor.action_stamina_factor()))
	await physics_frame
	await physics_frame
	assert(is_equal_approx(actor.velocity.length(),500.) and state.player.combat.dodge_left>0.)
	await frames(18)
	var ttl:float=Tools.active_zones(a)[0].left
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	await connect_field()
	assert(Tools.active_zones(a)[0].left<=ttl and Tools.active_zones(a)[0].left>ttl-1.)
	assert(a.illumination_at(origin)==1. and Tools.pace(a,spill)==.7)
	assert(a.exploration.exit_map(state,"road"))
	await a.rebuild_map()
	assert(Tools.active_zones(a).is_empty() and Tools.pace(a,spill)==1.)
	var frozen:float=state.expedition.maps.armory.zones[0].left
	await frames(12)
	assert(state.expedition.maps.armory.zones[0].left==frozen)
	assert(a.exploration.exit_map(state,"armory_road"))
	await a.rebuild_map()
	await connect_field()
	assert(a.illumination_at(origin)==1.)
	Tools.tick(a,4.1)
	await frames(5)
	assert(Tools.pace(a,spill)==1. and stage.patches.patches.size()==1)
	Tools.tick(a,18.1)
	await frames(5)
	assert(not state.expedition.maps.armory.has("zones") and stage.patches.patches.is_empty())
	assert(a.illumination_at(origin)==before)
	print("GLUE_BOTH_DODGE_OVERLAP_SAVE_SWITCH_EXPIRY_PASS")

func run():
	await fit_kit()
	await load_field("armory","entrance")
	a.presentation_sound.connect(func(event,_where,_spatial,_id):reports.append(event))
	await field_effects()
	assert(a.exploration.exit_map(state,"road"))
	await a.rebuild_map()
	assert(a.exploration.unlock_map(state,"city") or "city" in state.world.exploration.unlocked)
	assert(a.exploration.exit_map(state,"city_road"))
	await a.rebuild_map()
	await connect_field()
	await inspect_case("garage_case")
	await inspect_case("clinic_locker")
	print("FIELD_KIT_PASS")
	shell.request_exit()
