extends "res://scripts/game/session/session_audio.gd"
## Music gets its own mixer. It never generates a world noise event.
const MUSIC={
	"menu":preload("res://assets/runtime/music/menu.ogg"),
	"base":preload("res://assets/runtime/music/base.ogg"),
	"field":preload("res://assets/runtime/music/field.ogg"),
	"battle":preload("res://assets/runtime/music/battle.ogg")
}
var fade:=0.0

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	background_enabled=true
	super._ready()
	sfx.cache["ui_confirm"] = preload("res://assets/runtime/music/switch.wav")

func _process(_delta:float):
	var should_pause := context != "menu" and get_tree().paused
	if music.stream != null and music.stream_paused != should_pause:
		music.stream_paused = should_pause

func mix_gain(value:float):
	fade=value
	music.volume_linear=fade*float(levels.music)*(.31 if context=="battle" else .39)

func apply_levels():
	mix_gain(fade)
	sfx.set_level(float(levels.effects))

func play_context(next:String):
	if suspended or next==context or not MUSIC.has(next):return
	context=next
	if transition!=null:transition.kill()
	transition=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if music.playing:transition.tween_method(mix_gain,fade,0.,.34)
	transition.tween_callback(func():
		music.stop()
		var track:AudioStreamOggVorbis=MUSIC[next].duplicate()
		track.loop=true
		music.stream=track
		mix_gain(0.)
		music.play()
		music.stream_paused = next != "menu" and get_tree().paused)
	transition.tween_method(mix_gain,0.,1.,.8)

func shutdown_audio():
	super.shutdown_audio()
	context=""
	fade=0.
