extends "res://tests/test_relay_radio_walk.gd"

func lines()->String:
	var result:=PackedStringArray()
	for label in shell.rows.find_children("*","Label",true,false):
		if label.is_visible_in_tree():result.append(label.text)
	return " ".join(result)

func second_day():
	assert("send" in OS.get_cmdline_user_args())
	print("DAY2 ",lines())
	assert(lines().contains("第 3 夜，广播"))
	await key(KEY_ESCAPE)
	await key(KEY_M)
	await snapshot("visitor")
	await key(KEY_M)
	var pos:Array=Road.waiting(state).logical_position
	var at:=GridProjection.new().logical_to_world(Vector2(pos[0],pos[1]))
	for tick in 360:
		if shell.near_candidate()==Road.DRIVER:break
		steer(shell.arena.player.position.direction_to(at))
		await physics_frame
	steer(Vector2.ZERO)
	await frames(9)
	if shell.near_candidate()!=Road.DRIVER:await stop_route("无法靠近林秋")
	await snapshot("talk")
	await key(KEY_F)
	await pick(shell.rows,"邀请加入基地")
	await mounted()
	assert(Road.has_driver(state))
	await key(KEY_F4)
	assert(state.base.shield.energy>0)
	await snapshot("shield")
	for day in [2,3]:
		assert(state.day==day)
		await key(KEY_F2)
		await frames(34)
		assert(state.phase=="dusk")
		await key(KEY_F2)
		var plan:Dictionary=shell.rows.get_child(1).plan
		print("DUSK ",day," ",lines())
		assert(plan.broadcast==(day==3))
		assert(lines().contains("第 3 夜，广播" if day==2 else "广播回声"))
		assert(lines().contains("充护盾不加战力"))
		await snapshot("dusk%d"%day)
		var auto:bool="rest" in OS.get_cmdline_user_args()
		if auto:
			await pick(shell.rows,"确认行动")
		else:
			await key(KEY_ESCAPE)
			await key(KEY_F1)
			if shell.panel.visible:await pick(shell.rows,"确认行动")
			await mounted()
			await defend()
		await frames(25)
		print("NIGHT ",state.day," ",state.phase," failed=",state.cycle.get("failed",false)," ",shell.overlay_mode)
		if state.cycle.get("failed",false):
			await snapshot("lost")
			if not auto:await stop_route("守夜失败")
			assert(day==2 and not plan.broadcast and shell.overlay_mode=="failure")
			print("REST_LOSS_PASS")
			shell.request_exit()
			return
		await mounted()
		print("RESULT ",state.day," ",state.phase," ",state.cycle.last_report.get("signals"))
		await snapshot("dawn%d"%state.day)
		if state.day!=day+1:await stop_route("未能进入清晨")
		assert(state.cycle.last_report.signals.enemy==plan.enemy)
		if not shell.panel.visible:await key(KEY_F1+shell.phase_actions.size()-1)
		print("REPORT ",lines().left(300))
		assert(lines().contains("广播回声")==(day==3))
		assert(lines().contains("昨夜受损"))
		var depleted:bool=day==3 and shell.arena.player.item().energy<2 and inv.items_in(state,"bag").all(func(i):return not i.get("is_battery",false) or i.energy==0)
		if depleted:assert(lines().contains("仓库旁"))
		await snapshot("report%d"%state.day)
		await key(KEY_ESCAPE)
		await key(KEY_F1)
		print("LEAVE ",state.day," ",lines())
		assert(lines().contains("广播")==(day==2))
		await snapshot("leave%d"%state.day)
		if depleted:
			await pick(shell.rows,"定位仓库")
			var map=shell.arena.hud.navigator
			assert(map.visible and state.base.buildings[map.pinned].type=="warehouse")
			await snapshot("station")
			await key(KEY_M)
		else:await key(KEY_ESCAPE)
		if day==2:
			await key(KEY_F4)
			var a=shell.arena
			print("CHARGE ",a.player.position," -> ",a.station)
			for tick in 360:
				if a.player.position.distance_to(a.station)<79.:break
				steer(a.player.position.direction_to(a.station))
				await physics_frame
			steer(Vector2.ZERO)
			await frames(260)
			log_stage("ready")
			if a.player.position.distance_to(a.station)>=80.:await stop_route("到不了能源站 "+str(a.player.position))
			for tick in 360:
				if a.player.position.distance_to(Vector2(380,660))<24.:break
				steer(a.player.position.direction_to(Vector2(380,660)))
				await physics_frame
			steer(Vector2.ZERO)
	print("BROADCAST_WALK_PASS")
	shell.request_exit()

func defend():
	var a=shell.arena
	var gate:Vector2=a.grid.logical_to_world(a.gate_logical)
	print("GATE ",gate," from ",a.player.position)
	var start:=Engine.get_physics_frames()
	for tick in 4800:
		if Engine.get_physics_frames()-start>4800:break
		if state.phase!="night" or state.cycle.failed:break
		var nearest:=INF
		var aim:=Vector2.ZERO
		for target in a.targets:
			if target.record().vitals.hp<=0:continue
			var d:float=a.player.position.distance_to(target.position)
			var point:Vector2=a.get_canvas_transform()*preload("res://scripts/combat/body_geometry.gd").center(target)
			if d<nearest and d<480. and game.get_visible_rect().has_point(point):
				aim=point
				nearest=d
		if tick%300==0:print("WAVE ",tick," pos=",a.player.position," dist=",nearest," power=",a.player.item().energy," gate=",state.base.shield.energy)
		if tick==180:await snapshot("wave%d"%state.day)
		if a.player.position.distance_to(gate)>195.:
			steer(a.player.position.direction_to(gate))
		else:steer(Vector2.ZERO)
		if not is_finite(nearest) or a.player.item().energy<2:
			Input.action_release("fire")
			Input.action_release("aim")
			if a.player.item().energy<2:
				steer(Vector2.ZERO)
				await key(KEY_R)
				await frames(125)
				if state.phase=="night" and not state.cycle.failed and a.player.item().energy<2:
					log_stage("empty")
					await stop_route("守夜步枪没电")
		else:
			var motion:=InputEventMouseMotion.new()
			motion.position=aim
			motion.global_position=aim
			game.push_input(motion,true)
			Input.action_press("aim")
			Input.action_press("fire")
		await physics_frame
	steer(Vector2.ZERO)
	Input.action_release("fire")
	Input.action_release("aim")
	if state.phase=="night" and not state.cycle.failed:await stop_route("守夜超时")
