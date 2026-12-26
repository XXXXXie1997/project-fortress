extends Control
## A pre-departure bearing sketch, never a source of fog, enemy or loot data.
const Paper=preload("res://scripts/relay/route_paper.gd")
const Print=preload("res://scripts/relay/route_print.gd")
const Desk=preload("res://scripts/relay/field_desk.gd")
const Guide=preload("res://scripts/relay/objective_guide.gd")
const Screen=preload("res://scripts/relay/screen.gd")
var shell
var jobs:Array
var area:=""
var start:=""
var region:Dictionary
var bounds:Rect2
var grid:=GridProjection.new()
var scale_map:=1.
var offset:Vector2
var objectives:=[]
var exit_position:=Vector2.INF
var entry_position:=Vector2.INF
var selected:Button
const Bags=preload("res://scripts/relay/recovery_bags.gd")
const Supplies=preload("res://scripts/relay/supplies.gd")
var drops:Dictionary
var cursor:={}
var marked:=""
var tag:Button
var cycle:Button

func setup(host,active:Array):
	shell=host
	jobs=active
	drops=Bags.collect(shell.coordinator.state)
	if not drops.is_empty():
		tag=make_tab("MarkBag",toggle_mark)
		cycle=make_tab("NextBag",next_bag)
	name="DispatchMap"
	custom_minimum_size=Vector2(492,290)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(reflow)

func link(button:Button,key:String,point:String,has_jobs:bool):
	button.set_meta("route",key)
	button.set_meta("entry",point)
	button.set_meta("work",has_jobs)
	button.mouse_entered.connect(show_start.bind(button))
	button.focus_entered.connect(show_start.bind(button))
	var serial:int=shell.coordinator.state.world.exploration.unlocked.find(key)+1
	var single:=button.get_parent() is VBoxContainer
	var surface:Control=button if single else button.get_parent().get_child(0)
	if not surface.has_node("DistrictPrint"):
		var printout:=Print.new()
		printout.has_drop=drops.has(key)
		printout.attach(surface,key,serial,not single,has_jobs)
		if not single:surface.mouse_entered.connect(preview_area.bind(button))
	style_pick(button,false)
	if area.is_empty():show_start(button)

func preview_area(b:Button):
	if area!=b.get_meta("route"):show_start(b)

func style_pick(b:Button,active:bool):
	var single:=b.get_parent() is VBoxContainer
	var surface:Control=b if single else b.get_parent().get_child(0)
	var preview:=active or (not single and is_instance_valid(selected) and selected!=b and selected.get_parent()==b.get_parent())
	surface.get_node("DistrictPrint").select(preview)
	if not single:
		var label:=Screen.flat(Paper.Paper if preview else Color("aab3a3"),Paper.Stamp if preview else Color("47534b"),12)
		label.content_margin_left=0
		label.border_width_left=4
		surface.add_theme_stylebox_override("panel",label)
	var normal:=Paper.Paper if active else Color("aab3a3")
	if not single:normal=Desk.Brass if active else Desk.Oil
	for role in ["normal","hover","pressed","focus","hover_pressed"]:
		var stroke:bool=role=="focus"
		var face:=Color("e8d5a5") if role=="hover" else normal
		if role in ["pressed","hover_pressed"]:face=Color("bd9968")
		var plate:=Screen.flat(face,Paper.Stamp if active else Color("48534e"),10,SIDE_BOTTOM)
		plate.border_width_bottom=3
		plate.content_margin_left=186 if single else 6
		plate.content_margin_right=67 if single else 6
		plate.corner_radius_top_right=6
		plate.corner_radius_bottom_right=6
		if stroke:
			plate.draw_center=false
			plate.border_color=Color("f8eab0")
			plate.set_border_width_all(2)
		b.add_theme_stylebox_override(role,plate)
	b.add_theme_constant_override("icon_max_width",29)
	b.add_theme_font_size_override("font_size",18)
	for key in ["font_color","font_focus_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		var dark:bool=single or active or key not in ["font_color","font_focus_color"]
		b.add_theme_color_override(key,Paper.Ink if dark else Desk.Pale)

func show_start(b:Button):
	if not is_visible_in_tree() or b==selected:return
	if is_instance_valid(selected):style_pick(selected,false)
	selected=b
	style_pick(b,true)
	area=b.get_meta("route")
	start=b.get_meta("entry")
	region=shell.coordinator.services.exploration.maps[area]
	bounds=grid.world_bounds(Rect2(0,0,region.size[0],region.size[1]))
	objectives.clear()
	for job in jobs:
		if job.area!=area or job.done or job.objective!="reach":continue
		for marker in region.objectives:
			if marker.quest_target==job.target:objectives.append({"pos":marker.position,"title":job.name})
	prepare_drop()
	reflow()

func make_tab(id:String,callback:Callable)->Button:
	var b:=Button.new()
	add_child(b)
	b.name=id
	b.pressed.connect(shell.menu_click)
	b.pressed.connect(callback)
	b.hide()
	return b

func current_drop()->Dictionary:
	if not drops.has(area):return {}
	return drops[area][cursor.get(area,0)]

func take_mark(region_id:String)->String:
	# 只给本次实际选择的地区带路。预览、悬停和取消不写入存档。
	if not marked.is_empty() and Bags.has_cargo(shell.coordinator.state,marked,region_id):return marked
	return ""

func next_bag():
	if not is_visible_in_tree() or not drops.has(area):return
	var old:=current_drop()
	cursor[area]=(cursor.get(area,0)+1)%drops[area].size()
	if marked==old.id:marked=""
	prepare_drop()

func toggle_mark():
	if not is_visible_in_tree() or not drops.has(area):return
	var drop:=current_drop()
	marked="" if marked==drop.id else drop.id
	prepare_drop()

func prepare_drop():
	if tag==null:return
	var drop:=current_drop()
	tag.visible=not drop.is_empty()
	cycle.visible=tag.visible and drops[area].size()>1
	queue_redraw()
	if drop.is_empty():return
	var active:bool=drop.id==marked
	tag.text="取消指路" if active else "给我指路"
	tag.tooltip_text="第 %d 天清晨消失\n%s"%[drop.expires,"、".join(drop.names)]
	var recap:=Bags.recap(Bags.live(shell.coordinator.state,drop.id,area))
	if not recap.is_empty():tag.tooltip_text+="\n"+recap
	tag.accessibility_name=tag.text+"  遗物袋  "+tag.tooltip_text
	Desk.button(tag,active)
	cycle.text="换袋 %d/%d"%[cursor.get(area,0)+1,drops[area].size()]
	cycle.tooltip_text="查看下一个遗物袋"
	Desk.button(cycle)
	for b in [cycle,tag]:
		b.add_theme_font_size_override("font_size",16)
		b.size=Vector2(94,34)

func reflow():
	if area.is_empty():return
	if tag!=null:
		tag.position=Vector2(size.x-111,size.y-46)
		cycle.position=Vector2(size.x-210,size.y-46)
	scale_map=minf((size.x-60.)/bounds.size.x,(size.y-100.)/bounds.size.y)
	offset=(size*.5+Vector2(-7,4)-bounds.get_center()*scale_map).round()
	entry_position=at(region.points[start].position)
	exit_position=Vector2.INF
	for p in region.points.values():
		if p.kind=="extraction":
			exit_position=at(p.position)
			break
	queue_redraw()

func project(pos:Vector2)->Vector2:return (offset+grid.logical_to_world(pos)*scale_map).round()
func at(pos:Array)->Vector2:return (offset+Vector2(pos[0],pos[1])*scale_map).round()

func line(p:Vector2,label:String,px:=16,color:=Paper.Ink,heavy:=false):
	var font_size:=preload("res://scripts/ui/pixel_layout.gd").readable_size(self,px)
	draw_string(Screen.headline() if heavy else Screen.Kit.pixel_font(),p,label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func leader(p:Vector2,to:Vector2,color:Color):
	var elbow:=Vector2(to.x,p.y)
	var width:=maxf(1.6,1.1/get_global_transform_with_canvas().get_scale().x)
	draw_line(p,elbow,color,width)
	draw_line(elbow,to,color,width)
	draw_circle(to,2.5,color)

func _draw():
	if area.is_empty():return
	Paper.sheet(self,Rect2(0,4,size.x,size.y-9))
	Paper.terrain(self,region,project)
	var bottom:=size.y-25.
	var heading:String=Guide.Areas[area]
	line(Vector2(19,40),heading,22,Paper.Ink,true)
	var index:int=shell.coordinator.state.world.exploration.unlocked.find(area)+1
	var code:="0%d"%index if index<10 else str(index)
	draw_rect(Rect2(size.x-77,20,56,27),Paper.Stamp,false,2.)
	line(Vector2(size.x-67,41),code,18,Paper.Stamp,true)
	for key in shell.coordinator.state.world.exploration.spawns[area]:
		if key!=start:Paper.pin(self,at(region.points[key].position),"spawn",false)
	# Margin lines label bearings, not a path through walls.
	var start_left:=entry_position.x<size.x*.5
	var loc:=Vector2(23 if start_left else size.x-153,bottom-32)
	var text:String=region.points[start].get("label",start)
	leader(entry_position,loc+Vector2(0,-11),Paper.Stamp)
	line(loc+Vector2(7,-5),text,17,Paper.Stamp,true)
	draw_arc(entry_position,15,-.48,TAU-.64,30,Paper.Stamp,2.)
	Paper.pin(self,entry_position,"spawn",true,1.5)
	if exit_position.is_finite():
		var pin:=exit_position
		if entry_position.distance_to(exit_position)<28.:
			pin+=Vector2(-23,-12)
			draw_line(exit_position,pin,Paper.Ink,2.)
		var where:=Vector2(26 if pin.x<size.x*.5 else size.x-70,71)
		leader(pin,where+Vector2(-5,2),Paper.Ink)
		line(where,"撤离",17,Paper.Ink,true)
		Paper.pin(self,pin,"extraction",true,1.3)
	var row:=0
	for objective in objectives:
		var pt:=at(objective.pos)
		var anchor:=Vector2(size.x-136,72+row*26)
		leader(pt,anchor-Vector2(6,6),Paper.Stamp)
		line(anchor,objective.title,16,Paper.Stamp,true)
		draw_arc(pt,15,.8,TAU+.62,30,Paper.Stamp,2.)
		Paper.pin(self,pt,"objective",true,1.12)
		row+=1
	if drops.has(area):
		draw_drops(bottom)
		return
	var legend:=[["spawn","起点"],["objective","调查"],["extraction","撤离"]]
	for i in legend.size():
		var x:=28.+96.*i
		Paper.pin(self,Vector2(x,bottom-5),legend[i][0],true)
		line(Vector2(x+15,bottom+1),legend[i][1])

func draw_drops(bottom:float):
	var focus:=current_drop()
	var occupied:=[entry_position,exit_position]
	for objective in objectives:occupied.append(at(objective.pos))
	var known:Array=shell.coordinator.state.world.exploration.spawns[area]
	for key in known:occupied.append(at(region.points[key].position))
	var nearest:=Bags.closest(region,known,focus.position)
	if not nearest.is_empty() and known.size()>1:
		line(Vector2(147,39),"直线最近 · "+region.points[nearest].get("label",nearest),16,Paper.Stamp,true)
	# 同点多个袋子共用落点，错开纸上的图钉。线头始终在真实掉落坐标。
	for drop in drops[area]:
		var point:=at(drop.position)
		var pin:=point
		for i in 24:
			if occupied.all(func(q):return pin.distance_to(q)>25.):break
			pin=(point+Vector2.from_angle(i*2.4)*(27.+3.*i)).round().clamp(Vector2(20,83),size-Vector2(20,79))
		occupied.append(pin)
		if pin!=point:
			draw_line(point,pin,Paper.Stamp,1.6)
			draw_circle(point,2.,Paper.Stamp)
		if focus.id==drop.id:
			draw_arc(pin,14,.0,TAU,28,Paper.Stamp,2.)
		Paper.pin(self,pin,"death",focus.id==drop.id,1.15)
	draw_line(Vector2(16,bottom-25),Vector2(size.x-16,bottom-25),Paper.Faint,1.)
	Paper.pin(self,Vector2(27,bottom-5),"death",true,1.15)
	line(Vector2(44,bottom+1),"遗物袋",17,Paper.Stamp,true)
	line(Vector2(107,bottom+1),"剩 %d 天"%focus.days,16,Paper.Ink,true)
	var count:=mini(2 if cycle.visible else 4,focus.types.size())
	for i in count:
		var icon:=Supplies.icon(focus.types[i])
		if icon:draw_texture_rect(icon,Rect2(177+31*i,bottom-20,29,29),false)
	if focus.types.size()>count:line(Vector2(180+31*count,bottom+1),"+%d"%(focus.types.size()-count),16,Paper.Ink,true)
