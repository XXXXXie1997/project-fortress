extends "res://scripts/world/maps/map_view.gd"
## The map uses the arena's projected points and projects only logical terrain.
const Screen=preload("res://scripts/relay/screen.gd")
const Layout=preload("res://scripts/ui/pixel_layout.gd")
const Marks=preload("res://assets/runtime/relay/waypoints.png")
const Icons=["spawn","extraction","exit","locked","travel","objective","death","notes"]
const Paper=Screen.PAPER
const Gold=Screen.AMBER
const Ice=Screen.ICE
const Ink=Color("0b171e")
const Line=Color("344951")
const Dim=Color("a8bbb8")
const Danger=Color("fa856c")
const Tones={"spawn":Color("ddd6a7"),"extraction":Color("8ceaab"),"exit":Gold,"locked":Dim,
	"travel":Ice,"objective":Color("ffd552"),"death":Danger}
const Type={"spawn":"出发","extraction":"撤离","travel":"传送","exit":"出口","objective":"任务","death":"遗物"}
const Bags=preload("res://scripts/relay/recovery_bags.gd")
const Sample=preload("res://scripts/game/session/freight_sample.gd")
const Names={"suburbs":"城郊","armory":"武器库","city":"废弃城区"}
const MaxRows=9
const Close=Rect2(1113,12,118,40)
const ReturnButton=Rect2(1041,643,190,40)
var home_path=preload("res://scripts/relay/return_path.gd").new()
const Guide=preload("res://scripts/relay/objective_guide.gd")
var jobs:Array=[]
var hud
var regular:Font
var heavy:Font
var expanded:=false
var hit_left:=0.
var last_hp:=-1.
var offset:=Vector2.ZERO
var player_at:=Vector2.ZERO
var contacts:=PackedVector2Array()
var first:=0
var pointer:=Vector2(-1,-1)
var hover:=-1
var traveling:=false
var status_line:Label
var cost_line:Label
var destinations:Array[Button]=[]
var terrain:=Control.new()
var terrain_key:=""
var territory:Dictionary
var chart_area:=Rect2()

func _ready():
	hud=get_parent()
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	regular=Screen.Kit.pixel_font()
	heavy=Screen.headline()
	terrain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	terrain.show_behind_parent=true
	add_child(terrain)
	terrain.draw.connect(draw_terrain)

func _physics_process(dt:float):
	if not is_instance_valid(arena):return
	home_path.update(arena,dt)
	if not expanded:return
	var hp:float=arena.state.player.vitals.hp
	var handling=arena.player.handling
	var hit:bool=hp<last_hp or (is_instance_valid(handling) and handling.damage_flash>0.)
	hit_left=1.8 if hit else maxf(0.,hit_left-dt)
	last_hp=hp

func arrange():
	expanded=hud.full_map
	if not expanded:
		hit_left=0.
		last_hp=-1.
	mouse_filter=Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	size=Vector2(1248,688) if expanded else Vector2(256,163)
	position=Vector2(16,16) if expanded else Vector2(1000,24)
	hud.map_title.hide()
	hud.map_help.hide()
	if hud.menu.visible and is_instance_valid(status_line):
		var height:float=clampf(hud.choices.get_combined_minimum_size().y+42.,200.,420.)
		hud.menu.size=Vector2(582,height)
		hud.menu.position=Vector2(349,roundf((720.-height)*.5))
		update_travel()
	if not arena.state.expedition.get("active",false):return
	var id:String=arena.state.expedition.map_id
	var key:=id+str(expanded)
	if key!=terrain_key:
		if home_path.region!=id:home_path.clear()
		territory=arena.catalog[id]
		var extent=Vector2(territory.size[0],territory.size[1])
		bounds=arena.projection.world_bounds(Rect2(Vector2.ZERO,extent))
		chart_area=Rect2(0,76,849,548) if expanded else Rect2(0,0,256,126)
		var safe:=chart_area.grow(-26 if expanded else -9)
		factor=minf(safe.size.x/bounds.size.x,safe.size.y/bounds.size.y)
		offset=chart_area.get_center()-bounds.get_center()*factor
		terrain.size=size
		terrain_key=key
		terrain.queue_redraw()
		first=0
		pointer=Vector2(-1,-1)
	queue_redraw()

func map_point(world:Vector2)->Vector2:
	return offset+world*factor

func route_input(event:InputEvent)->bool:
	var shell=arena.session_context.shell
	if shell.panel.visible or not arena.ready_world:return false
	if event is InputEventMouse and shell.save_notice.visible and shell.save_notice.get_global_rect().has_point(event.position):
		return false
	if hud.menu.visible:
		if event.is_action_pressed("cancel"):
			if not traveling:hud.close_menu()
			return true
		return event is InputEventAction or (event is InputEventKey and event.physical_keycode not in [KEY_ENTER,KEY_SPACE,KEY_TAB,KEY_UP,KEY_DOWN])
	if shell.interface_open(false):
		return event.is_action_pressed("interact") or event.is_action_pressed("map")
	if event.is_action_pressed("map") or (hud.full_map and event.is_action_pressed("cancel")):
		hud.full_map=not hud.full_map
		arrange()
		return true
	if not hud.full_map:
		return event.is_action_pressed("interact") and not hud.opened and shell.offer_extraction()
	if event.is_action_pressed("inventory") or event.is_action_pressed("quests") or event.is_action_pressed("talents"):
		hud.full_map=false
		arrange()
		return false
	if event is InputEventMouse:pointer=get_global_transform_with_canvas().affine_inverse()*event.position
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and Close.has_point(pointer):
			arena.player.progression_pointer_guard=true
			hud.full_map=false
			arrange()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			arena.player.progression_pointer_guard=true
			select_route(pointer)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			first=clampi(first+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,maxi(0,labels.size()-row_limit()))
	return true

# 从任务记录打开时总是显示路线，重复查看不取消。沿用大地图的目标和寻路。
func show_job_route(id:String,instance:int,returning:bool)->bool:
	if not arena.ready_world or traveling or hud.menu.visible:return false
	var trip:Dictionary=arena.state.expedition
	if not trip.get("active",false) or arena.loaded_map!=trip.map_id:return false
	for job in jobs:
		if job.id!=id or job.order!=instance or job.done!=returning:continue
		if returning:
			home_path.clear()
			home_path.toggle(territory)
		elif job.current and job.objective=="reach":
			read_markers()
			var index:=labels.find_custom(func(entry):return entry.get("order",-1)==instance and entry.has("objective"))
			if index<0:return false
			home_path.clear()
			home_path.toggle_job(territory,labels[index])
		else:return false
		hud.full_map=true
		arrange()
		return true
	return false

func select_route(point:Vector2):
	if ReturnButton.has_point(point):
		home_path.toggle(territory)
		return
	for i in labels.size():
		var entry:Dictionary=labels[i]
		var row:=i-first
		var hit_badge:bool=entry.has("badge") and entry.badge.has_point(point)
		var hit_row:bool=row>=0 and row<label_rects.size() and label_rects[row].has_point(point)
		if not hit_badge and not hit_row:continue
		if entry.kind=="extraction":home_path.toggle(territory)
		elif entry.kind=="death":home_path.toggle_drop(territory,arena.state,entry.id)
		elif entry.has("objective"):home_path.toggle_job(territory,entry)
		return

func route_color()->Color:
	if home_path.order==home_path.DROP:return Tones.death
	return Tones.extraction if home_path.objective.is_empty() else Tones.objective

func text_at(where:Vector2,content:String,color:=Paper,px:=16,bold:=false,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(heavy if bold else regular,where,content,align,width,Layout.readable_size(self,px),color)

func glyph(at:Vector2,id:String):
	draw_texture_rect_region(Marks,Rect2(at.round()-Vector2(14,14),Vector2(28,28)),Rect2(Icons.find(id)*28,0,28,28))

func point_for(array:Array)->Vector2:
	return map_point(Vector2(array[0],array[1]))

func mark(id:String,kind:String,where:Array,title:String,tag:String="",locked:=false):
	var icon: String="locked" if locked else kind
	labels.append({"id":id,"kind":kind,"icon":icon,"point":point_for(where),"text":Type[kind]+" · "+title,
		"title":title,"color":Tones[icon],"tag":tag})

func mark_story(id:String,where:Array,title:String,tag:String):
	var tracking:bool=home_path.order==home_path.STORY and home_path.objective.get("id")==id
	mark(id,"objective",where,title,"指路中" if tracking else tag)
	labels.back().merge({"active":true,"objective":{"id":id,"position":where},"order":home_path.STORY})

func read_markers():
	labels.clear()
	label_rects.clear()
	contacts.clear()
	recommended_regions.clear()
	var id:String=arena.state.expedition.map_id
	var world:Dictionary=arena.state.world.exploration
	for job in jobs:
		if not job.current or job.objective!="reach": continue
		for objective in territory.objectives:
			if job.target!=objective.quest_target:continue
			var tag:String="已调查" if job.done else ("主线" if job.main else "委托")
			mark(objective.id,"objective",objective.position,job.get("step_title",job.name),tag)
			if job.has("step_point"):labels.back().point=map_point(job.step_point)
			labels.back().color=Dim if job.done else Tones.objective
			labels.back().active=not job.done
			if not job.done:
				labels.back().objective=objective
				labels.back().order=job.order
				if home_path.order==job.order:
					labels.back().tag="指路中"
					if not home_path.points.is_empty():labels.back().point=map_point(home_path.target)
			break
	if id=="suburbs" and Guide.Road.signal_known(arena.state):
		for event in territory.events:
			if event.id!=Guide.Road.STOP:continue
			mark_story(event.id,event.position,"十七路电台","可选 · 收听")
			break
	var driver:=Guide.Road.waiting(arena.state)
	var at_depot:bool=driver.get("map_id")=="armory"
	if id=="armory" and at_depot:
		mark_story(driver.id,arena.projection.project_array(driver.logical_position),"维修坪·林秋","交谈")
	for key in world.death_bags:
		var bag:Dictionary=world.death_bags[key]
		if bag.map_id!=id or bag.expires_day<=arena.state.day:continue
		var days:=int(bag.expires_day)-int(arena.state.day)
		var empty:=not Bags.has_cargo(arena.state,key,id)
		if empty and not expanded:continue
		var title:="遗物袋已空" if empty else "遗物袋"
		if expanded and Sample.in_drop(arena.state,key):title="遗物袋 · 报站钟"
		mark(key,"death",bag.position,title,"剩 %d 天"%days)
		if empty:
			labels.back().color=Dim
		else:
			var entry:Dictionary=labels.back()
			entry.order=home_path.DROP
			entry.active=home_path.follows(entry)
			if expanded:
				var data:=Bags.inspect(arena.state,key,id)
				if not data.is_empty():
					entry.text=Bags.summary(data)
					var first_name:=Bags.Catalog.item_name(data.types[0])
					if title=="遗物袋":
						entry.summary="遗物袋 · "+first_name if first_name.length()<=3 else first_name
	for kind in ["extraction","exit","spawn","travel"]:
		for key in territory.points:
			var p:Dictionary=territory.points[key]
			if p.kind!=kind:continue
			if kind=="spawn" and key not in world.spawns[id]:continue
			if kind=="travel" and not world.travel.has(id+":"+key):continue
			var lock:bool=kind=="exit" and p.target_map not in world.unlocked
			var tag: String={"extraction":"回基地","exit":"未解锁" if lock else "换区","spawn":"已发现","travel":"耗 15 电"}[kind]
			var next_job:bool=kind=="exit" and not lock and jobs.any(func(j): return not j.done and j.area==p.target_map)
			var home:bool=kind=="extraction" and jobs.any(func(j): return j.done and j.stock.get("missing",0)==0)
			var meet:bool=kind=="exit" and not lock and at_depot and p.target_map=="armory"
			if meet:tag="任务·林秋" if next_job else "找林秋"
			elif next_job:tag="有任务"
			elif home:tag="回去存物资" if jobs.any(func(j):return j.get("deposit",0)>0) else "回去交任务"
			mark(key,kind,p.position,p.label,tag,lock)
			labels.back().active=next_job or home or meet
	for enemy in arena.targets:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.get_meta("hp",0)<=0:continue
		if not enemy.is_visible_in_tree() or not arena.enemy_visible_to_player(enemy):continue
		if is_instance_valid(enemy.art_visual) and not enemy.art_visual.visible:continue
		contacts.append(map_point(enemy.position))
	player_at=map_point(arena.player.position)
	if expanded:
		for job in jobs:
			if job.done or job.objective=="reach":continue
			var region:String=Guide.Areas.get(job.area,"任意地图")
			recommended_regions.append({"name":region+" · "+job.name,"region":job.area,"count":job.count-job.amount})

func _draw():
	if not arena.ready_world or not arena.state.expedition.get("active",false) or territory.is_empty():return
	read_markers()
	home_path.draw_map(self,route_color())
	if expanded:
		draw_header()
		place_badges()
		draw_index()
		draw_badges()
	else:
		draw_mini()
	for point in contacts:
		var r:=4. if expanded else 2.6
		draw_circle(point,r+1.4,Ink)
		draw_circle(point,r,Danger)
	draw_player()

func draw_player():
	var aim:Vector2=arena.player.visual.aim.normalized()
	if aim.is_zero_approx():aim=Vector2.RIGHT
	var side:=aim.orthogonal()
	var s:=1. if expanded else .64
	var tip:=player_at+aim*14.*s
	var foot:=player_at-aim*7.*s
	draw_circle(player_at,13.*s,Ink)
	draw_arc(player_at,13.*s,0,TAU,24,Ice,1.5)
	draw_colored_polygon(PackedVector2Array([tip,foot+side*7.*s,player_at-aim*3.*s,foot-side*7.*s]),Paper)

const RoutePaper=preload("res://scripts/relay/route_paper.gd")
func draw_mini():
	var taken:=[player_at]
	var ordered:=labels.duplicate()
	ordered.sort_custom(func(a,b):return (a.kind=="extraction" and b.kind!="extraction") or (a.kind!="extraction" and b.kind!="extraction" and a.get("active",false) and not b.get("active",false)))
	for entry in ordered:
		var pt:Vector2=entry.point.round()
		var dir:Vector2=player_at.direction_to(pt)
		if dir.is_zero_approx():dir=Vector2.UP
		for i in 12:
			if taken.all(func(q):return q.distance_to(pt)>=16.):break
			pt=(entry.point+dir.rotated(i*.98)*(18.+floorf(i*.25)*6.)).round().clamp(Vector2(10,12),Vector2(245,114))
		if pt.distance_to(entry.point)>2.:draw_line(entry.point,pt,RoutePaper.Ink,1.)
		taken.append(pt)
		RoutePaper.pin(self,pt,entry.icon,entry.get("active",false))
		if entry.kind=="extraction" and entry.point.distance_to(player_at)>16.:
			var p:=player_at+dir*12.
			var fin:=dir.orthogonal()*4.
			var mark:=PackedVector2Array([p+fin,p+dir*5.,p-fin])
			draw_polyline(mark,Ink,5.)
			draw_polyline(mark,RoutePaper.Mint,2.)
	if home_path.region.is_empty():
		text_at(Vector2(12,151),Names[territory.id],Paper,17,true)
	else:
		var returning:bool=home_path.objective.is_empty()
		var kind:="extraction" if returning else "objective"
		if home_path.order==home_path.DROP:kind="death"
		RoutePaper.pin(self,Vector2(19,145),kind,true)
		var destination:String="撤离回基地" if returning else home_path.title
		if home_path.objective.get("id")==Guide.Road.DRIVER:destination="找林秋"
		text_at(Vector2(36,151),destination if not home_path.points.is_empty() else "暂时无法指路",route_color(),17,true,146)
	text_at(Vector2(192,151),"M",Gold,16,true)
	draw_texture(preload("res://scripts/relay/signals.gd").icon("chart"),Vector2(215,132))

func draw_header():
	draw_rect(Rect2(0,0,1248,62),Color("14252e"))
	draw_rect(Rect2(0,0,5,62),Gold)
	glyph(Vector2(35,31),"notes")
	text_at(Vector2(62,41),territory.title.replace("：","  /  "),Paper,25,true)
	var period:="昼间探索" if arena.state.expedition.period=="day" else "夜间探索"
	if not arena.session_context.shell.save_notice.visible:text_at(Vector2(487,39),"第 %d 天    ·    %s"%[arena.state.day,period],Dim,17)
	if hit_left>0.:
		var vitals:Dictionary=arena.state.player.vitals
		draw_rect(Rect2(857,12,244,40),Color("522529"))
		draw_texture_rect(preload("res://scripts/relay/supplies.gd").icon("hud_heart"),Rect2(866,18,28,28),false)
		text_at(Vector2(901,39),"受击  %d / %d"%[ceili(vitals.hp),vitals.max_hp],Paper,17,true,194,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		text_at(Vector2(863,39),"地图打开时世界仍在运行",Gold,16,true)
	draw_rect(Close,Color("3a5059") if Close.has_point(pointer) else Color("263943"))
	text_at(Vector2(Close.position.x,39),"关闭  M",Paper,17,true,Close.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(0,638,1248,50),Color("14252e"))
	var key_x:=18.
	for key in ["extraction","exit","spawn","travel","objective","death"]:
		glyph(Vector2(key_x+14,663),key)
		text_at(Vector2(key_x+38,670),Type[key],Tones[key],16,true)
		key_x+=110
	draw_circle(Vector2(696,663),5.,Danger)
	text_at(Vector2(714,670),"可见敌人",Paper)
	var enabled:bool=not home_path.region.is_empty() and home_path.objective.is_empty()
	var route_note:="撤离回基地"
	if not home_path.region.is_empty():
		route_note="到撤离点按 F" if enabled else "再点一次取消"
		if home_path.points.is_empty():route_note="暂时无法指路"
	text_at(Vector2(843,670),route_note,Dim,16,true,184,HORIZONTAL_ALIGNMENT_CENTER)
	var hot:=ReturnButton.has_point(pointer)
	draw_rect(ReturnButton,Tones.extraction if enabled else Color("305a54") if hot else Color("20423e"))
	glyph(ReturnButton.position+Vector2(24,20),"extraction")
	text_at(Vector2(1084,670),"关闭撤离路线" if enabled else "显示撤离路线",Ink if enabled else Tones.extraction,17,true,138,HORIZONTAL_ALIGNMENT_CENTER)

func row_limit()->int:
	return MaxRows-maxi(0,ceili((recommended_regions.size()*29.-84.)/43.))

func draw_index():
	draw_rect(Rect2(863,76,385,548),Color("14252e"))
	draw_rect(Rect2(863,76,66,3),Ice)
	text_at(Vector2(880,115),"地点索引",Paper,21,true)
	var n:=labels.size()
	if labels.any(func(e):return e.has("objective") or e.get("order",-1)==home_path.DROP):
		text_at(Vector2(992,115),"点击指路",Gold,16,true)
	var visible_count:=mini(n,row_limit())
	first=clampi(first,0,n-visible_count)
	var right:="共 %d 处"%n if n<=visible_count else "滚轮    %d–%d / %d"%[first+1,first+visible_count,n]
	text_at(Vector2(1012,115),right,Dim,16,false,219,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in visible_count:
		var area:=Rect2(876,132+i*43,359,40)
		label_rects.append(area)
		if area.has_point(pointer):hover=i+first
	for i in visible_count:
		var rank:=first+i
		var entry:Dictionary=labels[rank]
		var area:Rect2=label_rects[i]
		var y:=area.position.y+20.
		draw_rect(area,Color("2d4850") if rank==hover else Color("1a3039") if i%2==0 else Color("172a33"))
		if home_path.follows(entry):draw_rect(area,entry.color,false,2.)
		if entry.get("active",false):
			draw_rect(area,Color("f5bd5517"))
			draw_rect(Rect2(area.position,Vector2(3,40)),entry.color)
		text_at(Vector2(886,y+6),"%02d"%(rank+1),Dim,15,true)
		glyph(Vector2(932,y),entry.icon)
		text_at(Vector2(956,y+7),entry.get("summary",entry.title),Paper,17,true,169)
		text_at(Vector2(1124,y+7),entry.tag,entry.color,15,true,100,HORIZONTAL_ALIGNMENT_RIGHT)
	if not recommended_regions.is_empty():
		var top:=604-29*recommended_regions.size()
		draw_rect(Rect2(880,top-33,348,1),Line)
		text_at(Vector2(881,top-8),"可以去这里找",Ice,17,true)
		for n_job in recommended_regions.size():
			var hint:Dictionary=recommended_regions[n_job]
			text_at(Vector2(881,top+21+n_job*29),"%s  ×%d"%[hint.name,hint.count],Paper,16,false,352)
	else:
		draw_rect(Rect2(880,539,348,1),Line)
		if hover<0:text_at(Vector2(881,576),"移动鼠标至索引可定位",Dim)
		else:
			var mark_pos:Vector2=(labels[hover].point-chart_area.position)/chart_area.size
			var address:="ABCDE"[clampi(int(mark_pos.x*5.),0,4)]+str(1+clampi(int(mark_pos.y*4.),0,3))
			text_at(Vector2(881,576),address+"  /  "+labels[hover].text,Ice,16,true,348)
		text_at(Vector2(881,604),"白色箭头表示你的位置和朝向",Dim)

func place_badges():
	hover=-1
	var occupied:=[Rect2(player_at-Vector2(20,20),Vector2(40,40))]
	for i in labels.size():
		var entry:Dictionary=labels[i]
		var point:Vector2=entry.point
		var center:=point
		var best:=INF
		# Place the badge in a free spot near the exact projected anchor.
		for delta in [Vector2(0,-33),Vector2(0,33),Vector2(38,-27),Vector2(-38,-27),Vector2(38,27),Vector2(-38,27),Vector2(60,0),Vector2(-60,0),Vector2(0,-72),Vector2(0,72),Vector2(70,-48),Vector2(70,48)]:
			var trial:Vector2=(point+delta).clamp(chart_area.position+Vector2(33,19),chart_area.end-Vector2(33,19)).round()
			var rect:=Rect2(trial-Vector2(31,18),Vector2(62,36))
			var score:=trial.distance_to(point)
			for other in occupied:score+=rect.intersection(other).get_area()*10.
			for other in labels:
				if rect.has_point(other.point):score+=3000.
			if score<best:
				center=trial
				best=score
		entry.badge=Rect2(center-Vector2(28,16),Vector2(56,32))
		occupied.append(entry.badge.grow(3))
		if entry.badge.has_point(pointer):hover=i

func draw_badges():
	for entry in labels:
		var point:Vector2=entry.point
		var center:Vector2=entry.badge.get_center()
		var tone:Color=entry.color
		draw_line(point,center,Ink,4.)
		draw_line(point,center,tone,1.5)
		if entry.get("active",false):
			draw_arc(point,10,0,TAU,24,Ink,4.)
			draw_arc(point,10,0,TAU,24,tone,2.)
		draw_circle(point,4.8,Ink)
		draw_circle(point,3.,tone)
	for i in labels.size():
		var entry:Dictionary=labels[i]
		var area:Rect2=entry.badge
		if i==hover:
			draw_arc(entry.point,22,0,TAU,36,entry.color,2.)
			draw_rect(area.grow(2),entry.color)
		draw_rect(area,Ink)
		draw_rect(Rect2(area.position,Vector2(3,32)),entry.color)
		glyph(area.position+Vector2(17,16),entry.icon)
		text_at(area.position+Vector2(30,22),"%02d"%(i+1),entry.color,15,true)

# Only the terrain is cached. Moving figures and visibility use live data.
func tile(rect:Array,base:Color,rim:Color,depth:float):
	var polygon:=rect_shape(rect)
	if depth>0:
		var bottom:=PackedVector2Array()
		for v in polygon:bottom.append(v+Vector2(0,depth))
		terrain.draw_colored_polygon(bottom,base.darkened(.62))
		for i in [1,2]:
			terrain.draw_colored_polygon(PackedVector2Array([polygon[i],polygon[i+1],bottom[i+1],bottom[i]]),base.darkened(.35 if i==1 else .53))
	terrain.draw_colored_polygon(polygon,base)
	polygon.append(polygon[0])
	terrain.draw_polyline(polygon,rim,1.)

func from_grid(where:Vector2)->Vector2:
	return map_point(arena.projection.logical_to_world(where))

func draw_terrain():
	if territory.is_empty():return
	if not expanded:
		terrain.draw_rect(Rect2(0,119,256,42),Color("171b19ed"))
		RoutePaper.sheet(terrain,Rect2(0,0,256,129),true)
		RoutePaper.terrain(terrain,territory,from_grid,true)
		return
	terrain.draw_rect(Rect2(Vector2.ZERO,size),Color("0d1c24"))
	if expanded:
		terrain.draw_rect(Rect2(-16,-16,1280,720),Color("071119"))
		for x in range(10,844,20):
			for y in range(86,622,20):terrain.draw_rect(Rect2(x,y,2,2),Color("26373d"))
		for i in 5:
			var x:=85+i*169
			terrain.draw_string(regular,Vector2(x,103),["A","B","C","D","E"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("677f81"))
		for i in 4:
			terrain.draw_string(regular,Vector2(18,178+122*i),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("677f81"))
	var w:int=territory.size[0]
	var h:int=territory.size[1]
	var surface:=Color("344547") if territory.id!="city" else Color("3c444a")
	tile([0,0,w,h],surface,Color("7a9690"),7. if expanded else 2.)
	if expanded:
		for x in range(96,w,96):
			terrain.draw_line(from_grid(Vector2(x,0)),from_grid(Vector2(x,h)),Color("758b892b"))
		for y in range(96,h,96):
			terrain.draw_line(from_grid(Vector2(0,y)),from_grid(Vector2(w,y)),Color("758b892b"))
	for road in territory.roads:
		tile(road,Color("606866"),Color("868b7b"),0.)
	for road in territory.roads:
		var rect:=Rect2(road[0],road[1],road[2],road[3])
		var axis:=Vector2.RIGHT if rect.size.x>rect.size.y else Vector2.DOWN
		var d:=rect.size*axis*.5
		terrain.draw_dashed_line(from_grid(rect.get_center()-d),from_grid(rect.get_center()+d),Color("cfc694"),1.,7. if expanded else 2.)
	for tree in territory.trees:
		var pt:=from_grid(Vector2(tree[0],tree[1])).round()
		if expanded:
			terrain.draw_circle(pt,7,Color("253735"))
			terrain.draw_rect(Rect2(pt+Vector2(-1,-1),Vector2(2,5)),Color("aab594"))
			for i in 3:
				var tip:=pt+Vector2(0,-11+3*i)
				terrain.draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(5,6),tip+Vector2(-5,6)]),Color("759271").darkened(i*.1))
		else:terrain.draw_circle(pt,1.7,Color("819971"))
	for block in territory.barriers:tile(block,Color("947c60"),Color("c6a171"),3. if expanded else 0.)
	for room in territory.rooms:draw_room(room)
	terrain.draw_rect(chart_area,Line,false,1.)

func draw_room(room:Dictionary):
	var box:Array=room.rect
	var key:String=room.id
	var x:int=box[0]
	var y:int=box[1]
	var w:int=box[2]
	var h:int=box[3]
	var accent:Color={"cottage":Color("a06851"),"clinic":Color("829ca1"),"apartments":Color("896b61"),
		"barracks":Color("757f6a"),"workshop":Color("766666"),"market":Color("938265")}.get(key,Color("66818a"))
	var rim:=accent.lightened(.47)
	var dark:=accent.darkened(.33)
	var tall:=key=="apartments"
	tile(box,accent,rim,(17. if tall else 8.) if expanded else 2.)
	if not expanded:return
	tile([x+24,y+24,w-48,h-48],accent.darkened(.14),accent.lightened(.2),0.)
	if key in ["barracks","workshop","garage"]:
		for j in range(54,h-94,114):
			tile([x+41,y+j,w-82,71],accent,rim,4.)
	elif key=="cottage":
		for j in range(56,h-29,46):
			terrain.draw_line(from_grid(Vector2(x+24,y+j)),from_grid(Vector2(x+w-24,y+j)),dark)
		tile([x+12,y+h/2-14,w-24,28],accent.lightened(.26),rim,2.)
		tile([x+231,y+65,44,44],dark,rim,10.)
	elif key=="clinic":
		var cx:=x+w/2
		var cy:=y+h/2
		var red:=Color("de8571")
		tile([cx-47,cy-141,94,282],red,red,0.)
		tile([cx-141,cy-47,282,94],red,red,0.)
	else:
		for n in range(95,w-74,71):
			var pt:=Vector2(x+n,y+35)
			terrain.draw_line(from_grid(pt),from_grid(pt+Vector2(0,h-70)),accent.lightened(.10))
		for j in [56,151]:tile([x+54,y+j,92,57],accent.lightened(.31),rim,4.)
		if key in ["radio","station"]:
			var tower:=from_grid(Vector2(x+w-97,y+120))
			terrain.draw_line(tower,tower-Vector2(0,29),rim,2.)
			terrain.draw_line(tower-Vector2(6,0),tower-Vector2(0,27),dark)
			terrain.draw_line(tower+Vector2(6,0),tower-Vector2(0,27),dark)
			terrain.draw_rect(Rect2(tower-Vector2(2,31),Vector2(5,5)),Danger)
		else:
			for i in range(w-208,w-68,43):
				tile([x+i,y+h-192,29,116],dark,rim,2.)
		if tall:
			for side in [0,1]:
				for i in range(60,w-40,92):
					var pos:=from_grid(Vector2(x+i,y+h))
					terrain.draw_line(pos+Vector2(0,2+side*7),pos+Vector2(5,5+side*7),Color("aa9274"),2.)
	tile(room.door,Color("e7c891"),Color("ffe2a0"),0.)

func show_travel(source:String):
	hud.clear_choices("快速旅行")
	hud.menu.custom_minimum_size=Vector2(582,200)
	var frame:=Screen.flat(Color("101f28"),Ice,22,SIDE_TOP)
	frame.content_margin_top=16
	frame.content_margin_bottom=18
	frame.shadow_size=12
	frame.shadow_color=Color("0710177a")
	hud.menu.add_theme_stylebox_override("panel",frame)
	var heading:Label=hud.choices.get_child(0)
	heading.text="快速旅行    /    "+Names[arena.state.expedition.map_id]
	heading.add_theme_font_override("font",heavy)
	heading.add_theme_font_size_override("font_size",24)
	hud.choices.add_theme_constant_override("separation",12)
	destinations.clear()
	cost_line=Label.new()
	cost_line.add_theme_color_override("font_color",Ice)
	cost_line.add_theme_font_override("font",regular)
	hud.choices.add_child(cost_line)
	var world:Dictionary=arena.state.world.exploration
	for key in world.travel:
		var pair:String=key
		var id:=pair.get_slice(":",0)
		var point:=pair.get_slice(":",1)
		if id==arena.state.expedition.map_id and point==source:continue
		if id not in world.unlocked or not arena.catalog.has(id):continue
		var target:Dictionary=arena.catalog[id].points.get(point,{})
		if target.get("kind","")!="travel":continue
		var b:=Button.new()
		b.text=Names[id]+"    /    "+target.label
		b.icon=AtlasTexture.new()
		b.icon.atlas=Marks
		b.icon.region=Rect2(112,0,28,28)
		Screen.style_button(b,true,true)
		destinations.append(b)
		b.pressed.connect(func():go(source,id,point))
		hud.choices.add_child(b)
	status_line=Label.new()
	status_line.add_theme_color_override("font_color",Gold)
	hud.choices.add_child(status_line)
	var back:=Button.new()
	back.text="返回    Esc"
	Screen.style_button(back,false,true)
	back.pressed.connect(hud.close_menu)
	hud.choices.add_child(back)
	update_travel()

func update_travel():
	if traveling:return
	var stock:=0.
	for item in arena.inventory.items_in(arena.state,"bag"):
		if item.get("is_battery",false):stock+=item.energy
	cost_line.text="单次消耗 15 电    /    随身电池共 %d 电"%int(stock)
	for b in destinations:b.disabled=stock<15.
	if destinations.is_empty():status_line.text="暂无其他已修复的传送点"
	elif stock<15.:status_line.text="随身电池电量不足"
	elif status_line.text=="随身电池电量不足":status_line.text=""
	status_line.visible=not status_line.text.is_empty()

func go(source:String,id:String,point:String):
	if traveling or not hud.menu.visible:return
	if not arena.exploration.travel(arena.state,source,id,point,15):
		status_line.text="传送失败，请检查目标和随身电量"
		return
	traveling=true
	for b in hud.choices.get_children():
		if b is Button:b.disabled=true
	await arena.rebuild_map()
	traveling=false
	hud.close_menu()
	arena.session_context.coordinator.request_save.call_deferred()
