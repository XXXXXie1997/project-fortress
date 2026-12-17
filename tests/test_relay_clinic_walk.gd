extends "res://tests/test_relay_task_route.gd"
## --fixed-fps 60. Use the P02 starts, actual route points and eight-way movement.
const Runner = preload("res://tests/playtest/run.gd")

# The chart fixture normally stops enemy AI for layout checks.
func freeze():
	for enemy in a.targets: assert(enemy.is_physics_processing())

func run():
	for period in ["day","night"]:
		shell = Runner.TrialSession.new()
		shell.tutorial_enabled = false
		root.add_child(shell)
		c = shell.coordinator
		assert(await Runner.launch(shell,"P02A-"+period))
		var watch := Runner.ClinicWatch.new()
		watch.observe(shell)
		await mounted()
		route = chart.home_path
		assert(not a.targets.is_empty())
		print("START ",period," ",a.player.position," enemies=",a.targets.size())
		await follow("survey_clinic",period)
		assert(watch.finished and watch.first.keys()==["MAP_OPEN_MS","CLINIC_ROUTE_MS","CLINIC_ENTER_MS","CLINIC_FOUND_MS"])
		check_record(period)
		assert(route.region.is_empty())
		await follow("escape",period)
		await mounted()
		assert(not state.expedition.get("active",false))
		assert(state.phase==("dusk" if period=="day" else "morning"))
		assert(c.shutdown().ok and c.restore().ok)
		await mounted()
		check_record(period)
		if period=="day":
			assert(c.shutdown().ok)
			shell.audio_manager.shutdown_audio()
			shell.queue_free()
			await frames(8)
	print("CLINIC_WALK_PASS ",root.size)
	shell.request_exit()

func check_record(period:String):
	assert(state.quests.active["daily:1:0"].progress==1)
	assert(state.world.story.clinic.period==period)

func steer(direction:Vector2):
	for key in ["move_left","move_right","move_up","move_down"]: Input.action_release(key)
	if direction.is_zero_approx(): return
	var step := Vector2.RIGHT.rotated(snappedf(direction.angle(),PI/4.)).round()
	if step.x!=0: Input.action_press("move_left" if step.x<0 else "move_right")
	if step.y!=0: Input.action_press("move_up" if step.y<0 else "move_down")

func follow(id:String,period:String):
	await tap("map")
	if period=="day" and id=="escape":
		var hp:float = state.player.vitals.hp
		for i in 240:
			if state.player.vitals.hp<hp: break
			await physics_frame
		await frames(4)
		assert(hud.full_map and chart.hit_left>0. and chart.last_hp<hp)
		print("MAP_HIT ",hp," -> ",chart.last_hp)
		await snapshot("map-hit")
	else: assert(chart.hit_left==0.)
	await select_marker(id,true)
	await tap("map")
	assert(not hud.full_map and chart.hit_left==0.)
	var player = a.player
	var door:Vector2 = a.geometry.scenery.indicators.clinic_door
	var investigating := id=="survey_clinic"
	if investigating: assert(route.target.is_equal_approx(door))
	var previous:Vector2 = player.position
	var dodges := 0
	for i in 1800:
		assert(not route.points.is_empty(),id+str(player.position))
		if a.nearby().get("id")==id and player.position.distance_to(route.target)<44.: break
		var head:Vector2 = route.points[0]
		if route.points.size()>1 and player.position.distance_to(head)<12.: head = route.points[1]
		steer(player.position.direction_to(head))
		if i%60==59:
			if previous.distance_to(player.position)<18.:
				assert(player.handling.dodge_tip,"Stalled without a dodge cue at "+str(player.position))
				await snapshot(period+"-blocked")
				dodges+=1
				await tap("dodge")
			previous = player.position
		await physics_frame
	steer(Vector2.ZERO)
	assert(a.nearby().get("id")==id and state.player.vitals.hp>0)
	if investigating:
		assert(not route.target.is_equal_approx(door))
		assert(a.geometry.scenery.indicators.prompt().contains("值班表"))
	print("ARRIVED ",period," ",id," hp=",state.player.vitals.hp," dodges=",dodges)
	await snapshot(period+"-"+id)
	if period=="day" and investigating: await frames(180)
	await tap("interact")
