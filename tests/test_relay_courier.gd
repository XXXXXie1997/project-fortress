extends "res://tests/test_relay_resin.gd"
const Carrier=preload("res://scripts/world/enemies/courier.gd")
const Id:="s_courier"
var carrier
var region:Dictionary
var home:Vector2

func connect_cargo():
	bind_field()
	region=state.expedition.maps.suburbs
	carrier=null
	for e in a.targets:
		if e.kind=="courier":
			assert(carrier==null)
			carrier=e

func restore_cargo():
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	connect_cargo()

func begin(night:=false):
	if not is_instance_valid(shell):await setup_world()
	else:
		assert(c.create_world(131).ok)
		await mounted()
		state=c.state
	if night:
		assert(c.to_dusk().ok and c.begin_night("explore",true,"suburbs","south").ok)
	else:assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	connect_cargo()
	actor.item().energy=actor.item().capacity
	home=w(1416,696)
	assert(carrier!=null and carrier.enemy_id==Id and carrier.spec.hp==50. and carrier.position.distance_to(home)<.5)
	print("ROUTES ",region.enemies[Id].routes.map(func(p):return p.size()))
	assert(region.enemies[Id].routes.size()==2)

func sight(index:int):
	actor.position=w(1344,536) if index==0 else w(1210,696)
	actor.handling.refocus()
	point(home-actor.position-Vector2(0,36))
	await frames(8)
	assert(carrier.see_player() and carrier.visible_to_player())
	reports.clear()
	carrier.set_physics_process(true)
	await frames(6)
	assert(carrier.record().flight.exit==index,str(carrier.record()))
	assert(reports.count("pack_clink")==1)
	var v:Dictionary=crew.views[carrier.get_instance_id()]
	assert(v.pack.visible and v.fig.visible)
	await capture("ready"+str(index))

func let_go(index:int):
	var info:Dictionary=region.enemies[Id]
	var exit:=Carrier.point(info.routes[index].back())
	var initial:int=a.telemetry.navigation_total
	var seen:=[]
	var total:=0
	for i in 690:
		if not is_instance_valid(carrier) or carrier.is_queued_for_deletion():break
		if i==81:await capture("running"+str(index))
		for key in region.enemies:
			if key!=Id and region.enemies[key].ai.mode=="investigate" and key not in seen:seen.append(key)
		total+=1
		await physics_frame
	await frames(6)
	print("CARGO_ESCAPE ",index," frames=",total," noise=",reports.count("pack_clink")," investigate=",seen," nav=",a.telemetry.navigation_total-initial," pos=",info.ai.position," exit=",exit," replans=",info.ai.flight.replans)
	assert(info.get("escaped",false) and not info.get("dead",false))
	assert(Carrier.point(info.ai.position).distance_to(exit)<=3.)
	assert(not region.containers.has("loot_"+Id) and not a.exploration.kill(state,Id))
	assert(not is_instance_valid(carrier))
	assert(a.targets.size()==9 and reports.count("pack_clink")>=8)
	assert(info.ai.flight.replans==0 and a.telemetry.navigation_total==initial)
	if index==0:assert("s_cross" in seen and "s_north" in seen)
	else:assert(seen.is_empty())

func gate_checks():
	var config:Dictionary=a.catalog.suburbs.courier.duplicate(true)
	config.id="s_alt"
	config.required_routes=2
	var barrier=a.geometry.solid(Rect2(2304,610,48,63),true)
	await frames(3)
	region.courier=config
	Carrier.arrive(a)
	assert(not region.enemies.has(config.id) and not region.has("courier"))
	config.required_routes=1
	var wall=a.geometry.solid(Rect2(2304,1052,48,64))
	await frames(3)
	region.courier=config
	Carrier.arrive(a)
	assert(not region.enemies.has(config.id) and not region.has("courier"))
	barrier.queue_free()
	wall.queue_free()
	await frames(3)
	Carrier.arrive(a)
	assert(not region.enemies.has(config.id))
	var queries:int=a.telemetry.navigation_total
	var usec:=Time.get_ticks_usec()
	for i in 50:
		for path in config.routes:
			var goals:=[]
			for pt in path:
				var v:=w(pt[0],pt[1])
				goals.append([v.x,v.y])
			assert(not Carrier.route(a,home,goals,13.).is_empty())
	var spent:int=Time.get_ticks_usec()-usec
	assert(a.telemetry.navigation_total-queries<=100)
	print("CARGO_VALIDATION_BUDGET_PASS pairs=50 total_us=",spent," nav=",a.telemetry.navigation_total-queries)
	actor.position=w(1210,696)
	var cover:=slab(home.lerp(actor.position,.45))
	await frames(4)
	carrier.set_physics_process(true)
	carrier.hear(actor.position)
	await frames(24)
	assert(not carrier.record().has("flight") and carrier.position==home)
	carrier.set_physics_process(false)
	cover.queue_free()
	await frames(3)

func persistence():
	var before:Dictionary=state.quests.duplicate(true)
	var inventory:Dictionary=state.items.duplicate(true)
	await sight(0)
	await let_go(0)
	assert(state.quests==before and state.items==inventory)
	await restore_cargo()
	assert(carrier==null and region.enemies[Id].escaped and not region.enemies[Id].get("dead",false))
	await cross_region("armory_road")
	await cross_region("road")
	connect_cargo()
	assert(carrier==null and region.enemies[Id].escaped and not region.containers.has("loot_"+Id))
	assert(not a.exploration.enemy_loot(state,Id,[{"definition_id":"scrap","quantity":1}]))
	print("CARGO_NO_RESPAWN_QUEST_INVENTORY_PASS")

func chase_save():
	await sight(1)
	await frames(68)
	var first:Dictionary=carrier.record().flight.duplicate(true)
	var position:Vector2=carrier.position
	shell.show_pause()
	await frames(18)
	assert(paused and first==carrier.record().flight and carrier.position==position)
	shell.cancel_overlay()
	await restore_cargo()
	assert(carrier.position.distance_to(position)<60. and carrier.position.distance_to(home)>100.)
	var current:Dictionary=carrier.record().flight
	assert(current.exit==1 and current.path==first.path and current.brace==0.)
	await cross_region("armory_road")
	await frames(8)
	await cross_region("road")
	connect_cargo()
	var r:Dictionary=carrier.record()
	assert(r.flight.exit==1 and r.flight.path==first.path and r.flight.brace==0.)
	var route_start:Vector2=carrier.position
	var anchor:=route_start.lerp(Carrier.point(r.flight.path.front()),.18)
	var zone:={"kind":"glue_flask","at":[anchor.x,anchor.y],"left":2.}
	region.zones=[zone]
	carrier.set_physics_process(true)
	await frames(4)
	assert(is_equal_approx(carrier.velocity.length(),carrier.spec.speed*.7))
	region.erase("zones")
	await frames(4)
	assert(is_equal_approx(carrier.velocity.length(),carrier.spec.speed))
	await let_go(1)
	print("CARGO_PAUSE_RESUME_GLUE_ESCAPE_PASS")

func replan():
	await sight(1)
	var wall:=slab(home+Vector2(94,47))
	wall.rotation=Vector2(2,1).angle()
	await frames(3)
	a.rebuild_navigation()
	var queries:int=a.telemetry.navigation_total
	await frames(73)
	var f:Dictionary=carrier.record().flight
	assert(f.replans==1 and f.exit==0 and carrier.position.x<wall.position.x+15.,str([f,carrier.position]))
	wall.queue_free()
	await frames(4)
	var locked:=[]
	for x in [-1.,1.]:
		locked.append(slab(carrier.position+Vector2(x*19.,0)))
		var body:=slab(carrier.position+Vector2(0,x*19.))
		body.rotation=PI*.5
		locked.append(body)
	await frames(165)
	assert(f.replans==2 and a.telemetry.navigation_total-queries<=2)
	var still:Vector2=carrier.position
	queries=a.telemetry.navigation_total
	await frames(71)
	assert(carrier.position.distance_to(still)<1. and queries==a.telemetry.navigation_total)
	assert(not region.enemies[Id].get("escaped",false))
	for body in locked:body.queue_free()
	await frames(85)
	assert(carrier.position.distance_to(still)>90.)
	print("CARGO_REPLAN_BOUNDED_NO_WARP_PASS")

func steer(step:Vector2):
	for key in ["move_left","move_right","move_up","move_down"]:Input.action_release(key)
	if absf(step.x)>.05:Input.action_press("move_left" if step.x<0 else "move_right",absf(step.x))
	if absf(step.y)>.05:Input.action_press("move_up" if step.y<0 else "move_down",absf(step.y))

func intercept():
	equip("sniper_basic")
	await sight(1)
	var started:Vector2=actor.position
	var elapsed:=0
	Input.action_press("sprint")
	for corner in [w(1740,736),w(2120,957)]:
		for tick in 192:
			if actor.position.distance_to(corner)<12.:break
			steer(actor.position.direction_to(corner))
			await physics_frame
			elapsed+=1
			if elapsed==65:await capture("run")
		assert(actor.position.distance_to(corner)<15.,str([elapsed,actor.position,corner]))
	Input.action_release("sprint")
	steer(Vector2.ZERO)
	await frames(5)
	assert(actor.position.y>carrier.position.y and actor.position.distance_to(started)>580.,str([elapsed,actor.position,carrier.position]))
	print("CARGO_CUT_CORNER_PASS ",elapsed," hero=",actor.position," carrier=",carrier.position)
	toggle_aim(true)
	for i in 22:
		point(Body.center(carrier)-actor.position)
		await physics_frame
	await capture("shot")
	actor.bloom=0.
	await strike()
	toggle_aim(false)
	await frames(35)
	assert(carrier.record().vitals.hp==0.,str(carrier.record()))
	assert(not crew.views[carrier.get_instance_id()].pack.visible)
	var key:="loot_"+Id
	var box:Dictionary=a.exploration.box(state,key)
	var cid:String=box.container_id
	assert(inv.items_in(state,cid).size()==2 and inv.count(state,"scrap",cid)==5 and inv.count(state,"rattle",cid)==1)
	a.hit(carrier,999.)
	assert(not a.exploration.kill(state,Id) and not a.exploration.enemy_loot(state,Id,[]))
	assert(inv.items_in(state,cid).size()==2)
	await restore_cargo()
	assert(carrier==null and region.enemies[Id].dead and not region.enemies[Id].get("escaped",false))
	actor.position=Carrier.point(region.containers[key].position)+Vector2(-41,0)
	point(Vector2(115,0))
	await frames(12)
	assert(key in a.nearby_boxes())
	var prop:MeshInstance3D=a.geometry.scenery.props[a.geometry.box_visuals[key]]
	assert(prop.mesh==preload("res://scripts/relay/infected_parts.gd").pack() and prop.visible)
	assert("工具包" in a.geometry.scenery.indicators.box_prompt(key))
	await capture("pack")
	var scrap:int=inv.count(state,"scrap")
	var rattle:int=inv.count(state,"rattle")
	a.interact(key)
	await frames(9)
	assert(a.hud.inventory_panel.visible)
	a.exploration.tick_search(state,3.)
	assert(a.exploration.take_all(state,key).size()==2 and a.exploration.take_all(state,key).is_empty())
	a.hud.inventory_panel.close_panel()
	await frames(12)
	assert(inv.count(state,"scrap")==scrap+5 and inv.count(state,"rattle")==rattle+1)
	await restore_cargo()
	assert(carrier==null and inv.items_in(state,cid).is_empty() and inv.count(state,"scrap")==scrap+5)
	assert("已空" in a.geometry.scenery.indicators.box_prompt(key))
	print("CARGO_INTERRUPT_SINGLE_PACK_LOOT_SAVE_PASS ",cid)

func watch_exit(night:bool):
	assert(get_nodes_in_group("courier_drains").size()==2)
	var crossing
	var north
	for e in a.targets:
		if e.enemy_id=="s_cross":crossing=e
		if e.enemy_id=="s_north":north=e
	crossing.set_physics_process(true)
	north.set_physics_process(true)
	var feet:Vector2=crossing.position
	var id:int=carrier.get_instance_id()
	await sight(0)
	var called:=false
	var chased:=false
	var frame:=0
	var destination:=w(2328,648)
	for i in 555:
		if not is_instance_valid(carrier) or carrier.is_queued_for_deletion():break
		if crossing.record().mode=="investigate":
			called=true
			assert(not crossing.record().alerted)
			if crossing.position.distance_to(feet)>70.:chased=true
		if i==221:await capture("divert")
		if i==321:
			assert(called and chased)
			actor.position=w(2190,688)
			actor.handling.refocus()
			point(Vector2(-140,-52))
		if i==423:await capture("edge")
		frame+=1
		await physics_frame
	assert(frame<550 and region.enemies[Id].escaped and Carrier.point(region.enemies[Id].ai.position).distance_to(destination)<3.)
	await frames(9)
	assert(crew.views.has(id) and crew.views[id].fig.visible and not crew.views[id].shadow.visible)
	await capture("descent")
	await frames(20)
	assert(not crew.views.has(id) and not region.containers.has("loot_"+Id))
	print("CARGO_PATROL_INVESTIGATE_DRAIN_PASS night=",night," frames=",frame)

func run():
	var watch:bool="watch" in OS.get_cmdline_user_args()
	var night:bool="night" in OS.get_cmdline_user_args()
	await begin(night)
	if watch:
		await watch_exit(night)
		print("WATCH_END")
		shell.request_exit()
		return
	if "catch" in OS.get_cmdline_user_args():
		await intercept()
		print("CATCH_END")
		shell.request_exit()
		return
	if "block" in OS.get_cmdline_user_args():
		await replan()
		print("BLOCK_END")
		shell.request_exit()
		return
	await gate_checks()
	await persistence()
	await begin()
	await chase_save()
	await begin()
	await replan()
	print("CARGO_END")
	shell.request_exit()
