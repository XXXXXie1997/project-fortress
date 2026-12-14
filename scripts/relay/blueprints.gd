extends RefCounted
## Shared management still owns the actions, costs and inventory. This only arranges its controls.
const Screen=preload("res://scripts/relay/screen.gd")
const Subtle=Color("aec1bb")
const LabelInk=Color("f0e5cd")
const Detail=Color("182c35")
const Roles={"warehouse":"仓储和无线充能","technology":"研究与基地升级","quest":"接取与交付任务","generator":"按阶段提供基地储能","workstation":"制作、维修与改装","trade":"交易与当日回购","farm":"种植与收获","turret":"夜间自动防御"}
var stage
var prior_style:StyleBox
var feedback_left:=0.

func reported(ui):
	feedback_left=2.7
	if ui.root_panel.visible and ui.content.has_meta("relay_build"):
		ui.show_buildings.call_deferred()

func update_feedback(ui,dt:float):
	feedback_left=maxf(0.,feedback_left-dt)
	var message:Label=ui.message
	if feedback_left<=0.:
		message.text=""
		return
	message.size=Vector2(1000,36)
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	message.position=Vector2(140,665)*message.scale.x if ui.root_panel.visible else Vector2(140,513)*message.scale.x

func cost(ui,price:Dictionary)->String:
	var lines:=PackedStringArray()
	for kind in price:lines.append("%s × %d"%[ui.definition_name(kind),int(price[kind])])
	return " / ".join(lines)


func line(parent:Control, text:String, color:=LabelInk, px:=17, weight:=false) -> Label:
	var l:=Screen.line(parent,text,color,px)
	if weight:l.add_theme_font_override("font",Screen.headline())
	return l

func plate(parent:Control,extent:Vector2)->VBoxContainer:
	var shell:=PanelContainer.new()
	shell.custom_minimum_size=extent
	var style:=Screen.flat(Detail,Color("506368"),19, SIDE_TOP)
	style.content_margin_top=15
	style.content_margin_bottom=15
	shell.add_theme_stylebox_override("panel",style)
	parent.add_child(shell)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",10)
	shell.add_child(v)
	return v

func art(container:Control, kind:String, ruined:=false, display_height:=193):
	var view:=SubViewport.new()
	view.size=Vector2i(296,143)
	view.transparent_bg=true
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	container.add_child(view)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.89 if kind in ["hero","visitor"] else 3.82 if kind=="quest" else 3.32
	var focus:=Vector3.UP*(1.18 if kind=="quest" else (.75 if kind not in ["turret","farm"] else .46))
	view.add_child(cam)
	cam.position=focus+stage.EYE*10.
	cam.look_at(focus)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42, -42, 0)
	sun.light_color=Color("ffe0ac")
	sun.light_energy=1.17
	view.add_child(sun)
	var light:=WorldEnvironment.new()
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a5bdd0")
	env.ambient_light_energy=.95
	light.environment=env
	view.add_child(light)
	var model:=MeshInstance3D.new()
	if kind in ["hero","visitor"]:
		var figure=preload("res://scripts/relay/hiker.gd").new()
		view.add_child(figure)
		figure.build(stage.parts if kind=="hero" else {"HikerBody":stage.parts.HikerBody,"HikerHood":stage.parts.WardenHood,
			"HikerLeg":stage.parts.HikerLeg,"HikerArm":stage.parts.WardenArm})
		figure.rotation.y=.33
		model.free()
	else:
		model.mesh=stage.parts["Ruin" if ruined else stage.Models[kind]]
		view.add_child(model)
	if kind=="turret" and not ruined:
		var upper:=MeshInstance3D.new()
		upper.mesh=stage.parts.Sentinel
		upper.position.y=1.07
		upper.rotation.y=.64
		view.add_child(upper)
	var tx:=TextureRect.new()
	tx.texture=view.get_texture()
	tx.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	tx.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tx.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	tx.custom_minimum_size.y=display_height
	tx.mouse_filter=Control.MOUSE_FILTER_IGNORE
	container.add_child(tx)

func move_button(control:Button,parent:Control,primary:=false):
	control.icon=null
	control.custom_minimum_size=Vector2.ZERO
	control.reparent(parent,false)
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Screen.style_button(control,primary)
	control.autowrap_mode=TextServer.AUTOWRAP_OFF

func arrange(ui,title:String)->bool:
	var content:VBoxContainer=ui.content
	if content.get_child_count()<2:return false
	if not is_instance_valid(stage):return false
	if prior_style==null:prior_style=ui.root_panel.get_theme_stylebox("panel")
	content.remove_meta("relay_build")
	if title!="基地建设" and not title.begins_with("设施："):
		ui.root_panel.add_theme_stylebox_override("panel",prior_style)
		return false
	var original:=content.get_children()
	if not original[0] is Label or original[0].text!=title:return true
	var frame=Screen.frame()
	frame.content_margin_left=16
	frame.content_margin_right=16
	frame.content_margin_top=16
	frame.content_margin_bottom=16
	ui.root_panel.add_theme_stylebox_override("panel",frame)
	var row:=HBoxContainer.new()
	content.add_child(row)
	var build:bool=title=="基地建设"
	var b:Dictionary={} if build else ui.state.base.buildings[ui.selected_building]
	var heading:=line(row,"基地建设" if build else ui.name_for(b.type),LabelInk,26,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var summary:=line(row,"%s     /     储能  %d   ·   废料  %d      "%[ui.phase_note(),int(ui.state.base.energy_store.energy),ui.services.inventory.count(ui.state,"scrap","warehouse")],Screen.ICE)
	summary.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var close:Button=original[1]
	close.accessibility_name=close.text
	close.text="关闭  Esc"
	move_button(close,row)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	var strip:=HBoxContainer.new()
	strip.add_theme_constant_override("separation",12)
	content.add_child(strip)
	if build:
		content.set_meta("relay_build",true)
		for i in 3:
			var kind:String=["generator","turret","farm"][i]
			var v:=plate(strip,Vector2(360,359))
			art(v,kind)
			var price:Dictionary=ui.services.building.config.types[kind].cost
			var missing:String=ui.missing_materials(price)
			line(v,Roles[kind],LabelInk,18,true)
			var info:=line(v,cost(ui,price)+"    /    "+("材料齐备" if missing.is_empty() else missing),Screen.ICE if missing.is_empty() else Screen.AMBER)
			info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			info.size_flags_vertical=Control.SIZE_EXPAND_FILL
			move_button(original[2+i],v,missing.is_empty())
		var bottom:=plate(content,Vector2(0,132))
		var stats:Dictionary=ui.state.base
		var level:int=stats.expansion_level
		var steps:Array=ui.services.building.config.expansions
		var details:String=("扩建所需   "+cost(ui,steps[level].cost)) if level<steps.size() else "已完成扩建"
		line(bottom,"仓库  Lv.%d      %d × %d 格       /       居民  %d / %d       /       %s" % [stats.get("station_level",1),ui.state.containers.warehouse.width,ui.state.containers.warehouse.height,stats.residents.size(),stats.resident_capacity,details],Subtle)
		var actions:=HBoxContainer.new()
		actions.add_theme_constant_override("separation",10)
		bottom.add_child(actions)
		move_button(original[5],actions)
		move_button(original[6],actions)
	else:
		var preview:=plate(strip,Vector2(491,459))
		art(preview,b.type,b.durability<=0)
		line(preview,"等级 %d     /     耐久 %d  /  %d"%[b.level,b.durability,b.maximum],Screen.AMBER if b.durability<=0 else Screen.ICE,21,true)
		var details:Label=original[3]
		details.reparent(preview,false)
		details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_theme_color_override("font_color",Subtle)
		var actions:=plate(strip,Vector2(605,459))
		line(actions,"设施操作",Screen.AMBER,19,true)
		for i in range(8,original.size()-1):move_button(original[i],actions,true)
		for i in range(4,8):move_button(original[i],actions)
		original[7].add_theme_color_override("font_color",Color("eb967c"))
		move_button(original[-1],actions)
	for old in original:
		if old.get_parent()==content:
			content.remove_child(old)
			old.queue_free()
	return true
