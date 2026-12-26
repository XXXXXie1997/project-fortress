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

func setup(host,active:Array):
	shell=host
	jobs=active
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
		Print.new().attach(surface,key,serial,not single,has_jobs)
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
	reflow()

func reflow():
	if area.is_empty():return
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
	var legend:=[["spawn","起点"],["objective","调查"],["extraction","撤离"]]
	for i in legend.size():
		var x:=28.+96.*i
		Paper.pin(self,Vector2(x,bottom-5),legend[i][0],true)
		line(Vector2(x+15,bottom+1),legend[i][1])
