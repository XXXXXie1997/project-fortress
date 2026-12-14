extends Node2D
## Isolated art study. F6 launches the preview without a session or a save.
const BlockWorld=preload("res://scripts/relay/block_world.gd")
var stage=BlockWorld.new()
var view:=SubViewport.new()
var surface:=Sprite2D.new()
var projection:=GridProjection.new()
var player:=Vector2.ZERO
var center:=Vector2.ZERO
var focus:=Vector2.ZERO
var direction:=Vector2.ZERO
var hiker:=preload("res://scripts/relay/hiker.gd").new()
var compare:=false
var debug_grid:=false
var manual:=true
var walls:Array[Rect2]=[
	Rect2(-3,-5.6,.21,4),Rect2(-3,-5.6,6,.21),Rect2(2.8,-5.6,.2,4),
	Rect2(-3,-1.8,1.7,.2),Rect2(.13,-1.8,2.87,.2),
	Rect2(.83,-1.12,2.2,1.04),Rect2(-5.59,2.54,2.95,1.35)
]
func _ready():
	view.own_world_3d=true
	view.size=Vector2i(640,360)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	view.add_child(stage)
	stage.add_child(hiker)
	hiker.build(stage.parts)
	hiker.rotation.y=PI*.25
	surface.texture=view.get_texture()
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	surface.centered=false
	add_child(surface)
	surface.show_behind_parent=true
	get_viewport().size_changed.connect(fit)
	fit()
	update_world(0.0)

func fit():
	surface.scale=get_viewport_rect().size/Vector2(view.size)

func _unhandled_key_input(event:InputEvent):
	if not event.is_pressed() or event.is_echo():return
	if event.keycode in [KEY_1,KEY_2,KEY_3]:stage.use_light(event.keycode-KEY_1)
	if event.keycode==KEY_V:compare=not compare
	if event.keycode==KEY_G:debug_grid=not debug_grid
	if event.keycode==KEY_HOME:player=Vector2.ZERO;focus=player

func floor_point(p:Vector2):
	return projection.logical_to_world(p*48.)

func safe(p:Vector2)->bool:
	var q=projection.world_to_logical(p)/48.
	if not Rect2(-7.5,-5.5,15.,12.5).has_point(q):return false
	for r in walls:
		if r.grow(.18).has_point(q):return false
	for tree in stage.canopies:
		if q.distance_to(Vector2(tree.position.x,tree.position.z))<.35:return false
	return true

func _physics_process(dt):
	if not manual:return
	direction=Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()
	move(direction*dt*180)
	update_world(dt)

func move(offset:Vector2):
	var next=player+offset
	if safe(next):player=next
	else:
		var diff=projection.world_to_logical(next)-projection.world_to_logical(player)
		for part in [Vector2(diff.x,0),Vector2(0,diff.y)]:
			var slide=projection.logical_to_world(projection.world_to_logical(player)+part)
			if safe(slide):player=slide

func update_world(dt):
	focus=focus.lerp(player,1.-exp(-dt*10.))
	center=(focus/2).round()*2.
	stage.update_frame(player,center,direction,dt)
	stage.hero.visible=not compare
	if compare:stage.silhouette.visible=false
	hiker.visible=compare
	hiker.position=stage.hero.position
	if compare:
		hiker.aim(projection.world_to_logical(direction),direction.length(),dt)
	queue_redraw()

func pointer_cell(mouse:Vector2)->Vector2i:
	return projection.world_to_cell((mouse/surface.scale-Vector2(view.size)*.5)*2.+center)

func _draw():
	if not debug_grid:return
	var cell=pointer_cell(get_local_mouse_position())
	var poly=projection.rect_polygon(Rect2(Vector2(cell)*48,Vector2.ONE*48))
	for i in poly.size():poly[i]=((poly[i]-center)*.5+Vector2(view.size)*.5)*surface.scale
	draw_colored_polygon(poly,Color(1,.7,.1,.4))
	poly.append(poly[0])
	draw_polyline(poly,Color("ffda79"),2.)
