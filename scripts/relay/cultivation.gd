extends HBoxContainer
## Each field retains its actual batches. Harvest contents exist only once
## the farming service has rolled them and are never claimed by this view.
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const Art=preload("res://scripts/relay/supplies.gd")
const Dim=Color("aec1bb")
const Names={"catalyst":"催化作物","material":"材料作物"}
var ui:BaseManagementUI
var layout
var farm:String
var last_batches:Array
var last_durability:float

func _process(_delta:float):
	if not is_visible_in_tree() or not ui.state.base.buildings.has(farm):return
	var record:Dictionary=ui.state.base.buildings[farm]
	# Warehouse space may be released while a mature batch is still on screen.
	if last_batches!=record.get("batches",[]) or last_durability!=record.durability:
		ui.show_farm(farm)

func setup(owner_ui:BaseManagementUI,id:String):
	ui=owner_ui
	farm=id
	layout=ui.facility_layout
	add_theme_constant_override("separation",14)
	var record:Dictionary=ui.state.base.buildings[farm]
	var batches:Array=record.get("batches",[])
	last_batches=batches.duplicate(true)
	last_durability=record.durability
	var capacity:int=ui.services.building.config.types.farm.plots
	for kind:String in ui.services.farming.crops:
		planting_card(kind,capacity<=batches.size(),record.durability<=0)
	var host:VBoxContainer=layout.plate(self,Vector2(408,518))
	layout.line(host,"田间批次    %d / %d"%[batches.size(),capacity],Screen.PAPER,20,true)
	for i in capacity:
		var box:=PanelContainer.new()
		var fill:=Screen.flat(Color("10222e"),Color("345060"),12)
		fill.content_margin_top=10
		fill.content_margin_bottom=10
		box.add_theme_stylebox_override("panel",fill)
		box.custom_minimum_size.y=121
		host.add_child(box)
		var batch:=VBoxContainer.new()
		box.add_child(batch)
		batch.alignment=BoxContainer.ALIGNMENT_CENTER
		if i<batches.size():
			describe(batch,batches[i],record.durability<=0)
		else:
			Screen.line(batch,"空闲地块" if record.durability>0 else "废墟停用",Dim).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var tip:=Screen.line(host,"阶段结束时生长，成熟后自动入库。满仓时作物留在田里，有作物时不能拆除。",Dim,17)
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tip.size_flags_vertical=Control.SIZE_EXPAND_FILL
	layout.move_button(ui.button("返回设施",ui.inspect.bind(id),host),host,false,"return")

func planting_card(kind:String,full:bool,down:bool):
	var crop:Dictionary=ui.services.farming.crops[kind]
	var seed_id:String=crop.cost.keys()[0]
	var product_id:String=crop.output.keys()[0]
	var have:int=ui.services.inventory.count(ui.state,seed_id,"warehouse")
	var host:VBoxContainer=layout.plate(self,Vector2(342,518))
	layout.line(host,Names[kind],Screen.PAPER,21,true)
	layout.art(host,"farm",false,143,[{"crop":kind,"age":crop.stages,"harvest":crop.output}])
	var missing:String=ui.missing_materials(crop.cost)
	var seed:=HBoxContainer.new()
	seed.add_theme_constant_override("separation",6)
	host.add_child(seed)
	Works.badge(seed,Art.icon(seed_id),40)
	var price:="种子 × %d    /    仓库有 %d"%[crop.cost[seed_id],have]
	Screen.line(seed,price,Screen.ICE if missing.is_empty() else Screen.AMBER,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var products:=HBoxContainer.new()
	products.add_theme_constant_override("separation",6)
	host.add_child(products)
	Works.badge(products,Art.icon(product_id),40)
	var yield_text:="%d 阶段    /    %s"%[crop.stages,layout.cost(ui,crop.output)]
	Screen.line(products,yield_text,Screen.PAPER,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var guaranteed:bool=ui.state.base.get("technology",{}).has("agriculture")
	Screen.line(host,"稳定返种    /    必定返种" if guaranteed else "返种概率    /    %d%%"%roundi(crop.seed_chance*100.),Dim,17)
	var block:=""
	if not ui.services.building.preparation(ui.state):block="仅准备阶段可种植"
	elif down:block="农田已毁，修复后可种植"
	elif full:block="批次已满，等待收获入库"
	elif not missing.is_empty():block=missing
	var reason:=Screen.line(host,block if block!="" else "种植后占用一块地",Screen.AMBER if block!="" else Dim,17)
	reason.size_flags_vertical=Control.SIZE_EXPAND_FILL
	reason.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var button:=ui.button("种植 "+Names[kind],plant.bind(kind),host)
	button.disabled=block!=""
	layout.move_button(button,host,not button.disabled,"plant")

func plant(kind:String):
	if not is_inside_tree() or not ui.root_panel.visible:return
	var ok:bool=ui.services.farming.plant(ui.state,farm,kind)
	ui.report(ok,"已种植"+Names[kind],"" if ok else ui.plant_block_reason(farm,kind))
	ui.show_farm(farm)

func describe(parent:VBoxContainer,batch:Dictionary,down:bool):
	var stages:int=ui.services.farming.crops[batch.crop].stages
	var ready:bool=not batch.harvest.is_empty()
	var title:="成熟待收" if ready else "生长中"
	if down:title="废墟暂停"
	elif ready and not ui.services.inventory.exchange(ui.state,{},batch.harvest,false).ok:title="满仓留田"
	layout.line(parent,Names[batch.crop]+"    /    "+title,Screen.AMBER if down or ready else Screen.ICE,18,true)
	if ready:
		var harvest:=Screen.line(parent,layout.cost(ui,batch.harvest),Screen.PAPER,16)
		harvest.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		Screen.line(parent,"阶段  %d / %d    ·    剩余 %d 阶段"%[batch.age,stages,stages-int(batch.age)],Dim,17)
		if down: Screen.line(parent,"修复后继续生长",Dim,16)
