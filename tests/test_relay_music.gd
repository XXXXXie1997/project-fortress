extends "res://tests/test_relay_districts.gd"
## Check the mixer clock independently of the simulation's fixed frame steps.
var score

func frames(n:int):
	for i in n:await process_frame

func track(id:String):
	await frames(83)
	var music:AudioStreamPlayer=score.music
	assert(score.context==id and score.playing_context==id and music.playing)
	assert(music.stream.loop and not music.stream_paused)
	if id in ["base","field"]:
		assert(score.ambience.playing and score.ambience.stream.loop)
		assert(is_equal_approx(score.ambience.stream.get_length(),score.ROOMS[id].get_length()))
		var level:float = score.levels.ambience
		score.levels.ambience=0.
		score.apply_levels()
		assert(is_zero_approx(score.ambience.volume_linear))
		score.levels.ambience=level
		score.apply_levels()
		assert(score.ambience.volume_linear>0.)
	else:
		assert(not score.ambience.playing and score.ambience.stream==null)
	assert(is_equal_approx(music.volume_linear,score.levels.music*score.MIX[id]))
	var length:=music.stream.get_length()
	assert(length>50. and is_equal_approx(length,score.MUSIC[id].get_length()))
	music.seek(length-.16)
	var start:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<450:
		OS.delay_msec(8)
		await process_frame
	var position:=music.get_playback_position()
	assert(music.playing and position>0. and position<2.,str([length,position]))
	print("MUSIC_LOOP_PASS ",id," ",length," -> ",position)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	coordinator=shell.coordinator
	coordinator.saver=SaveService.new("user://score-%s"%Time.get_ticks_usec())
	score=shell.audio_manager
	await track("menu")
	assert(coordinator.create_world(648).ok)
	await mounted()
	await track("base")
	assert(coordinator.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	for actor in arena.targets:actor.set_physics_process(false)
	await track("field")
	paused=true
	await frames(3)
	assert(score.ambience.stream_paused and score.music.stream_paused)
	paused=false
	await frames(3)
	assert(not score.ambience.stream_paused and not score.music.stream_paused)
	var song=score.music.stream
	assert(arena.exploration.unlock_map(arena.state,"city"))
	for city in [false,true]:
		await travel(2260,320 if city else 1200,"city" if city else "armory")
		assert(score.music.stream==song and score.music.playing)
		await travel(100,1940 if city else 1500,"suburbs")
		assert(score.music.stream==song and not score.charge_loop.playing)
	assert(coordinator.shutdown().ok and coordinator.restore().ok)
	await mounted()
	await frames(42)
	assert(score.music.playing and score.context=="field" and not score.suspended)
	print("MUSIC_DISTRICTS_RESTORE_PASS")
	await place(100,1720)
	await interact()
	await mounted()
	assert(arena.has_node("Compound"))
	await frames(82)
	assert(score.playing_context=="base")
	if coordinator.state.phase=="morning":assert(coordinator.to_dusk().ok)
	assert(coordinator.begin_night("manual",true).ok)
	shell.queue_mount()
	await mounted()
	assert(arena.running)
	await track("battle")
	# Start an audible loop, then pause before the next simulation tick.
	arena.state.player.combat.charging=true
	score.set_charge(true,false)
	assert(score.charge_loop.playing)
	shell.show_pause()
	await frames(4)
	assert(paused and score.music.stream_paused and score.sfx.paused)
	assert(score.charging and score.charge_loop.stream_paused)
	shell.show_start()
	await frames(90)
	assert(score.playing_context=="menu" and not score.music.stream_paused)
	assert(not score.charging and not score.charge_loop.playing and not score.sfx.paused)
	score.click()
	assert(score.sfx.last.has("ui_confirm:player"))
	score.prepare_mount()
	await frames(32)
	assert(not score.music.playing and score.music.stream==null)
	print("MUSIC_PAUSE_HOME_SHUTDOWN_PASS")
	shell.request_exit()
