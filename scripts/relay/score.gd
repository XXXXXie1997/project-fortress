extends "res://scripts/game/session/session_audio.gd"
## Music gets its own mixer. It never generates a world noise event.
const MUSIC={
	"menu":preload("res://assets/runtime/music/menu.ogg"),
	"base":preload("res://assets/runtime/music/base.ogg"),
	"field":preload("res://assets/runtime/music/field.ogg"),
	"battle":preload("res://assets/runtime/music/battle.ogg")
}
const FOLEY = {
	"charge_in": [preload("res://assets/runtime/relay/foley/charge_in.wav")],
	"charge_loop": [preload("res://assets/runtime/relay/foley/charge_loop.wav")],
	"charge_out": [preload("res://assets/runtime/relay/foley/charge_out.wav")],
	"dodge": [preload("res://assets/runtime/relay/foley/dodge.wav")],
	"explosion": [preload("res://assets/runtime/relay/foley/explosion.wav")],
	"footstep": [
		preload("res://assets/runtime/relay/foley/footstep_0.wav"),
		preload("res://assets/runtime/relay/foley/footstep_1.wav"),
		preload("res://assets/runtime/relay/foley/footstep_2.wav")
	],
	"hit_armor": [preload("res://assets/runtime/relay/foley/hit_armor.wav")],
	"hit_enemy": [
		preload("res://assets/runtime/relay/foley/hit_enemy_0.wav"),
		preload("res://assets/runtime/relay/foley/hit_enemy_1.wav"),
		preload("res://assets/runtime/relay/foley/hit_enemy_2.wav")
	],
	"hit_health": [preload("res://assets/runtime/relay/foley/hit_health.wav")],
	"melee_hit": [preload("res://assets/runtime/relay/foley/melee_hit.wav")],
	"melee_swing": [preload("res://assets/runtime/relay/foley/melee_swing.wav")],
	"shot_heavy": [
		preload("res://assets/runtime/relay/foley/shot_heavy_0.wav"),
		preload("res://assets/runtime/relay/foley/shot_heavy_1.wav"),
		preload("res://assets/runtime/relay/foley/shot_heavy_2.wav")
	],
	"shot_rifle": [
		preload("res://assets/runtime/relay/foley/shot_rifle_0.wav"),
		preload("res://assets/runtime/relay/foley/shot_rifle_1.wav"),
		preload("res://assets/runtime/relay/foley/shot_rifle_2.wav")
	],
	"shot_smg": [
		preload("res://assets/runtime/relay/foley/shot_smg_0.wav"),
		preload("res://assets/runtime/relay/foley/shot_smg_1.wav"),
		preload("res://assets/runtime/relay/foley/shot_smg_2.wav")
	],
	"weapon_switch": [preload("res://assets/runtime/relay/foley/weapon_switch.wav")],
}
var rotations := {}
var fade:=0.0
const MIX = {"menu":.39, "base":.32, "field":.23, "battle":.27}
var playing_context := ""

func clear_actions() -> void:
	sfx.shutdown_audio()
	sfx.set_paused(false)
	rotations.clear()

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

func stop_music() -> void:
	music.stop()
	music.stream_paused = false
	music.stream = null
	playing_context = ""
	mix_gain(0.)

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	background_enabled=true
	super._ready()
	sfx.cache["ui_confirm"] = preload("res://assets/runtime/music/switch.wav")
	for event in FOLEY:
		if event != "charge_loop": sfx.cache[event] = FOLEY[event].front()
	var bed: AudioStreamWAV = FOLEY.charge_loop.front().duplicate()
	bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bed.loop_end = bed.data.size() / 2
	sfx.loop.stream = bed

func receive_event(event: String, point: Vector2, spatial: bool, source_id: String) -> void:
	if suspended: return
	if not FOLEY.has(event) or FOLEY[event].size() == 1:
		super.receive_event(event, point, spatial, source_id)
		return
	# Round robin only after an audible event. Never consume simulation RNG.
	var index: int = rotations.get(event,0)
	sfx.cache[event] = FOLEY[event][index]
	if sfx.emit_event(event,point,spatial,index,source_id):
		rotations[event] = (index+1) % FOLEY[event].size()

func _process(_delta:float):
	var should_pause := context != "menu" and not suspended and get_tree().paused
	if music.stream != null and music.stream_paused != should_pause:
		music.stream_paused = should_pause

func mix_gain(value:float):
	fade=value
	music.volume_linear=fade*float(levels.music)*float(MIX.get(playing_context,0.))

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
		var track:AudioStreamOggVorbis=MUSIC[next].duplicate()
		track.loop=true
		playing_context=next
		music.stream=track
		mix_gain(0.)
		music.play()
		music.stream_paused = next != "menu" and get_tree().paused)
	transition.tween_method(mix_gain,0.,1.,.8)

func shutdown_audio():
	super.shutdown_audio()
	rotations.clear()
	context=""
	playing_context=""
	fade=0.
