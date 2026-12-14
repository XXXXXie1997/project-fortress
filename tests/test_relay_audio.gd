extends SceneTree
## Mixer isolation, voice routing, variant selection and loop lifecycle.
const Score = preload("res://scripts/relay/score.gd")
const Legacy = preload("res://scripts/game/session/session_audio.gd")

func _initialize():
	call_deferred("run")

func run():
	var score = Score.new()
	var control = Legacy.new()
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
	for i in 3:
		score.receive_event("shot_rifle",Vector2.ZERO,false,str(i))
		assert(fx.voices[i].stream == Score.FOLEY.shot_rifle[i])
		assert(score.rotations.shot_rifle == (i+1)%3)
	score.receive_event("shot_rifle",Vector2(2000,0),true,"far")
	assert(score.rotations.shot_rifle == 0)
	for i in 25:
		score.receive_event("hit_enemy",Vector2.ZERO,false,"crowd"+str(i))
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
	score.set_charge(true,false,true)
	assert(fx.loop.playing and not fx.last.has("charge_in:player"))
	score.shutdown_audio()
	control.shutdown_audio()
	# In headless mode fixed simulation steps can outrun the real audio mixer.
	var until := Time.get_ticks_msec() + 170
	while Time.get_ticks_msec() < until:
		OS.delay_msec(3)
		await process_frame
	print("RELAY_FOLEY_ISOLATION_LOOP_AND_VOICES_PASS")
	quit()
