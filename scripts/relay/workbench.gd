extends HBoxContainer
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const Art=preload("res://scripts/relay/supplies.gd")
const Quote=preload("res://scripts/relay/work_quote.gd")
const Modes={"study":"研究图纸","repair":"维修指定装备","upgrade":"强化 / 升级","install":"装入插件","uninstall":"卸下插件","dismantle":"拆解指定物品"}
const Icons={"study":"plans","repair":"repair","upgrade":"upgrade","install":"install","uninstall":"uninstall","dismantle":"salvage"}
const Verbs={"study":"研究","repair":"维修","upgrade":"升级","install":"装入","uninstall":"卸下","dismantle":"拆解"}
const Source={"bag":"背包","warehouse":"仓库","equipment":"已装备","plugin":"已安装"}
const Dim=Color("aec1bb")
const Danger=Color("ff9472")
var ui:BaseManagementUI
var layout
var station:String
var mode:="repair"
var selected:=""
var target:=""
var quote:Dictionary={}
var buttons:={}
var focus_panel:VBoxContainer
var invoice:VBoxContainer
var approved:Button
var ticket:=0

func setup(owner_ui:BaseManagementUI,id:String):
	ui=owner_ui
	layout=ui.facility_layout
	station=id
	add_theme_constant_override("separation",14)
	var left:VBoxContainer=layout.plate(self,Vector2(270,518))
	focus_panel=layout.plate(self,Vector2(390,518))
	invoice=layout.plate(self,Vector2(432,518))
	# Three actions and two price lines must still fit with the small-window font floor.
	invoice.add_theme_constant_override("separation",5)
	layout.line(left,"工坊操作",Screen.PAPER,20,true)
	for key:String in Modes:
		var button:=ui.button(Modes[key],choose.bind(key),left)
		layout.move_button(button,left,false,Icons[key])
		button.custom_minimum_size.y=46
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size",18)
		buttons[key]=button
	spacer(left)
	layout.move_button(ui.button("返回设施",ui.inspect.bind(id),left),left,false,"return")
	get_window().focus_exited.connect(cancel_on_blur)
	refresh()

func cancel_on_blur():
	if is_visible_in_tree() and not ui.inventory_panel.visible and not selected.is_empty():cancel()

func spacer(host:Control):
	var gap:=Control.new()
	gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
	host.add_child(gap)

func line(host:Control,text:String,color:=Dim,pixels:=17):
	var label:=Screen.line(host,text,color,pixels)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func eligible(item:Dictionary) -> bool:
	var definition:Dictionary=ui.services.inventory.definitions[item.definition_id]
	match mode:
		"study":return definition.has("learn") and item.container_id in ["bag","warehouse"]
		"repair":return definition.get("durability",0)>0
		"upgrade":return ui.services.workstation.config.tiers.has(item.definition_id)
		"install":return definition.category=="ranged"
		"uninstall":return not item.plugins.is_empty()
	return true

func cancel():
	layout.feedback_left=0.
	ticket+=1
	selected=""
	target=""
	quote={}
	refresh()

func choose(key:String):
	if not is_visible_in_tree() or ui.inventory_panel.visible:return
	mode=key
	cancel()
	ui.select_item(eligible,chosen.bind(ticket))

func chosen(id:String,request:int):
	if not is_visible_in_tree() or ticket!=request or not ui.state.items.has(id):return
	var item:Dictionary=ui.state.items[id]
	if not eligible(item):return
	selected=id
	match mode:
		"upgrade":
			target=Quote.successor(ui.services.workstation,item.definition_id)
		"install":
			ui.select_item(eligible_part,choose_part.bind(request))
	refresh()

func eligible_part(item:Dictionary)->bool:
	return ui.services.inventory.definitions[item.definition_id].category=="plugin"

func choose_part(id:String,request:int):
	if not is_visible_in_tree() or request!=ticket or not ui.state.items.has(id):return
	if not eligible_part(ui.state.items[id]):return
	target=id
	refresh()

func choose_slot(slot:String):
	target=slot
	refresh()

func refresh():
	for host:Control in [focus_panel,invoice]:
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
	quote={}
	approved=null
	for key in buttons:
		buttons[key].add_theme_stylebox_override("normal",Screen.flat(Color("215057") if mode==key else Color("10232d"),Screen.ICE if mode==key else Color("344953"),12))
	layout.line(focus_panel,"当前物品",Screen.PAPER,20,true)
	layout.line(invoice,"操作预览    /    "+Verbs[mode],Screen.PAPER,20,true)
	if not ui.state.items.has(selected):
		empty()
		return
	var item:Dictionary=ui.state.items[selected]
	identity(focus_panel,item)
	var d:Dictionary=ui.services.inventory.definitions[item.definition_id]
	if d.get("durability",0)>0:line(focus_panel,"耐久    %d / %d"%[item.durability,d.durability],Screen.PAPER,18)
	if item.capacity>0:line(focus_panel,"电量    %d / %d"%[item.energy,item.capacity],Screen.ICE,18)
	if d.category=="ranged":line(focus_panel,Quote.performance(item),Screen.PAPER,16)
	if d.get("slot","")=="capacitor" and d.has("benefit"):line(focus_panel,d.benefit,Screen.ICE,16)
	if mode=="uninstall":
		for slot in item.plugins:
			var part:Dictionary=ui.state.items[item.plugins[slot]]
			var b:=ui.button("选择 "+ui.definition_name(part.definition_id),choose_slot.bind(slot),focus_panel)
			Screen.style_button(b,slot==target,true)
			b.icon=Art.icon(part.definition_id)
	else:
		var parts:=PackedStringArray()
		for module in item.plugins.values():
			parts.append(ui.definition_name(ui.state.items[module].definition_id))
		if not parts.is_empty():line(focus_panel,"已安装    "+"、".join(parts))
		if item.quantity>1:line(focus_panel,"整组数量    %d"%item.quantity,Screen.AMBER)
	spacer(focus_panel)
	layout.move_button(ui.button("重新选择",choose.bind(mode),focus_panel),focus_panel,false,"pick")
	if mode in ["install","uninstall"] and target.is_empty():
		if mode=="install":
			line(invoice,"选择要装入的插件。只允许装到空槽。")
			layout.move_button(ui.button("选择插件",func():ui.select_item(eligible_part,choose_part.bind(ticket)),invoice),invoice,true,"install")
		else:line(invoice,"在左侧物品下方选择要卸下的插件。")
		spacer(invoice)
	else:
		quote=Quote.describe(ui,station,mode,selected,target)
		show_quote()
	layout.move_button(ui.button("取消操作",cancel,invoice),invoice,false,"cancel")

func empty():
	layout.art(focus_panel,"workstation",not ui.services.building.active(ui.state,station),178)
	var active:bool=ui.services.workstation.allowed(ui.state,station)
	line(focus_panel,"选择已装备、背包或仓库中的物品。" if active else "先修好工作站，在清晨或黄昏使用。",Screen.PAPER,18)
	line(focus_panel,"同名装备可以看编号区分。")
	spacer(focus_panel)
	layout.move_button(ui.button("选择物品",choose.bind(mode),focus_panel),focus_panel,true,"pick")
	Works.badge(invoice,Works.icon(Icons[mode]),96)
	line(invoice,{"study":"选一张带回来的图纸，确认后学会配方。","repair":"根据受损程度消耗废料，恢复耐久。","upgrade":"每次升一级，只需补齐材料和电量的差额。","install":"先选装备，再选插件。","uninstall":"选择已安装插件的装备，卸下后放回仓库。","dismantle":"拆解会消耗选中的整组物品。"}[mode],Screen.ICE,19)
	line(invoice,"选好后可以先看要花什么、能得到什么。")
	spacer(invoice)
	layout.move_button(ui.button("查看制作配方",ui.show_production.bind(station),invoice),invoice,false,"plans")

func identity(host:Control,item:Dictionary):
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	host.add_child(row)
	Works.badge(row,Art.icon(item.definition_id),80)
	var info:=VBoxContainer.new()
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	layout.line(info,ui.definition_name(item.definition_id),Screen.PAPER,19,true)
	layout.line(info,"%s    #%s"%[Source.get(item.container_id,"物品"),str(item.id).trim_prefix("item_")],Screen.ICE)

func show_quote():
	if quote.has("part"):
		identity(invoice,quote.part)
		var benefit:String=ui.services.inventory.definitions[quote.part.definition_id].get("benefit","")
		if not benefit.is_empty() and mode=="install":line(invoice,benefit,Screen.ICE,16)
	elif quote.output!="":
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		invoice.add_child(row)
		Works.badge(row,Art.icon(quote.output),52 if mode=="upgrade" else 80)
		var title:Label=layout.line(row,ui.definition_name(quote.output),Screen.PAPER,19,true)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if quote.cost!="":line(invoice,quote.cost,Screen.AMBER,18)
	if quote.summary!="":line(invoice,quote.summary,Danger if mode=="dismantle" else Screen.ICE)
	if quote.reason!="":line(invoice,quote.reason,Danger)
	spacer(invoice)
	if mode=="upgrade" and not target.is_empty() and ui.services.production.recipes.has(target):
		var r:Dictionary=ui.services.production.recipes[target]
		var cost:String=layout.cost(ui,r.cost)
		line(invoice,"直接制作    /    储能 %d\n%s"%[r.energy,cost])
		layout.move_button(ui.button("查看直接制作",open_recipe,invoice),invoice,false,"plans")
	approved=ui.button("确认"+Verbs[mode],commit.bind(ticket),invoice)
	approved.disabled=not quote.ok
	layout.move_button(approved,invoice,quote.ok,"approve")
	if mode=="dismantle" and quote.ok:
		approved.add_theme_stylebox_override("normal",Screen.flat(Danger,Screen.PAPER,14))

func open_recipe():
	if not is_visible_in_tree() or target.is_empty():return
	ui.selected_recipe=target
	ui.show_production(station)

func commit(request:int):
	if not is_visible_in_tree() or ui.inventory_panel.visible or request!=ticket or not quote.get("ok",false):return
	var current:=Quote.describe(ui,station,mode,selected,target)
	if current!=quote:
		ui.report(false,"","物品或可用空间已变化，请重新确认。")
		refresh()
		return
	var ok:bool=ui.services.workstation.modify(ui.state,station,selected,mode,target,true)
	ui.report(ok,Verbs[mode]+"完成","未能操作，物品未改变。")
	if ok:ui.show_workstation(station)
	else:refresh()
