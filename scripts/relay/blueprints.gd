extends RefCounted
## Shared management still owns the actions, costs and inventory. This only arranges its controls.
const Markers=preload("res://scripts/relay/yard_markers.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const Supplies=preload("res://scripts/relay/supplies.gd")
const Schedule=preload("res://scripts/relay/production_time.gd")
const Power=preload("res://scripts/relay/power_plan.gd")
const Maintenance=preload("res://scripts/relay/maintenance.gd")
var refresh_after_pack:=false
var order_amount:=1
const Subtle=Color("aec1bb")
const LabelInk=Color("f0e5cd")
const Detail=Color("182c35")
const Roles={"warehouse":"仓储和无线充能","technology":"研究与基地升级","quest":"接取与交付任务","generator":"每天早晚各发一次电","workstation":"制作、维修与改装","trade":"交易与当日回购","farm":"种植与收获","turret":"夜间自动防御"}
var stage
var prior_style:StyleBox
var feedback_left:=0.

func reported(ui):
	feedback_left=2.7
	if stage.arena.placing_type=="generator" and stage.arena.moving_id.is_empty() and ui.message.text=="建设完成":
		var rate:=Power.output(ui.state,ui.services.building.config)
		var next:="黄昏" if ui.state.phase=="morning" else "明早"
		ui.message.text="发电厂建好了。全基地早晚各发 %d 电，下次发电在%s。"%[rate,next]
	ui.message.add_theme_stylebox_override("normal",Screen.flat(Color("0a1622f5"),Screen.AMBER,16))
	ui.message.add_theme_font_size_override("font_size",18)
	ui.message.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if ui.root_panel.visible and ui.content.has_meta("relay_build"):
		ui.show_buildings.call_deferred()

func update_feedback(ui,dt:float):
	if ui.feedback_obscured and not ui.root_panel.visible:return
	if ui.inventory_panel.visible:
		refresh_after_pack=ui.root_panel.visible
	elif refresh_after_pack:
		refresh_after_pack=false
		if ui.root_panel.visible and ui.content.has_meta("relay_build"):
			ui.show_buildings.call_deferred()
		elif ui.root_panel.visible and ui.content.has_meta("relay_detail"):
			ui.inspect.call_deferred(ui.selected_building)
		elif ui.root_panel.visible and ui.content.get_meta("relay_activity","")=="orders":
			ui.show_production.call_deferred(ui.selected_building)
	feedback_left=maxf(0.,feedback_left-dt)
	var message:Label=ui.message
	if feedback_left<=0. or message.text.is_empty():
		message.text=""
		message.hide()
		return
	var face:=message.get_theme_font("font")
	var width:=clampf(ceilf(face.get_string_size(message.text,HORIZONTAL_ALIGNMENT_LEFT,-1,message.get_theme_font_size("font_size")).x)+56.,300.,1080.)
	message.size=Vector2(width,40)
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	message.position=Vector2(roundf((1280.-width)*.5),666 if ui.root_panel.visible else 513)*message.scale.x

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

func art(container:Control, kind:String, ruined:=false, display_height:=193, batches:Array=[]):
	var view:=SubViewport.new()
	var portrait:=kind in ["hero","visitor"]
	view.size=Vector2i(320,320) if portrait else Vector2i(296,143)
	view.transparent_bg=true
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	container.add_child(view)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.51 if portrait else 3.82 if kind=="quest" else 3.32
	var focus:=Vector3.UP*(1.18 if kind=="quest" else (.75 if kind not in ["turret","farm"] else .46))
	if portrait:focus.y=.65
	view.add_child(cam)
	cam.position=focus+(Vector3(.91,.41,1.) if portrait else stage.EYE)*10.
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
	if portrait:
		var figure=preload("res://scripts/relay/hiker.gd").new()
		view.add_child(figure)
		figure.build(stage.parts,"Hiker" if kind=="hero" else "Visitor")
		figure.rotation.y=.33
		model.free()
	else:
		model.mesh=stage.parts["Ruin" if ruined else stage.Models[kind]]
		view.add_child(model)
	if kind=="farm" and not ruined:
		stage.plant_rows(model,batches)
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

func move_button(control:Button, parent:Control, primary:=false, icon:=""):
	control.icon = null
	if control.text.is_empty(): control.text = control.accessibility_name
	control.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.custom_minimum_size = Vector2.ZERO
	if control.get_parent() != parent: control.reparent(parent,false)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Screen.style_button(control,primary)
	control.autowrap_mode = TextServer.AUTOWRAP_OFF
	if not icon.is_empty(): Works.decorate(control,icon)

# 只处理玩家明确选中的整批废料。仓库满或背包内容发生变化时整批回滚。
static func scrap_batch(state:Dictionary, inv:InventoryService)->Dictionary:
	var batch:={}
	for item in inv.items_in(state,"bag"):
		if item.definition_id=="scrap":batch[item.id]=int(item.quantity)
	return batch

static func deposit(state:Dictionary, services:Dictionary, batch:Dictionary)->String:
	var inv:InventoryService=services.inventory
	if state.session.location!="base" or not services.building.preparation(state):return "只能在基地清晨或黄昏存入"
	if batch.is_empty() or batch!=scrap_batch(state,inv):return "背包里的废料变了，请重新确认"
	var trial:=state.duplicate(true)
	for id in batch:
		if not inv.move(trial,id,"warehouse").ok:return "仓库放不下，废料还在背包里"
	InventoryService.commit(state,trial)
	return ""

func store_scrap(ui,source:Button,batch:Dictionary,amount:int):
	if not ui.root_panel.visible or not ui.content.has_meta("relay_build"):return
	if not is_instance_valid(source) or source.disabled or not source.is_visible_in_tree() or ui.inventory_panel.visible:return
	source.disabled=true
	var reason:=deposit(ui.state,ui.services,batch)
	ui.report(reason.is_empty(),"已存入 %d 份废料，仓库现有 %d 份"%[amount,ui.services.inventory.count(ui.state,"scrap","warehouse")],reason)

func header(ui, title:String, close:Button):
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	ui.content.add_child(row)
	var heading := line(row,title,LabelInk,26,true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line(row,ui.phase_note()+"     ",Subtle).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var energy:Dictionary = ui.state.base.energy_store
	Works.badge(row,Supplies.icon("hud_station"),24)
	line(row,"储能  %d / %d  "%[energy.energy,energy.capacity],Screen.ICE).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Works.badge(row,Supplies.icon("scrap"),36)
	var stock:int=ui.services.inventory.count(ui.state,"scrap","warehouse")
	line(row,"仓库废料  %d   "%stock,LabelInk).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if title=="基地建设":
		var batch:=scrap_batch(ui.state,ui.services.inventory)
		var amount:int=ui.services.inventory.count(ui.state,"scrap","bag")
		if amount>0 and ui.services.building.preparation(ui.state):
			var save:=Button.new()
			save.text="存入背包废料 ×%d"%amount
			save.tooltip_text="把背包里的全部废料存入仓库。其他物品留在背包里。"
			row.add_child(save)
			move_button(save,row,true,"collect")
			save.size_flags_horizontal=Control.SIZE_SHRINK_END
			save.pressed.connect(store_scrap.bind(ui,save,batch,amount))
		else:
			line(row,"背包废料  %d   "%amount,Subtle).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	close.accessibility_name = close.text
	close.text = "关闭  Esc"
	move_button(close,row)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END

func open_activity(ui,id:String,mode:String,title:String):
	if not ui.state.base.buildings.has(id):return
	ui.selected_building=id
	ui.clear(title)
	ui.content.get_child(0).set_meta("activity_kind",mode)

func arrange(ui,title:String)->bool:
	var content:VBoxContainer = ui.content
	if content.get_child_count()<2 or not is_instance_valid(stage):return false
	if prior_style==null:prior_style=ui.root_panel.get_theme_stylebox("panel")
	var original:=content.get_children()
	if not original[0] is Label or original[0].text!=title:return true
	var activity:String=original[0].get_meta("activity_kind","")
	content.remove_meta("relay_build")
	content.remove_meta("relay_detail")
	content.remove_meta("relay_activity")
	if activity!="orders":order_amount=1
	if activity.is_empty() and title!="基地建设" and not title.begins_with("设施："):
		ui.root_panel.add_theme_stylebox_override("panel",prior_style)
		content.remove_theme_constant_override("separation")
		return false
	var frame=Screen.frame()
	frame.content_margin_left=16
	frame.content_margin_right=16
	frame.content_margin_top=16
	frame.content_margin_bottom=16
	ui.root_panel.add_theme_stylebox_override("panel",frame)
	ui.root_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	content.add_theme_constant_override("separation",12)
	if not activity.is_empty():
		content.set_meta("relay_activity",activity)
		header(ui,title,original[1])
		content.remove_child(original[0])
		original[0].queue_free()
		var page
		match activity:
			"orders":page=preload("res://scripts/relay/orders.gd").new()
			"farm":page=preload("res://scripts/relay/cultivation.gd").new()
			"trade":page=preload("res://scripts/relay/exchange.gd").new()
			"bench":page=preload("res://scripts/relay/workbench.gd").new()
			_:return false
		content.add_child(page)
		page.setup(ui,ui.selected_building)
		return true
	var build:bool=title=="基地建设"
	var b:Dictionary={} if build else ui.state.base.buildings[ui.selected_building]
	header(ui,"基地建设" if build else Markers.facility_name(b.type,b.id),original[1])
	var strip:=HBoxContainer.new()
	strip.add_theme_constant_override("separation",14)
	content.add_child(strip)
	if build:
		content.set_meta("relay_build",true)
		build_cards(ui,strip,original)
	else:
		content.set_meta("relay_detail",b.id)
		facility(ui,strip,b,original)
	for old in original:
		if old.get_parent()==content:
			content.remove_child(old)
			old.queue_free()
	return true

func shortage(price:Dictionary,stock:int,carried:int,fallback:String)->String:
	if price.size()!=1 or not price.has("scrap"):return fallback
	var need:int=price.scrap-stock-carried
	return "先存入背包废料" if need<=0 else "还要找 %d 份"%need

func build_cards(ui,strip:Control,original:Array):
	var service:BuildingService = ui.services.building
	var stats:Dictionary = ui.state.base
	var ready := service.preparation(ui.state)
	var stock:int=ui.services.inventory.count(ui.state,"scrap","warehouse")
	var carried:int=ui.services.inventory.count(ui.state,"scrap","bag")
	var rate:=Power.output(ui.state,service.config)
	for i in 3:
		var kind:String = ["generator","turret","farm"][i]
		var definition:Dictionary = service.config.types[kind]
		var v:=plate(strip,Vector2(362,332))
		art(v,kind,false,154)
		var price:Dictionary = definition.cost
		var missing:String = ui.missing_materials(price)
		var brief:String = ["早晚各发 %d → %d 电"%[rate,rate+int(service.config.generation)],"夜间自动防御","同时种植  %d 批"%definition.plots][i]
		line(v,brief+"     /     %d × %d 格"%definition.size,LabelInk,18,true)
		var ok := ready and missing.is_empty()
		var hint:="材料够了" if ok else "清晨或黄昏才能建"
		if ready and not ok:
			hint=shortage(price,stock,carried,missing)
			original[2+i].text=["预览发电厂","预览炮塔","预览农田"][i]
		line(v,cost(ui,price)+"    /    "+hint,Screen.ICE if ok else Screen.AMBER).size_flags_vertical = Control.SIZE_EXPAND_FILL
		original[2+i].disabled = not ready
		move_button(original[2+i],v,ok,["power","guard","plant"][i])
	var operations:=HBoxContainer.new()
	operations.add_theme_constant_override("separation",14)
	ui.content.add_child(operations)
	var level:int=stats.expansion_level
	var steps:Array=service.config.expansions
	var extend := plate(operations,Vector2(362,168))
	var details := "当前区域  %d × %d 格    /    已扩满"%[stats.bounds[2],stats.bounds[3]]
	var extra := "基地扩建"
	var can_expand := level < steps.size() and ready
	if level < steps.size():
		var step:Dictionary = steps[level]
		var shortfall:String = ui.missing_materials(step.cost)
		extra = "扩建至 %d × %d 格    居民位  +%d"%[step.bounds[2],step.bounds[3],step.residents]
		details = cost(ui,step.cost)
		if not shortfall.is_empty():
			details += "    /    " + shortage(step.cost,stock,carried,shortfall)
			can_expand = false
	if not ready: details = "清晨或黄昏才能扩建"
	line(extend,extra,LabelInk,18,true)
	line(extend,details,Screen.ICE if can_expand else Subtle).size_flags_vertical=Control.SIZE_EXPAND_FILL
	original[5].disabled = not can_expand
	move_button(original[5],extend,false,"expand")
	var service_card := plate(operations,Vector2(362,168))
	var estimate := Maintenance.quote(ui.state)
	var amount:int = estimate.damaged.size()
	var gap:String = ui.missing_materials(estimate.price)
	var needed := cost(ui,estimate.price)
	var can_fix := amount>0 and ready and gap.is_empty()
	if not gap.is_empty(): needed += "    /    "+shortage(estimate.price,stock,carried,gap)
	if amount==0: needed = "所有设施完好"
	if not ready: needed = "清晨或黄昏才能维修"
	var option:=Maintenance.power_option(ui.state,estimate)
	var heading:="受损设施  %d / %d"%[amount,stats.buildings.size()]
	var actions:Control=service_card
	var can_prioritize:=false
	if not option.is_empty():
		heading="全修 %d 处　%s"%[amount,cost(ui,estimate.price)]
		var price:Dictionary=option.bill.price
		var missing:String=ui.missing_materials(price)
		can_prioritize=ready and missing.is_empty()
		needed="%s %d 废料"%[option.title,price.scrap]
		if not ready:needed="清晨或黄昏才能维修"
		elif not missing.is_empty():
			var left:int=price.scrap-stock-carried
			needed+="　"+("先存入" if left<=0 else "缺%d"%left)
	line(service_card,heading,LabelInk,18,true)
	line(service_card,needed,Screen.ICE if can_fix or can_prioritize else (Screen.AMBER if amount else Subtle)).size_flags_vertical=Control.SIZE_EXPAND_FILL
	if not option.is_empty():
		actions=HBoxContainer.new()
		service_card.add_child(actions)
	var fix:Button=ui.button("一键修复",func():
		var ok:=Maintenance.apply(ui.state,service,estimate)
		ui.report(ok,"已修复 %d 座设施，消耗%s"%[amount,cost(ui,estimate.price)],"需要的材料变了，请再看一下维修费用。"),actions)
	fix.disabled=not can_fix
	move_button(fix,actions,false,"service")
	if not option.is_empty():
		var priority:Button=ui.button("只修供电",func():
			var ok:=Maintenance.apply(ui.state,service,option.bill,true)
			ui.report(ok,"已修好%s，消耗%s"%[option.title,cost(ui,option.bill.price)],"材料或费用已变化，请重新确认。"),actions)
		priority.disabled=not can_prioritize
		priority.tooltip_text="只修好%s，消耗%s，其他设施保持原状。"%[option.title,cost(ui,option.bill.price)]
		move_button(priority,actions,can_prioritize and not can_fix,"power")
	var stores := plate(operations,Vector2(362,168))
	var bin:Dictionary = ui.state.containers.warehouse
	line(stores,"仓库  %d 级     /     %d × %d 格"%[stats.get("station_level",1),bin.width,bin.height],LabelInk,18,true)
	var offline:=false
	for item:Dictionary in stats.buildings.values():
		if item.type=="warehouse": offline=item.durability<=0
	var state_text:="居民  %d / %d    /    "%[stats.residents.size(),stats.resident_capacity]
	if offline: state_text+="无线停用，仍可取物"
	elif stats.energy_store.energy<=0: state_text+="储能耗尽，仍可取物"
	else: state_text+="无线充能可用"
	line(stores,state_text,Screen.AMBER if offline else Subtle).size_flags_vertical=Control.SIZE_EXPAND_FILL
	move_button(original[6],stores,false,"warehouse")

func option(button:Button,host:Control,icon:String,note:String,blocked:="",danger:=false):
	button.disabled=not blocked.is_empty()
	move_button(button,host,false,icon)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y=50
	var text:=note if blocked.is_empty() else blocked
	button.tooltip_text=button.text+"    /    "+text
	if danger and not button.disabled:button.add_theme_color_override("font_color",Color("ff9a7a"))
	var hint:=line(button,text,Subtle if button.disabled else (Screen.AMBER if danger else Screen.ICE))
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.offset_right=-16
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE

func facility(ui,strip:Control,b:Dictionary,original:Array):
	var service:BuildingService=ui.services.building
	var config:Dictionary=service.config
	var d:Dictionary=config.types[b.type]
	var down:bool=b.durability<=0
	var ready:=service.preparation(ui.state)
	var preview:=plate(strip,Vector2(448,518))
	var actions:=plate(strip,Vector2(654,518))
	var status:="废墟停用" if down else ("受损运行" if b.durability<b.maximum else "正常运行")
	line(preview,"等级 %d     /     %s"%[b.level,status],Screen.AMBER if b.durability<b.maximum else Screen.ICE,20,true)
	art(preview,b.type,down,206,b.get("batches",[]))
	var hp:=ProgressBar.new()
	hp.show_percentage=false
	hp.max_value=b.maximum
	hp.value=b.durability
	hp.custom_minimum_size.y=6
	hp.add_theme_stylebox_override("background",Screen.flat(Color("0d1921")))
	hp.add_theme_stylebox_override("fill",Screen.flat(Screen.ICE if b.durability>=b.maximum else Screen.AMBER))
	preview.add_child(hp)
	line(preview,"耐久  %s / %d    ·    占地  %d × %d 格"%[String.num(b.durability,1).trim_suffix(".0"),b.maximum,d.size[0],d.size[1]],LabelInk,18,true)
	describe(ui,preview,b,down)
	line(actions,"设施操作" if ready else "清晨或黄昏才能施工",Screen.AMBER,19,true)
	var keys:Array={"workstation":["plans","bench"],"farm":["plant"],"trade":["trade"],"warehouse":["warehouse"]}.get(b.type,[])
	if b.type=="farm":original[8].text="种植与收获"
	if b.type=="workstation":
		original[9].text="装备工坊    /    维修与改装"
	for i in keys.size():
		move_button(original[8+i],actions,true,keys[i])
		original[8+i].custom_minimum_size.y=50
	option(original[4],actions,"move","选择新的占地","" if ready else "清晨或黄昏可移动")
	var payment:=BuildingService.repair_cost(b)
	var blocked:String=ui.missing_materials(payment)
	if payment.is_empty():blocked="耐久已满"
	if not ready:blocked="清晨或黄昏可维修"
	var bill:=cost(ui,payment)
	if blocked!="" and ready and not payment.is_empty():blocked=bill+"    /    "+blocked
	option(original[5],actions,"repair","恢复至 %d    /    %s"%[b.maximum,bill],blocked)
	var next_level:="升至 %d 级    /    %s"%[int(b.level)+1,cost(ui,d.cost)]
	var limit:=Maintenance.upgrade_limit(ui,b)
	if limit!="" and ready and limit!="已达等级上限":
		limit=cost(ui,d.cost)+"    /    "+limit
	option(original[6],actions,"upgrade",next_level,limit)
	var refund:=BuildingService.demolition_refund(b)
	var returns:="不返还材料" if down else "返还 "+cost(ui,refund)
	option(original[7],actions,"salvage",returns,Maintenance.removal_limit(ui,b,refund),true)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	move_button(original[-1],actions,false,"return")

func describe(ui,preview:Control,b:Dictionary,down:bool):
	var stats:Dictionary=ui.state.base
	var config:Dictionary=ui.services.building.config
	var info:String=Roles[b.type]
	match b.type:
		"warehouse":
			var size:Dictionary=ui.state.containers.warehouse
			info="物品格  %d × %d    /    储能  %d / %d"%[size.width,size.height,stats.energy_store.energy,stats.energy_store.capacity]
			if b.level<2:
				info+="\n升级后  %d × %d 格    /    储能上限 %d"%[size.width+2,size.height+2,stats.energy_store.capacity+config.storage_increment]
			var wireless:="无线充能可用"
			if stats.energy_store.energy<=0: wireless="储能耗尽，仍可取物"
			if down: wireless="仓库坏了，能取物，不能无线充电"
			line(preview,wireless,Screen.AMBER if down else Screen.ICE)
		"generator":
			info="发电厂坏了，修好才能发电" if down else "每天早晚各发 %d 电，自动存进基地"%[config.generation*b.level]
			if b.level<config.types.generator.max_level:
				info+="\n升级后，早晚各发 %d 电"%(config.generation*(b.level+1))
		"farm":
			var batches:Array=b.get("batches",[])
			info="已用地块  %d / %d"%[batches.size(),config.types.farm.plots]
			for batch in batches:
				var kind:="材料作物" if batch.crop=="material" else "催化作物"
				var stages:int=ui.services.farming.crops[batch.crop].stages
				info+="\n"+kind+"    /    "+Schedule.crop(ui.state,batch,stages,down)
		"workstation":
			if b.has("order"):
				var recipe:Dictionary=ui.services.production.recipes[b.order.recipe]
				info="订单    /    %s    ·    剩余 %d 份"%[ui.definition_name(recipe.output.keys()[0]),b.order.remaining]
				if down:info+="\n工作站坏了，修好后继续做"
				elif not ui.services.inventory.exchange(ui.state,{},recipe.output,false).ok:info+="\n仓库放不下，腾出空间才能继续"
				else:info+="\n"+Schedule.order(ui.state,b.order.remaining,recipe.capacity)
			else: info+="\n当前没有生产订单"
	if Maintenance.upgrade_limit(ui,b).is_empty():
		info+="\n升级后耐久  %d / %d"%[b.maximum+config.types[b.type].hp,b.maximum+config.types[b.type].hp]
	line(preview,info,Subtle,18).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
