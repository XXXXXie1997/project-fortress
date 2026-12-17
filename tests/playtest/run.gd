extends SceneTree
const Scenarios = preload("res://tests/playtest/scenarios.gd")

class TrialSession extends "res://scripts/relay/session.gd":
	func _create_coordinator() -> Coordinator:
		return Coordinator.new(Scenarios.folder())

func _initialize():
	call_deferred("run")

func run():
	var args := OS.get_cmdline_user_args()
	var verify := args.size()==4 and args[3]=="check"
	if verify: args.resize(3)
	if args.size()!=3 or args[0] not in ["1","2","3","4","5","6","01","02","03","04","05","06"] or args[2] not in ["1","2"]:
		printerr("Expected: -- 01 P01 1")
		quit(2)
		return
	var code := Scenarios.schedule(int(args[0]),args[1],int(args[2]))
	if code.is_empty():
		printerr("Unknown session")
		quit(2)
		return
	var shell := TrialSession.new()
	shell.name = "Fortress"
	shell.tutorial_enabled = false
	root.add_child(shell)
	if not await launch(shell,code):
		printerr("Cannot start playtest")
		shell.coordinator.saver.shutdown()
		quit(1)
		return
	print("PLAYTEST_READY ",args[1]," ",root.size)
	if verify:
		for i in 15: await process_frame
		shell.request_exit()
		return
	# 值班表在首次检查时直接入簿，不会弹出交互面板。
	if code.begins_with("P02"):
		var start := Time.get_ticks_msec()
		while not shell.exiting and is_instance_valid(shell.arena):
			var s:Dictionary = shell.coordinator.state
			if not s.expedition.get("active",false) or s.expedition.map_id!="city": break
			if s.world.get("story",{}).has("clinic"):
				print("CLINIC_FOUND_MS ",Time.get_ticks_msec()-start)
				break
			await process_frame

static func launch(shell:TrialSession,code:String) -> bool:
	var c:Scenarios.Session = shell.coordinator
	if not Scenarios.prepare(c,code) or not c.shutdown().ok or not c.restore().ok: return false
	for i in 650:
		await shell.get_tree().process_frame
		if shell.mount_queued or shell.mounting or not is_instance_valid(shell.arena): continue
		if not shell.arena.session_context.ready or shell.panel.visible: return false
		match code.left(3):
			"P01": shell.show_departures(true)
			"P03":
				var arena := shell.arena
				for event in arena.catalog.armory.events:
					if event.id=="freight_sample":
						arena.player.position=Vector2(event.position[0]+45,event.position[1]+22)
						arena.player.velocity=Vector2.ZERO
						break
				if arena.nearby().get("id")!="freight_sample": return false
				if not c.request_save().ok or not c.saver.flush().ok: return false
			"P05": shell.show_report()
		return true
	return false
