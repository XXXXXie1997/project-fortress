extends CanvasLayer
## Render the 3D base behind the shared effects and HUD. Keep the arena as the simulation.
var arena
var stage
var view:SubViewport
var preview:=preload("res://scripts/relay/placement.gd").new()
var surface:TextureRect

func _ready():
	layer=-2
	view=SubViewport.new()
	stage=preload("res://scripts/relay/yard.gd").new()
	surface=TextureRect.new()
	process_priority=89
	update_resolution()
	get_window().size_changed.connect(update_resolution)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	stage.arena=arena
	view.add_child(stage)
	arena.management.facility_layout=preload("res://scripts/relay/blueprints.gd").new()
	arena.management.facility_layout.stage=stage
	surface.texture=view.get_texture()
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	var names:=preload("res://scripts/relay/yard_markers.gd").new()
	names.arena=arena
	names.stage=stage
	preview.arena=arena
	names.preview=preview
	add_child(names)
	var meters:=preload("res://scripts/relay/yard_meters.gd").new()
	meters.arena=arena
	meters.markers=names
	add_child(meters)
	arena.player.visual.modulate.a=0.
	_process(0.)

func update_resolution():
	# The previous 360p pass reduced a 59-voxel actor to about 40 samples.
	# Keep regular windows at native resolution, with a bounded 1080p internal pass.
	var window:=Vector2(get_window().size)
	var ratio:=minf(1.,minf(1920./maxf(1.,window.x),1080./maxf(1.,window.y)))
	view.size=Vector2i((window*ratio).round()).maxi(2)

func _process(dt):
	surface.size=get_viewport().get_visible_rect().size
	stage.update_yard(dt)
	preview.sync(stage)
