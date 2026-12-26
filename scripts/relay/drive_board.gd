extends Control
## 黄昏配电图只生成一份报价。塔位按真实投影绘制，图上连线不改变供电规则。
const Screen=preload("res://scripts/relay/screen.gd")
const Geometry=preload("res://scripts/base/base_geometry.gd")
const Drive=preload("res://scripts/base/turret_drive.gd")
const Art=preload("res://scripts/relay/supplies.gd")
const Names=preload("res://scripts/relay/yard_markers.gd")
const Paper=Color("d9c99f")
const Ink=Color("292e2b")
const Red=Color("963521")
const Soft=Color("837b62")
const Sheet=Rect2(0,0,564,400)
const Fixture=preload("res://scripts/base/actors/defense_fixture.gd")
const Rays:=144
var positions:Dictionary={}
var coverage:=PackedVector2Array()
var charge:Dictionary={}
var shell
var arena
var mode:String
var region:String
var spawn:String
var receiver:bool
var quote:Callable
var fee:int
var original:Dictionary
var offer:Dictionary
var old:Dictionary
var updated:Dictionary
var towers:Array[String]=[]
var dots:Dictionary={}
var source:=Vector2.ZERO
var ratio:=1.
var center:=Vector2.ZERO
var install:Button
var back:Button
var overview:=false
var choose:Callable
var pickable:=false
var init_tower:=""
const Desk=preload("res://scripts/relay/field_desk.gd")
const Trace=preload("res://scripts/relay/route_paper.gd")

func preview(parent:Control,world,plan:Dictionary,request:Dictionary,go:Callable):
	overview=true
	arena=world
	old=plan
	offer=request
	choose=go
	custom_minimum_size=Vector2(338,223)
	parent.add_child(self)
	set_physics_process(false)
	measure()
	pickable=not towers.is_empty() and not Drive.available(arena.state).is_empty()
	if pickable:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tooltip_text="点炮塔比较装匣前后的变化"
	else:mouse_filter=Control.MOUSE_FILTER_IGNORE

func measure():
	var box:Rect2=arena.grid.world_bounds(Geometry.bounds_rect(arena.state.base.bounds))
	ratio=minf((270. if overview else 466.)/box.size.x,(157. if overview else 278.)/box.size.y)
	center=(Vector2(147,111) if overview else Vector2(253,198))-box.get_center()*ratio
	for fixture in arena.fixtures:
		if not is_instance_valid(fixture) or fixture.retired:continue
		var loc:Vector2=at(fixture.position)
		if fixture.kind=="warehouse":source=loc
		if fixture.kind!="turret":continue
		dots[fixture.id]=loc
		positions[fixture.id]=fixture.position
		if Drive.can_fit(arena.state.base,fixture.id):towers.append(fixture.id)

func open(owner_shell,action:String,area:String,point:String,listen:bool,request:Dictionary,assess:Callable,price:int):
	shell=owner_shell
	arena=shell.arena
	mode=action
	region=area
	spawn=point
	receiver=listen
	original=request.duplicate(true)
	quote=assess
	fee=price
	shell.clear("",1000)
	var frame:=Screen.frame()
	frame.bg_color=Desk.Ink
	frame.border_color=Desk.Brass
	shell.panel.add_theme_stylebox_override("panel",frame)
	custom_minimum_size=Vector2(944,470)
	shell.rows.add_child(self)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	measure()
	old=quote.call(arena.state,shell.coordinator.services.cycle,fee)
	control("‹",Rect2(584,10,48,46),step.bind(-1)).disabled=towers.size()<2
	control("›",Rect2(894,10,48,46),step.bind(1)).disabled=towers.size()<2
	install=control("预装到这座塔",Rect2(584,415,358,49),accept,true)
	back=control("不安装",Rect2(0,415,266,49),finish.bind({}))
	control("返回评估",Rect2(280,415,284,49),finish.bind(original))
	shell.message_line()
	if not towers.is_empty():pick(init_tower if init_tower in towers else (request.tower if request.get("tower","") in towers else towers[0]))
	else:install.disabled=true

func control(label:String,r:Rect2,call:Callable,hot:=false)->Button:
	var b:Button=shell.button(label,call,hot)
	b.reparent(self,false)
	Desk.button(b,hot)
	b.position=r.position
	b.size=r.size
	return b

func pick(id:String):
	offer=Drive.offer(arena.state,id)
	install.disabled=offer.is_empty()
	updated=quote.call(arena.state,shell.coordinator.services.cycle,fee,offer)
	coverage.clear()
	charge={} if offer.is_empty() else capacitor_view(arena.state.base.buildings[id],old.usable)
	set_physics_process(mode=="manual" and not offer.is_empty())
	queue_redraw()

# The capacitor only buys shots in manual combat. Automatic defense uses
# the shared reserve and never simulates a particular tower's projectiles.
static func capacitor_view(building:Dictionary,reserve:float)->Dictionary:
	var cap:Dictionary=building.get("capacitor",{})
	var energy:=float(cap.get("energy",0.))
	var maximum:=float(cap.get("capacity",Fixture.Capacity))
	var cost:=float(Drive.config.shot_energy)
	var wait:=Fixture.needs_charge(cap,cost)
	var needed:=maxf(0.,maximum-energy) if wait else 0.
	return {"energy":energy,"capacity":maximum,"needed":needed,
		"short":maxf(0.,needed-maxf(0.,reserve)),
		"shots":0 if wait and needed>0. else floori((energy+1e-8)/cost),
		"normal":0 if energy<maximum and Fixture.needs_charge(cap,Fixture.BaseCost) else floori((energy+1e-8)/Fixture.BaseCost)}

static func charge_note(view:Dictionary,multiple:bool)->String:
	if view.shots>0:return "塔内余电够打 %d 发"%view.shots
	if view.short>0.:
		var amount:=String.num(ceilf(view.short*100.-1e-8)/100.,2).trim_suffix(".0")
		return "充不满，还缺 %s 电"%amount if not multiple else "充不满，至少还缺 %s 电"%amount
	if multiple:return "多塔共用储电，充满才能开火"
	return "开夜先充满，再开火"

func _physics_process(_delta:float):
	set_physics_process(false)
	if overview or offer.is_empty() or not is_visible_in_tree():return
	var origin:Vector2=positions[offer.tower]
	var radius:=Fixture.TargetRange
	# Sample once per selection in physics space. Nothing is read from enemies.
	for i in Rays:
		var to:=origin+Vector2.from_angle(TAU*i/Rays)*radius
		var hit:Dictionary=arena.targeting_obstacle(origin,to)
		coverage.append(center+hit.get("position",to)*ratio)
	queue_redraw()

func draw_field():
	if coverage.size()!=Rays:return
	draw_colored_polygon(coverage,Color("16776950"))
	var line:=coverage.duplicate()
	line.append(line[0])
	draw_polyline(line,Color("17594e"),2.)

func tower_notes():
	# A single legend remains outside the buildable grid even at the largest base size.
	draw_line(Vector2(18,332),Vector2(545,332),Soft,1.)
	if mode!="manual":
		words(22,360,"自动防守",Ink,19,true)
		words(142,360,"怪潮战力  "+value(old.enemy),Ink,18,true)
		words(355,360,"可用电  "+value(old.usable),Ink,18,true)
		words(22,387,"按全线战力结算，不看塔位和塔内余电。",Ink)
		return
	draw_rect(Rect2(22,344,17,14),Color("26705e"))
	words(48,357,"索敌范围",Ink,17,true)
	words(172,357,"塔内  "+value(charge.energy)+" / "+value(charge.capacity),Ink,17,true)
	words(353,357,"可用电  "+value(old.usable),Ink,17,true)
	words(22,385,"虚线表示供电" if old.usable>0. else "基地断电",Ink if old.usable>0. else Red,16,true)
	words(210,385,charge_note(charge,towers.size()>1),Red if charge.short>0. else Ink,18,true)

func step(dir:int):
	if towers.is_empty():return
	pick(towers[posmod(towers.find(offer.get("tower",""))+dir,towers.size())])

func accept():
	if offer.is_empty() or offer!=Drive.offer(arena.state,offer.tower) or quote.call(arena.state,shell.coordinator.services.cycle,fee,offer)!=updated:
		shell.status.text="库存或供电已变，返回评估再选一次。"
		return
	if mode=="manual" and charge!=capacitor_view(arena.state.base.buildings[offer.tower],updated.usable):
		shell.status.text="塔内电量已变，请重新确认。"
		pick(offer.tower)
		return
	finish(offer)

func finish(request:Dictionary):
	if not is_visible_in_tree() or shell.mounting or shell.mount_queued:return
	shell.confirm_night(mode,region,spawn,receiver,request)

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var best:=15. if overview else 21.
		var id:=""
		for key in dots:
			var distance:float=event.position.distance_to(dots[key])
			if distance<best:
				best=distance
				id=key
		if id in towers:
			if overview:
				if pickable:choose.call(id)
			else:pick(id)
		accept_event()

func at(world:Vector2)->Vector2:return (center+world*ratio).round()
func project(point:Vector2)->Vector2:return at(arena.grid.logical_to_world(point))
func poly(rect:Rect2)->PackedVector2Array:
	var ps:=PackedVector2Array()
	for p in arena.grid.rect_polygon(rect):ps.append(at(p))
	return ps

func words(x:int,y:int,s:String,color:Color,px:=17,bold:=false):
	var font_size:=preload("res://scripts/ui/pixel_layout.gd").readable_size(self,px)
	draw_string(Screen.headline() if bold else Screen.Kit.pixel_font(),Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func value(v:float)->String:return String.num(v,2).trim_suffix(".0")

func _draw():
	if not is_instance_valid(arena):return
	if overview:
		Trace.sheet(self,Rect2(0,3,338,216),true)
		words(13,37,"夜防",Ink,18,true)
		words(257,37,"%02d 级"%old.stage,Red,17,true)
	else:
		Trace.sheet(self,Sheet)
		draw_rect(Rect2(18,17,139,33),Ink)
		words(29,41,"夜防配电图",Paper,21,true)
		words(440,41,"第 %02d 夜"%arena.state.day,Ink,19,true)
	var bounds:Array=arena.state.base.bounds
	var ground:=Geometry.bounds_rect(bounds)
	draw_colored_polygon(poly(ground),Color("c7b992"))
	for i in range(1,int(bounds[2])):
		var x:=ground.position.x+Geometry.CELL*i
		draw_line(project(Vector2(x,ground.position.y)),project(Vector2(x,ground.end.y)),Color("afa47f"))
	for i in range(1,int(bounds[3])):
		var y:=ground.position.y+Geometry.CELL*i
		draw_line(project(Vector2(ground.position.x,y)),project(Vector2(ground.end.x,y)),Color("afa47f"))
	draw_field()
	for wall in Geometry.wall_rects(bounds):draw_colored_polygon(poly(wall),Ink)
	for unit in arena.fixtures:
		if not is_instance_valid(unit) or unit.retired or unit.kind=="turret":continue
		var shape:=poly(unit.logical_rect)
		draw_colored_polygon(shape,Ink if unit.kind=="warehouse" else Soft)
	var gate:=project(Vector2(ground.end.x,Geometry.GATE.y))
	for side in [-1.,1.]:
		draw_line(gate+Vector2(11,-4),gate+Vector2(27,-12+side*7),Red,4.)
	draw_line(gate+Vector2(15,-6),gate+Vector2(54,-26),Red,4.)
	words(int(gate.x)+14,int(gate.y)-34,"入口",Red,16,true)
	if not offer.is_empty() and old.usable>0.:
		var end:Vector2=dots[offer.tower]
		var turn:=Vector2(end.x,source.y)
		for pair in [[source,turn],[turn,end]]:
			if pair[0]!=pair[1]:draw_dashed_line(pair[0],pair[1],Red,3.,8.)
	draw_rect(Rect2(source-Vector2.ONE*12,Vector2.ONE*24),Ink)
	draw_texture_rect(Art.icon("hud_station"),Rect2(source-Vector2.ONE*12,Vector2.ONE*24),false)
	if not old.station or old.usable<=0:draw_line(source-Vector2(13,13),source+Vector2(13,13),Red,4.)
	for id in dots:
		var spot:Vector2=dots[id]
		if id==offer.get("tower",""):continue
		draw_circle(spot,10.,Ink)
		if id in towers:
			if overview:draw_circle(spot,4.,Paper)
			else:draw_texture_rect(preload("res://scripts/relay/signals.gd").icon("emplacement"),Rect2(spot-Vector2(12,12),Vector2(24,24)),false)
		else:
			for direction in [-1,1]:
				var v:=Vector2(6*direction,6)
				draw_line(spot-v,spot+v,Paper,2.)
	if overview:
		if not offer.is_empty():
			var socket:Vector2=dots.get(offer.tower,source)
			draw_circle(socket,17,Red)
			draw_texture_rect(Art.icon("drive"),Rect2(socket-Vector2.ONE*15,Vector2.ONE*30),false)
		words(13,202,"断电" if not old.station or old.usable<=0 else ("已预装" if not offer.is_empty() else "选塔" if pickable else "入口警戒"),Red if old.usable<=0 else Ink,16,true)
		return
	if offer.is_empty():return
	var here:Vector2=dots[offer.tower]
	draw_circle(here,19,Red)
	draw_circle(here,15,Paper)
	draw_texture_rect(Art.icon("drive"),Rect2(here-Vector2(16,16),Vector2(32,32)),false)
	tower_notes()
	words(713,43,Names.facility_name("turret",offer.tower),Screen.PAPER,21,true)
	draw_texture_rect(Art.icon("drive"),Rect2(586,67,52,52),false)
	words(646,99,"驱动匣 × 1    "+("背包" if offer.source=="bag" else "仓库"),Screen.PAPER,19,true)
	words(706,150,"原装",Color("aab9b2"))
	words(845,150,"装匣后",Screen.AMBER)
	var rows:=[["射击间隔",value(Fixture.BaseInterval)+" 秒",value(Drive.config.interval)+" 秒"],["每发耗电",value(Fixture.BaseCost),value(Drive.config.shot_energy)]]
	if mode=="manual":
		rows.append(["现可开火","%d 发"%charge.normal,"%d 发"%charge.shots])
		rows.append(["充满可打","%d 发"%floori(charge.capacity/Fixture.BaseCost),"%d 发"%floori(charge.capacity/Drive.config.shot_energy)])
	else:
		rows=[["自动战力",value(old.power),value(updated.power)],["自动用电",value(old.cost),value(updated.cost)],
			["防守形势",old.label,updated.label],["战后余电" if old.station else "停用储电",value(old.remaining),value(updated.remaining)]]
	for i in rows.size():
		var y:=180+i*34
		draw_line(Vector2(586,y-22),Vector2(930,y-22),Color("3b4c47"))
		words(590,y,rows[i][0],Screen.PAPER)
		words(707,y,rows[i][1],Screen.PAPER)
		words(841,y,rows[i][2],Screen.AMBER,18,true)
	if mode=="manual":
		var warning:bool=charge.short>0. or (charge.shots>0 and old.usable<=0)
		var note:="装匣只提速，不增加射程。"
		if charge.short>0.:note="装匣后电不够，无法开火。" if charge.normal>0 else "储电不足，这座塔无法开火。"
		elif charge.shots>0 and old.usable<=0:note="基地断电，打完就停。"
		elif charge.needed>0.:note="这座塔要先充 %s 电。"%value(charge.needed)
		words(588,326,note,Color("ffa17f") if warning else Screen.ICE,18,true)
		words(588,361,"确认开夜耗 1 匣，只用一晚。",Screen.PAPER)
		words(588,389,"索敌范围会被建筑和外墙挡住。",Color("aab9b2"))
		return
	var reason:="确认行动时消耗 1 个驱动匣。"
	if not old.station:reason="能源站已毁，无法供电。"
	elif old.usable<=0:reason="没电，自动防守无法开火。"
	elif updated.power<old.power:reason="电量不足，装匣后自动战力更低。"
	elif updated.power<updated.raw:reason="电量不足，无法发挥全部战力。"
	words(588,326,reason,Screen.ICE if updated.power>=updated.raw else Color("ffa17f"),18,true)
	words(588,361,"只提速一晚，开夜前可以撤回。",Screen.PAPER)
	words(588,389,"塔的位置只影响亲自守夜。",Color("aab9b2"))
