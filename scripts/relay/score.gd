extends "res://scripts/game/session/session_audio.gd"
## Music gets its own mixer. It never generates a world noise event.
const MUSIC={
	"menu":preload("res://assets/runtime/relay/sound/menu.ogg"),
	"base":preload("res://assets/runtime/relay/sound/base.ogg"),
	"field":preload("res://assets/runtime/relay/sound/field.ogg"),
	"battle":preload("res://assets/runtime/relay/sound/battle.ogg")
}
const ROOMS = {
	"base": preload("res://assets/runtime/relay/sound/yard.ogg"),
	"field": preload("res://assets/runtime/relay/sound/wind.ogg"),
}
# 重用随包音效。按真实受击结果选声部，保留玩家受击独立的优先级与音乐衰减。
const CONTACTS = {
	"pack_clink":["hit_armor",1.29,.56],
	"resin_draw":["dodge",.61,.63],
	"resin_land":["hit_enemy",.77,.86],
	"shutter_raise":["charge_in",.54,.94],
	"shutter_unplug":["charge_out",1.16,.71],
	"rattle":["hit_armor",1.71,.65],
	"shot_lance":["shot_sniper",1.29,.91],
	"shot_arc":["shot_launcher",1.44,.84],
	"arc_contact":["blade_arc",1.79,.48],
	"shot_pulse":["shot_rifle",1.24,.89],
	"shot_echo":["shot_smg",1.41,.63],
	"blade_rear":["hit_armor",1.68,.58],
	"pierce_1":["hit_enemy",1.21,.72],
	"pierce_2":["hit_enemy",1.51,.61],
	"hit_plate":["hit_armor",1.23,.78],
	"break_plate":["hit_armor",.72,.94],
	"hit_mixed":["hit_armor",1.14,.54],
	"hit_final":["hit_enemy",.84,.82],
	"wall_steel":["hit_armor",1.52,.41],
	"wall_concrete":["footstep",.73,.56],
	"wall_wood":["melee_hit",.82,.37]
}
const FOLEY = {
	"ui_confirm": [preload("res://assets/runtime/relay/sound/ui_confirm.wav")],
	"blade_arc": [preload("res://assets/runtime/relay/sound/blade_arc.wav")],
	"shot_launcher": [preload("res://assets/runtime/relay/sound/shot_launcher.wav")],
	"shot_sniper": [
		preload("res://assets/runtime/relay/sound/shot_sniper_0.wav"),
		preload("res://assets/runtime/relay/sound/shot_sniper_1.wav"),
		preload("res://assets/runtime/relay/sound/shot_sniper_2.wav")
	],
	"charge_in": [preload("res://assets/runtime/relay/sound/charge_in.wav")],
	"charge_loop": [preload("res://assets/runtime/relay/sound/charge_loop.wav")],
	"charge_out": [preload("res://assets/runtime/relay/sound/charge_out.wav")],
	"dodge": [preload("res://assets/runtime/relay/sound/dodge.wav")],
	"explosion": [preload("res://assets/runtime/relay/sound/explosion.wav")],
	"footstep": [
		preload("res://assets/runtime/relay/sound/footstep_0.wav"),
		preload("res://assets/runtime/relay/sound/footstep_1.wav"),
		preload("res://assets/runtime/relay/sound/footstep_2.wav")
	],
	"hit_armor": [preload("res://assets/runtime/relay/sound/hit_armor.wav")],
	"hit_enemy": [
		preload("res://assets/runtime/relay/sound/hit_enemy_0.wav"),
		preload("res://assets/runtime/relay/sound/hit_enemy_1.wav"),
		preload("res://assets/runtime/relay/sound/hit_enemy_2.wav")
	],
	"hit_health": [preload("res://assets/runtime/relay/sound/hit_health.wav")],
	"melee_hit": [preload("res://assets/runtime/relay/sound/melee_hit.wav")],
	"melee_swing": [preload("res://assets/runtime/relay/sound/melee_swing.wav")],
	"shot_heavy": [
		preload("res://assets/runtime/relay/sound/shot_heavy_0.wav"),
		preload("res://assets/runtime/relay/sound/shot_heavy_1.wav"),
		preload("res://assets/runtime/relay/sound/shot_heavy_2.wav")
	],
	"shot_rifle": [
		preload("res://assets/runtime/relay/sound/shot_rifle_0.wav"),
		preload("res://assets/runtime/relay/sound/shot_rifle_1.wav"),
		preload("res://assets/runtime/relay/sound/shot_rifle_2.wav")
	],
	"shot_smg": [
		preload("res://assets/runtime/relay/sound/shot_smg_0.wav"),
		preload("res://assets/runtime/relay/sound/shot_smg_1.wav"),
		preload("res://assets/runtime/relay/sound/shot_smg_2.wav")
	],
	"weapon_switch": [preload("res://assets/runtime/relay/sound/weapon_switch.wav")],
}
var rotations := {}
var fade:=0.0
const MIX = {"menu":.52, "base":.40, "field":.29, "battle":.29}
const AIR_MIX = {"base":.32, "field":.56}
var pan_buses := {}
var output_bus: StringName
var impact_frames := {}
var duck := 1.0
var hold := 0.0
var playing_context := ""

func clear_actions() -> void:
	sfx.shutdown_audio()
	sfx.set_paused(false)
	rotations.clear()
	impact_frames.clear()
	hold = 0.0
	duck = 1.0

func prepare_mount() -> void:
	# Silence local sounds immediately. Let the one music voice finish fading
	# even if the new arena fails to load or is replaced by the loss screen.
	clear_actions()
	suspended = true
	context = ""
	if transition != null: transition.kill()
	if music.stream_paused or not music.playing:
		stop_music()
		return
	transition = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	transition.tween_method(mix_gain,fade,0.,.34)
	transition.tween_callback(stop_music)

func stop_air() -> void:
	ambience.stop()
	ambience.stream_paused = false
	ambience.stream = null

func stop_music() -> void:
	stop_air()
	music.stop()
	music.stream_paused = false
	music.stream = null
	playing_context = ""
	mix_gain(0.)

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	background_enabled=true
	super._ready()
	# Catch simultaneous peaks without touching Master or the legacy mixer.
	output_bus = StringName("Relay_%d" % get_instance_id())
	AudioServer.add_bus()
	var output := AudioServer.bus_count - 1
	AudioServer.set_bus_name(output, output_bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(output, limiter)
	for player in [music, ambience, sfx.loop]:
		player.bus = output_bus
	sfx.route_voice = route_voice
	for event in FOLEY:
		if event != "charge_loop": sfx.cache[event] = FOLEY[event].front()
	var bed: AudioStreamWAV = FOLEY.charge_loop.front().duplicate()
	bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bed.loop_end = roundi(bed.get_length() * bed.mix_rate)
	sfx.loop.stream = bed

# Shared stereo lanes keep echoes off the firing hand. Only impacts use world
# coordinates. A reused voice must return to the centre for local actions.
func route_voice(voice:AudioStreamPlayer, point:Vector2, spatial:bool) -> void:
	var dx:float = point.x - sfx.listener.x if spatial else 0.0
	if absf(dx) < 32.0:
		voice.bus = output_bus
		return
	var lane := signi(roundi(dx)) * (2 if absf(dx) > 230.0 else 1)
	if not pan_buses.has(lane):
		var bus_name := "Impact_%d_%d" % [get_instance_id(), lane]
		var pan := AudioEffectPanner.new()
		pan.pan = lane * .31
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, output_bus)
		AudioServer.add_bus_effect(index, pan)
		pan_buses[lane] = bus_name
	voice.bus = pan_buses[lane]

func _exit_tree() -> void:
	for bus_name in pan_buses.values():
		var index := AudioServer.get_bus_index(bus_name)
		if index > 0: AudioServer.remove_bus(index)
	pan_buses.clear()
	var output := AudioServer.get_bus_index(output_bus)
	if output > 0: AudioServer.remove_bus(output)

func receive_event(event: String, point: Vector2, spatial: bool, source_id: String) -> void:
	if suspended: return
	if event == "shot_heavy" and source_id == "player_launcher":
		event = "shot_launcher"
	var mix:Array=CONTACTS.get(event,[event,1.,1.])
	if not FOLEY.has(mix[0]): return
	# A single swing or volley may damage a crowd on one physics tick.
	# Collapse duplicate reports only after the first audible contact.
	var impact := (CONTACTS.has(event) and not event.begins_with("shot_")) or event in ["melee_hit", "hit_enemy", "explosion"]
	var tick := Engine.get_physics_frames()
	if impact and impact_frames.get(event, -1) == tick: return
	var clips: Array = FOLEY[mix[0]]
	var index: int = rotations.get(event,0)
	sfx.cache[event] = clips[index]
	if not sfx.emit_event(event,point,spatial,index,source_id,mix[1],mix[2]): return
	if event=="hit_mixed":
		sfx.emit_event("hit_enemy",point,spatial,index,source_id,1.05,.39)
	if impact: impact_frames[event] = tick
	if clips.size() > 1:
		rotations[event] = (index + 1) % clips.size()
	# Lower the score briefly for the player's report and damage cues.
	if event.begins_with("shot_") or event in ["hit_health", "hit_armor", "explosion", "blade_arc"]:
		duck = minf(duck, .58 if event in ["hit_health", "hit_armor", "explosion"] else .76)
		hold = .12
		mix_gain(fade)

func _process(delta:float):
	var should_pause := context != "menu" and not suspended and get_tree().paused
	for player in [music, ambience]:
		if player.stream != null and player.stream_paused != should_pause:
			player.stream_paused = should_pause
	if not should_pause and duck < 1.0:
		hold = maxf(0., hold - delta)
		if hold <= 0.:
			duck = move_toward(duck, 1., delta * .9)
			mix_gain(fade)

func mix_gain(value:float):
	fade=value
	music.volume_linear=fade*duck*float(levels.music)*float(MIX.get(playing_context,0.))
	ambience.volume_linear=fade*float(levels.ambience)*float(AIR_MIX.get(playing_context,0.))

func apply_levels():
	mix_gain(fade)
	sfx.set_level(float(levels.effects))

func play_context(next:String):
	if suspended or next==context or not MUSIC.has(next):return
	if next == "menu":
		clear_actions()
		if music.stream_paused: stop_music()
	context=next
	if transition!=null:transition.kill()
	transition=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if playing_context == next and music.playing:
		transition.tween_method(mix_gain,fade,1.,.36)
		return
	if music.playing:transition.tween_method(mix_gain,fade,0.,.34)
	transition.tween_callback(func():
		music.stop()
		stop_air()
		var track:AudioStreamOggVorbis=MUSIC[next].duplicate()
		track.loop=true
		playing_context=next
		music.stream=track
		mix_gain(0.)
		music.play()
		music.stream_paused = next != "menu" and get_tree().paused
		if ROOMS.has(next):
			var room:AudioStreamOggVorbis = ROOMS[next].duplicate()
			room.loop = true
			ambience.stream = room
			ambience.play()
			ambience.stream_paused = music.stream_paused)
	transition.tween_method(mix_gain,0.,1.,.8)

func shutdown_audio():
	super.shutdown_audio()
	hold = 0.0
	duck = 1.0
	impact_frames.clear()
	rotations.clear()
	context=""
	playing_context=""
	fade=0.
