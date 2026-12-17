extends "res://tests/test_relay_journal.gd"
## Real scene projection, roof visibility and input with a previously copied record.
func run():
	await start()
	for accepted in [false,true]:
		if accepted:
			assert(c.create_world(132).ok)
			state=c.state
			state.world.get_or_add("story",{})["clinic"]={"day":1,"period":"day"}
		assert(c.services.exploration.unlock_map(state,"city"))
		if accepted:
			state.quests.offers[Fetch]="daily_clinic"
			assert(c.services.quests.accept(state,Fetch,true).ok)
			assert(c.to_dusk().ok and c.begin_night("explore",true,"city","west").ok)
		else:
			assert(c.depart("city","west").ok)
		shell.queue_mount()
		await mounted()
		var arena=shell.arena
		for enemy in arena.targets:enemy.set_physics_process(false)
		var view=arena.geometry.scenery
		var marker=view.indicators
		var obj:Dictionary=arena.catalog.city.objectives.filter(func(o):return o.id=="survey_clinic")[0]
		var record=view.props[view.landmarks[obj.id]]
		arena.player.position=arena.projection.logical_to_world(Vector2(576,834))
		await frames(10)
		assert(view.stage.get_node("ClinicApproach").is_visible_in_tree() and not record.visible)
		assert(marker.current_task(obj.quest_target).is_empty()!=accepted)
		assert(marker.guidance_point(obj).is_equal_approx(arena.projection.logical_to_world(Vector2(576,768))))
		await snapshot("night-quest" if accepted else "day-free")
		arena.player.position=arena.projection.logical_to_world(Vector2(704,590))
		await frames(10)
		assert(record.visible and marker.guidance_point(obj).is_equal_approx(view.landmarks[obj.id].position))
		assert(marker.prompt().contains("值班表") and marker.prompt_key=="F")
		await hotkey(KEY_F)
		await frames()
		if accepted:
			assert(c.state.world.story.clinic.period=="day")
			assert(marker.current_task(obj.quest_target).done)
			assert(marker.prompt().contains("交任务") and marker.prompt_key.is_empty())
		else:
			assert(marker.prompt().contains("站务簿") and marker.prompt_key=="J")
		var first:Dictionary=c.state.world.story.clinic.duplicate(true)
		await hotkey(KEY_F)
		assert(c.state.world.story.clinic==first)
	print("RELAY_CLINIC_PASS")
	shell.request_exit()
