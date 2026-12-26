extends "res://tests/test_relay_first_sortie.gd"
## Current campaign, live enemies. Seed the unlocked starting points only.
## After departure, all motion, aim, fire, dodge, routing and extraction are player inputs.
const Trace=preload("res://scripts/relay/return_path.gd")
var planner=Trace.new()
var route_map:String
var origin_id:String
var period:String
var style:String
var dodges:=0
var contacts:={}
var focus_frames:=0
var checked:=[]
var minimum_hp:=100.
var last_dodge:=false

func measure():
	if not state.expedition.get("active",false):return
	minimum_hp=minf(minimum_hp,state.player.vitals.hp)
	var dodge:bool=state.player.combat.dodge_left>0.
	if dodge and not last_dodge:dodges+=1
	last_dodge=dodge

func snapshot(tag:String):
	if DisplayServer.get_name()=="headless":return
	await super.snapshot(tag)

func release_inputs():
	steer(Vector2.ZERO)
	for action in ["sprint","fire","aim"]:Input.action_release(action)

func stop_route(reason:String):
	release_inputs()
	print("ROUTE_FAIL ",reason," ",checked)
	await snapshot("stop")
	quit(1)
	while true:await process_frame

func energy_left()->float:
	var value:=0.
	for item in state.items.values():
		if item.container_id in ["bag","equipment"]:value+=float(item.energy)
	return value

func open_home():
	var chart=shell.arena.hud.navigator
	await key(KEY_M)
	if not chart.expanded:await stop_route("map unavailable")
	await click_at(chart.get_global_transform_with_canvas()*chart.ReturnButton.get_center())
	await frames(8)
	if chart.home_path.points.is_empty():await stop_route("return line missing")
	await snapshot("return")
	await key(KEY_M)

func check_trip():
	if not state.expedition.get("active",false) or state.player.vitals.hp<=0:
		await stop_route("downed or lost trip")

func move_to(id:String,box:Dictionary={}):
	var a=shell.arena
	var data:Dictionary=a.catalog[route_map].points[id] if box.is_empty() else box
	var goal:=Vector2(data.position[0],data.position[1])
	var extracting:bool=box.is_empty() and data.kind=="extraction"
	if extracting:await open_home()
	var path:=PackedVector2Array()
	var last:=Vector2.INF
	var stalled:=0
	var charging:=false
	for tick in 3200:
		await check_trip()
		var hero=a.player
		var pos:Vector2=hero.position
		if pos.distance_to(goal)<24.:
			release_inputs()
			await frames(3)
			await check_trip()
			if box.is_empty():
				if a.nearby_point(data.kind).get("id")!=id:await stop_route("missed interaction "+id)
			elif id not in a.nearby_boxes():await stop_route("missed box "+id)
			checked.append(id)
			print("REACHED ",id," hp=",state.player.vitals.hp," pack+gear=",energy_left()," at=",hero.position)
			return
		if style!="avoid":
			var level:float=hero.item().energy
			var need:float=a.weapons[hero.item().definition_id].energy_cost
			if level<need and not charging:
				release_inputs()
				await key(KEY_R)
				charging=true
				continue
			if charging and (level>=18. or not state.player.combat.charging):
				if state.player.combat.charging:await key(KEY_R)
				charging=false
				if hero.item().energy<need:await stop_route("out of energy")
			if not charging and engage():
				Input.action_release("sprint")
				steer(Vector2.ZERO)
				focus_frames+=1
				if focus_frames==14:await snapshot("fight")
				await physics_frame
				continue
		var next:Vector2
		if extracting:
			var display=a.hud.navigator.home_path
			if display.points.is_empty():await stop_route("return line dropped at "+str(pos))
			next=display.points[0]
		else:
			while not path.is_empty() and pos.distance_to(path[0])<5.:path.remove_at(0)
			if path.is_empty() or tick%20==0:
				planner.target=goal
				path=planner.trace(a.get_world_2d().direct_space_state,pos,a.find_path(pos,goal))
			if path.is_empty():await stop_route("static path missing "+id+" at "+str(pos))
			next=path[0]
		steer(pos.direction_to(next))
		if style!="fight":Input.action_press("sprint")
		var blocked:=false
		for index in hero.get_slide_collision_count():
			var hit=hero.get_slide_collision(index).get_collider()
			if is_instance_valid(hit) and hit in a.targets:
				contacts[hit.enemy_id]=true
				blocked=true
		if blocked and state.player.combat.dodge_left<=0.:
			if dodges==0 and state.player.combat.dodge_cooldown<=0.:await snapshot("contact")
			await key(KEY_SPACE)
			path.clear()
		if pos.distance_to(last)>8.:
			last=pos
			stalled=0
		else:
			stalled+=1
			if stalled>90:await stop_route("stuck at %s toward %s on %s contacts=%s"%[pos,next,id,contacts])
		await physics_frame
	await stop_route("timeout "+id+" at "+str(a.player.position))

func search_box(id:String)->float:
	var box:Dictionary=c.services.exploration.box(state,id)
	assert(not box.is_empty())
	await move_to(id,box)
	var expected:Dictionary={}
	for it in inv.items_in(state,box.container_id):
		expected[it.definition_id]=expected.get(it.definition_id,0)+it.quantity
	assert(not expected.is_empty())
	for code in expected:expected[code]+=inv.count(state,code,"bag")
	await key(KEY_F)
	if shell.panel.visible:
		var search:Button=find_button(shell.rows,"搜刮")
		if not search:await stop_route("no search option for "+id)
		await press(search)
		await frames(8)
	var panel=shell.arena.hud.inventory_panel
	if not panel or not panel.visible or panel.box_id!=id:await stop_route("wrong box "+id)
	for tick in 360:
		await check_trip()
		box=c.services.exploration.box(state,id)
		if box.revealed.size()==inv.items_in(state,box.container_id).size():break
		await physics_frame
	var previous:=energy_left()
	await snapshot("search")
	await press(panel.loot_take)
	await check_trip()
	await key(KEY_ESCAPE)
	await check_trip()
	assert(inv.items_in(state,box.container_id).is_empty())
	for code in expected:assert(inv.count(state,code,"bag")==expected[code])
	print("COLLECTED ",id," totals=",expected," hp=",state.player.vitals.hp)
	return energy_left()-previous

func run():
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():args=PackedStringArray(["suburbs","south","day","fight"])
	assert(args.size() in [4,5])
	var loot_id:String=args[4] if args.size()==5 else ""
	route_map=args[0]
	origin_id=args[1]
	period=args[2]
	style=args[3]
	# Rush and avoid hold sprint on the same route. Fight approaches at walking pace.
	assert(style in ["avoid","fight","rush"] and period in ["day","night"])
	print("ROUTE_START ",args)
	shell=load("res://scenes/relay/main.tscn").instantiate()
	game.size=Vector2i(1280,720)
	game.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(game)
	game.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://live-routes-%d"%Time.get_ticks_usec())
	assert(c.create_world(11).ok)
	await mounted()
	inv=c.services.inventory
	state=c.state
	seed(11)
	if not route_map in state.world.exploration.unlocked:
		assert(c.services.exploration.unlock_map(state,route_map))
	var area:Dictionary=c.services.exploration.maps[route_map]
	var starts:Array=state.world.exploration.spawns[route_map]
	for point in area.points:
		if area.points[point].kind=="spawn" and point not in starts:starts.append(point)
	assert(origin_id in starts)
	if period=="night":
		await key(KEY_F2)
		await mounted()
		assert(state.phase=="dusk")
	await key(KEY_F3 if period=="night" else KEY_F1)
	await key(KEY_R)
	await frames(124)
	var launch:Button=find_button(shell.rows,area.points[origin_id].label)
	if launch==null or launch.disabled:await stop_route("unavailable start "+origin_id)
	await press(launch)
	if period=="night":
		await frames(12)
		await press(find_button(shell.rows,"确认行动"))
	await mounted()
	assert(state.expedition.map_id==route_map and state.expedition.period==period and state.expedition.point_id==origin_id)
	assert(shell.arena.targets.size()>0 and shell.arena.targets.all(func(actor):return actor.is_physics_processing() and actor.collision_layer!=0))
	start_frame=Engine.get_physics_frames()
	var firing_energy:=energy_left()
	var start_pos:Array=shell.arena.catalog[route_map].points[origin_id].position
	assert(shell.arena.player.position.distance_to(Vector2(start_pos[0],start_pos[1]))<1.)
	physics_frame.connect(measure)
	log_stage("depart")
	var initial_xp:int=state.player.growth.xp
	var initial_armor:float=state.items[state.player.equipment.armor].durability
	var collected:=0.
	await move_to(origin_id)
	if loot_id.is_empty():
		for point in area.points:
			if point!=origin_id and area.points[point].kind!="extraction":await move_to(point)
	else:
		collected=await search_box(loot_id)
	await move_to("escape")
	if loot_id.is_empty():
		assert(checked.size()==area.points.size() and area.points.keys().all(func(id):return id in checked))
	else:assert(checked==[origin_id,loot_id,"escape"])
	var armor_lost:float=initial_armor-state.items[state.player.equipment.armor].durability
	var attacks:int=shell.arena.telemetry.attacks_total
	var spent:=firing_energy+collected-energy_left()
	var kills:=0
	for opponent in state.expedition.maps[route_map].enemies.values():
		if opponent.get("dead",false):kills+=1
	var gained:=int(state.player.growth.xp)-initial_xp
	assert(gained==kills*int(shell.arena.player.growth_bridge.balance.kill_xp))
	var shots:int=shell.arena.player.handling.volley_serial
	var cost:float=shell.arena.weapons[shell.arena.player.item().definition_id].energy_cost
	assert(is_equal_approx(spent,cost*shots))
	if style=="avoid":assert(shots==0 and encounters.is_empty() and kills==0)
	elif not encounters.is_empty():assert(shots>0)
	physics_frame.disconnect(measure)
	assert(shell.arena.nearby().kind=="extraction")
	var before:=energy_left()
	var bags:Dictionary=state.world.exploration.death_bags.duplicate(true)
	var cargo:Dictionary={}
	for item in inv.items_in(state,"bag"):cargo[item.id]=item.quantity
	log_stage("escape")
	await key(KEY_F)
	await mounted()
	assert(state.session.location=="base" and not state.expedition.get("active",false))
	assert(state.phase==("morning" if period=="night" else "dusk"))
	assert(state.day==(2 if period=="night" else 1))
	assert(is_equal_approx(before,energy_left()) and state.world.exploration.death_bags==bags)
	assert(int(state.player.growth.xp)>=initial_xp+gained)
	for id in cargo:assert(state.items[id].container_id=="bag" and state.items[id].quantity==cargo[id])
	print("ROUTE_PASS ",JSON.stringify({
		"map":route_map,"point":origin_id,"period":period,"mode":style,"visited":checked,
		"hp_min":minimum_hp,"armor_loss":armor_lost,"attacks":attacks,"box":loot_id,
		"pickup_energy":collected,"spent":spent,"shots":shots,"kills":kills,"xp":gained,
		"seconds":snappedf((Engine.get_physics_frames()-start_frame)/60.,.1),
		"aimed":encounters.keys(),"contacts":contacts.keys(),"dodges":dodges,"phase":state.phase
	}))
	shell.request_exit()
