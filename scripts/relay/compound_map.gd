extends Control
## Read-only overview. All footprints, the perimeter and the player share the arena projection.
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const Layout=preload("res://scripts/ui/pixel_layout.gd")
const Road=preload("res://scripts/game/session/road_story.gd")
const People=preload("res://scripts/game/session/resident_memories.gd")
const Geometry=preload("res://scripts/base/base_geometry.gd")
const Names=preload("res://scripts/relay/yard_markers.gd").Text
const Symbols={"warehouse":"warehouse","technology":"upgrade","quest":"plans","workstation":"bench",
	"trade":"trade","generator":"power","turret":"guard","farm":"plant","shield":"shield"}
const Paper=Screen.PAPER
const Gold=Screen.AMBER
const Ice=Screen.ICE
const Alert=Color("ff866e")
const Dim=Color("a5b6b4")
const Edge=Color("405a60")
const Ink=Color("101f27")
const Close=Rect2(1113,12,118,40)
const Plot=Rect2(0,76,849,548)
var arena
var hud
var scale_map:=1.
var offset:=Vector2.ZERO
var groups:Dictionary={}
var selected:=""
var pinned:=""
var contacts:=PackedVector2Array()
var player_at:=Vector2.ZERO
var visitor_at:=Vector2.INF
var residents:Array[Dictionary]=[]
var resident_hover:=-1
var resident_detail:=""
var pointer:=Vector2.INF

func _ready():
	hud=get_parent()
	arena=hud.arena
	position=Vector2(16,16)
	size=Vector2(1248,688)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	hide()
	set_process(false)

func locate(id:String):
	open(true)
	pinned=id
	queue_redraw()

func open(value:bool):
	pinned=""
	hud.full_map=value
	visible=value
	set_process(value)
	if value:
		selected=""
		pointer=get_local_mouse_position()
		_process(0.)
	arena.player.handling.capture_pointer()

func route_input(event:InputEvent)->bool:
	var shell=arena.session_context.shell
	if shell.panel.visible or shell.mounting:return false
	if event is InputEventMouse and shell.save_notice.visible and shell.save_notice.get_global_rect().has_point(event.position):
		return false
	if not visible:
		if not event.is_action_pressed("map"):return false
		if not shell.interface_open(false) and arena.placing_type.is_empty():open(true)
		return true
	if event is InputEventMouse:pointer=get_global_transform_with_canvas().affine_inverse()*event.position
	if event.is_action_pressed("map") or event.is_action_pressed("cancel"):
		open(false)
	elif event.is_action_pressed("inventory") or event.is_action_pressed("quests") or event.is_action_pressed("talents") or (event is InputEventKey and event.pressed and event.keycode==KEY_B):
		open(false)
		return false
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if Close.has_point(get_global_transform_with_canvas().affine_inverse()*event.position):
			arena.player.progression_pointer_guard=true
			open(false)
	return true

static func seen(world,enemy)->bool:
	if not is_instance_valid(enemy) or not enemy.is_visible_in_tree() or enemy.get_meta("hp",0)<=0:return false
	if is_instance_valid(enemy.art_visual) and not enemy.art_visual.visible:return false
	if not world.get_viewport_rect().has_point(world.get_canvas_transform()*enemy.global_position):return false
	return world.clear_line(world.player.global_position,enemy.global_position)

func at(world:Vector2)->Vector2:
	return offset+world*scale_map

func project(point:Vector2)->Vector2:
	return at(arena.grid.logical_to_world(point))

func polygon(rect:Rect2)->PackedVector2Array:
	var points:=PackedVector2Array()
	for point in arena.grid.rect_polygon(rect):points.append(at(point))
	return points

func row(index:int)->Rect2:
	return Rect2(877,128+index*49,350,46)

func _process(_dt):
	var box:Rect2=arena.grid.world_bounds(Geometry.navigation_rect(arena.state.base.bounds))
	scale_map=minf((Plot.size.x-64.)/box.size.x,(Plot.size.y-50.)/box.size.y)
	offset=Plot.get_center()-box.get_center()*scale_map
	player_at=at(arena.player.global_position)
	var guest:=Road.waiting(arena.state)
	visitor_at=Vector2.INF
	if guest.get("map_id")=="base":
		visitor_at=project(Vector2(guest.logical_position[0],guest.logical_position[1]))
	contacts.clear()
	for enemy in arena.targets:
		if seen(arena,enemy):contacts.append(at(enemy.global_position))
	groups.clear()
	for obj in arena.fixtures:
		if obj.retired:continue
		if not groups.has(obj.kind):groups[obj.kind]=[]
		groups[obj.kind].append(obj)
	selected=""
	var cursor:=pointer
	update_residents(cursor)
	var index:=0
	for key in Symbols:
		if not groups.has(key):continue
		if row(index).has_point(cursor):selected=key
		for unit in groups[key]:
			if at(unit.position).distance_to(cursor)<14. or Geometry2D.is_point_in_polygon(cursor,polygon(unit.logical_rect)):selected=key
		index+=1
	if resident_hover>=0:selected=""
	queue_redraw()

func resident_slot(index:int)->Rect2:
	return Rect2(375+index*76,633,70,46)

func update_residents(cursor:Vector2):
	residents.clear()
	resident_hover=-1
	resident_detail=""
	var nearest:=16.
	for actor in arena.residents:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree():continue
		var data:Dictionary=actor.data()
		if data.get("hp",0)<=0:continue
		var point:=at(actor.global_position)
		var i:=residents.size()
		residents.append({"point":point,"data":data})
		var distance:=cursor.distance_to(point)
		if resident_slot(i).has_point(cursor) or distance<nearest:
			resident_hover=i
			nearest=distance
	if resident_hover>=0:
		var person:Dictionary=residents[resident_hover].data
		var title:=People.identity(arena.state,person)
		resident_detail="%s     生命 %d / %d     防守 %d"%[title,ceili(person.hp),person.max_hp,person.power]

func draw_residents():
	if residents.is_empty():return
	line(Vector2(321,662),"居民",Ice)
	for i in residents.size():
		var active:=i==resident_hover
		var color:=Gold if active else Ice
		var rect:=resident_slot(i)
		var data:Dictionary=residents[i].data
		draw_rect(rect,Color("35444a") if active else Color("1c3039"))
		draw_texture(Works.icon("resident"),rect.position+Vector2(2,3))
		line(rect.position+Vector2(31,27),People.badge_number(data),color,17,38,HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(rect.position+Vector2(4,38),Vector2(62,4)),Ink)
		draw_rect(Rect2(rect.position+Vector2(4,38),Vector2(62.*data.hp/data.max_hp,4)),color)
		var point:Vector2=residents[i].point
		if not Plot.grow(-8).has_point(point):continue
		draw_circle(point,8,Ink)
		draw_circle(point,5,color)
	if resident_hover>=0:
		var point:Vector2=residents[resident_hover].point
		draw_circle(point,18,Gold,false,2.)
		draw_rect(Rect2(13,569,811,42),Ink)
		line(Vector2(25,597),resident_detail,Gold,18)

func line(p:Vector2,content:String,tint:=Paper,px:=17,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(Screen.headline(),p,content,align,width,Layout.readable_size(self,px),tint)

func terrain():
	draw_rect(Plot,Color("0a161c"))
	for i in 21:draw_line(Vector2(24+40*i,76),Vector2(24+40*i,624),Color("17252b"))
	for i in 13:draw_line(Vector2(0,109+40*i),Vector2(849,109+40*i),Color("17252b"))
	var boundary:Array=arena.state.base.bounds
	var ground:=Geometry.bounds_rect(boundary)
	draw_colored_polygon(polygon(Geometry.navigation_rect(boundary)),Color("213035"))
	draw_colored_polygon(polygon(ground),Color("304348"))
	for i in range(1,int(boundary[2])):
		var x:=ground.position.x+i*Geometry.CELL
		draw_line(project(Vector2(x,ground.position.y)),project(Vector2(x,ground.end.y)),Color("394d50"))
	for i in range(1,int(boundary[3])):
		var y:=ground.position.y+i*Geometry.CELL
		draw_line(project(Vector2(ground.position.x,y)),project(Vector2(ground.end.x,y)),Color("394d50"))
	draw_line(project(Vector2(ground.position.x,Geometry.GATE.y)),project(Vector2(ground.end.x+480,Geometry.GATE.y)),Color("637071"),10.)
	for wall in Geometry.wall_rects(boundary):draw_colored_polygon(polygon(wall),Dim)
	line(Vector2(22,114),"基地平面图",Dim)
	var road:=project(Vector2(ground.end.x+252,Geometry.GATE.y))
	line(road+Vector2(18,-11),"入口",Dim)
	if resident_hover<0:
		line(Vector2(22,597),"悬停居民头像或设施名称定位" if not residents.is_empty() else "悬停设施或右侧名称定位",Dim)

func facilities():
	var index:=0
	for key in Symbols:
		if not groups.has(key):continue
		var area:=row(index)
		index+=1
		var offline:=0
		for unit in groups[key]:
			var data:Dictionary=unit.data()
			var down:bool=data.energy<=0. if key=="shield" else data.durability<=0.
			if down:offline+=1
			var color:=Alert if down else (Gold if selected==key else Ice)
			var shape:=polygon(unit.logical_rect)
			draw_colored_polygon(shape,color.darkened(.33))
			shape.append(shape[0])
			draw_polyline(shape,color,3. if selected==key else 1.5)
			var center:=at(unit.position)
			draw_circle(center,13,Ink)
			draw_circle(center,13,color,false,1.5)
			if key==selected:draw_circle(center,19,Gold,false,2.)
			if not pinned.is_empty() and unit.id==pinned:
				draw_circle(center,25,Gold,false,3.)
				draw_line(center+Vector2(0,-27),center+Vector2(0,-43),Gold,3.)
				line(Vector2(435,114),"昨夜受损　/　"+Names[key],Gold)
			line(center+Vector2(-13,7),str(index),color,17,26,HORIZONTAL_ALIGNMENT_CENTER)
		var tone:=Gold if key==selected else Paper
		draw_rect(area,Color("35444a") if key==selected else Color("1c3039"))
		var base:=area.position+Vector2(12,30)
		line(base,str(index),tone)
		draw_texture(Works.icon(Symbols[key]),area.position+Vector2(37,7))
		line(base+Vector2(70,0),Names[key],tone)
		var count:int=groups[key].size()
		var detail:="%d / %d"%[count-offline,count]
		if key=="shield":detail="%d 电"%arena.state.base.shield.energy
		line(base+Vector2(215,0),detail,Alert if offline else Ice,17,111,HORIZONTAL_ALIGNMENT_RIGHT)
	line(Vector2(888,605),"红框标出停用设施",Alert)

func draw_visitor():
	if not visitor_at.is_finite():return
	var side:=1. if visitor_at.x<Plot.get_center().x else -1.
	var spot:=visitor_at+Vector2(58.*side,-63.)
	var badge:=Rect2(spot-Vector2(51,17),Vector2(102,34))
	draw_line(visitor_at,spot,Ink,5.)
	draw_line(visitor_at,spot,Gold,2.)
	draw_circle(visitor_at,10,Ink)
	draw_circle(visitor_at,7,Gold,false,3.)
	draw_rect(badge,Ink)
	draw_rect(Rect2(badge.position,Vector2(3,34)),Gold)
	draw_texture(Works.icon("resident"),badge.position+Vector2(6,1))
	line(badge.position+Vector2(44,24),"林秋",Gold,19)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Ink)
	draw_rect(Rect2(Vector2.ZERO,size),Edge,false,2.)
	draw_rect(Rect2(0,0,92,3),Gold)
	line(Vector2(22,43),"幸存者基地",Paper,24)
	line(Vector2(214,42),"第 %d 天    /    %s"%[arena.state.day,{"morning":"清晨","dusk":"黄昏","night":"守夜"}.get(arena.state.phase,"基地")],Gold,19)
	draw_rect(Close,Edge if Close.has_point(pointer) else Color("293e46"))
	line(Close.position+Vector2(0,27),"M  关闭",Paper,18,Close.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	line(Vector2(888,111),"设施",Dim)
	line(Vector2(1051,111),"可用 / 总数",Dim,17,164,HORIZONTAL_ALIGNMENT_RIGHT)
	terrain()
	facilities()
	draw_residents()
	draw_visitor()
	for p in contacts:
		if Plot.grow(-7.).has_point(p):
			draw_circle(p,7,Ink)
			draw_circle(p,4.8,Alert)
	var aim:Vector2=arena.player.visual.aim
	var side:=aim.orthogonal()
	draw_circle(player_at,12,Ink)
	draw_colored_polygon(PackedVector2Array([player_at+aim*12,player_at-aim*7+side*7,player_at-aim*4,player_at-aim*7-side*7]),Paper)
	draw_line(Vector2(0,624),Vector2(1248,624),Edge,1.)
	draw_circle(Vector2(31,655),5,Paper)
	line(Vector2(47,662),"当前位置")
	draw_circle(Vector2(187,655),5,Alert)
	line(Vector2(203,662),"视野内敌人")
	line(Vector2(877,662),"地图开启时，时间仍在继续",Gold)
