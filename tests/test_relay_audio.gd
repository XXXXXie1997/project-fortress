extends SceneTree
## Mixer isolation, voice routing, variant selection and loop lifecycle.
const Score = preload("res://scripts/relay/score.gd")
const Legacy = preload("res://scripts/game/session/session_audio.gd")

func _initialize():
	call_deferred("run")

func run():
	var score = Score.new()
	var control = Legacy.new()
	var initial_buses := AudioServer.bus_count
	root.add_child(control)
	root.add_child(score)
	var fx = score.sfx
	assert(fx.voices.size() == 8 and not control.background_enabled)
	for event in fx.EVENTS:
		assert(fx.cache[event] != control.sfx.cache[event])
		assert(fx.cache[event].get_length() > .01)
	assert(fx.loop.stream != control.sfx.loop.stream)
	assert(fx.loop.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	assert(is_equal_approx(fx.loop.stream.get_length(),2.0))
	assert(fx.loop.stream.loop_end == fx.loop.stream.mix_rate * 2)
	assert(not fx.loop.stream.stereo)
	for key in ["shot_sniper", "shot_heavy", "shot_launcher", "blade_arc", "melee_swing"]:
		assert(fx.cache[key].stereo and fx.cache[key].get_length() > .1)
	for i in 3:
		score.receive_event("shot_rifle",Vector2.ZERO,false,str(i))
		assert(fx.voices[i].stream == Score.FOLEY.shot_rifle[i])
		assert(score.rotations.shot_rifle == (i+1)%3)
	score.receive_event("shot_rifle",Vector2(2000,0),true,"far")
	assert(score.rotations.shot_rifle == 0)
	assert(score.duck < 1.)
	score.receive_event("shot_heavy",Vector2.ZERO,false,"player_launcher")
	assert(fx.voices[3].stream == score.FOLEY.shot_launcher.front())
	for dx in [-400, 400]:
		await physics_frame
		score.receive_event("hit_enemy",Vector2(2000,0),true,"outside")
		score.receive_event("hit_enemy",Vector2(dx,0),true,str(dx))
		var bus := AudioServer.get_bus_index(score.pan_buses[signi(dx)*2])
		assert(bus > 0 and AudioServer.get_bus_effect(bus,0).pan * dx > 0)
		assert(AudioServer.get_bus_send(bus)==score.output_bus)
	for i in 25:
		score.receive_event("hit_enemy",Vector2.ZERO,false,"crowd"+str(i))
	assert(score.rotations.hit_enemy == 2)
	assert(fx.voices.size() == 8)
	score.set_charge(true,false)
	assert(fx.charge_starts == 1 and fx.loop.playing)
	score.set_charge(true,true)
	assert(fx.loop.stream_paused and fx.charge_starts == 1)
	var original = score.levels.music
	score.levels.effects = 0.
	score.apply_levels()
	assert(not fx.loop.playing and score.levels.music == original)
	for voice in fx.voices: assert(not voice.playing)
	score.receive_event("shot_rifle",Vector2.ZERO,false,"silent")
	assert(score.rotations.shot_rifle == 0)
	score.levels.effects = .5
	score.apply_levels()
	score.set_charge(true,false)
	assert(fx.loop.playing and not fx.loop.stream_paused)
	score.shutdown_audio()
	assert(not fx.loop.playing and score.rotations.is_empty() and not score.charging)
	score.receive_event("shot_rifle",Vector2.ZERO,false,"suspended")
	assert(score.rotations.is_empty())
	score.resume_audio()
	score.receive_event("shot_sniper", Vector2.ZERO, false, "player")
	assert(fx.voices[0].bus == score.output_bus and fx.voices[0].stream == score.FOLEY.shot_sniper.front())
	score.set_charge(true,false,true)
	assert(fx.loop.playing and not fx.last.has("charge_in:player"))
	score.shutdown_audio()
	score.resume_audio()
	for event in ["shot_arc","arc_contact","shot_pulse","shot_echo","resin_draw","resin_land","pack_clink"]:
		var mix:Array=Score.CONTACTS[event]
		var free:int=fx.voices.filter(func(v):return v.playing).size()
		score.receive_event(event,Vector2.ZERO,false,"fixture")
		assert(fx.voices[free].playing and fx.voices[free].stream==Score.FOLEY[mix[0]].front())
		assert(is_equal_approx(fx.voices[free].pitch_scale,mix[1]*.975))
		assert(is_equal_approx(fx.voices[free].volume_linear,fx.level*mix[2]))
	print("ARSENAL_MIX_ROUTING_PASS")
	score.shutdown_audio()
	control.shutdown_audio()
	score.queue_free()
	await process_frame
	assert(AudioServer.bus_count == initial_buses)
	# In headless mode fixed simulation steps can outrun the real audio mixer.
	var until := Time.get_ticks_msec() + 170
	while Time.get_ticks_msec() < until:
		OS.delay_msec(3)
		await process_frame
	print("RELAY_FOLEY_ISOLATION_LOOP_AND_VOICES_PASS")
	quit()
