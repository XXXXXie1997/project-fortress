class_name BaseManagementUI
extends CanvasLayer
const Kit=preload("res://scripts/ui/keeper_theme.gd")
signal world_changed
signal placement_requested(type: String, moving_id: String)
var state: Dictionary
var services: Dictionary
var inventory_panel: InventoryPanel
var root_panel: PanelContainer
var content: VBoxContainer
var scroll: ScrollContainer
var message: Label
var resource_status: Label
var inventory_energy: Label
var facility_layout
var presentation_obscured := false
var feedback_obscured := false
var activity_label: Label
var activity_id := ""
var activity_kind := ""
var selected_building := ""
var sell_basket: Array = []
var buy_basket: Array = []
var target := "warehouse"
var confirmation: ConfirmationDialog
var pending: Callable
var selected_recipe := ""
func bind_context(s: Dictionary, context: Dictionary) -> void:
	state=s
	services=context
	# Catalog augmentation belongs to runtime composition, not a second inventory.
	for file in ["crops","trade","equipment_recipes"]:
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/"+file+".json"))
		services.inventory.definitions.merge(data.get("item_definitions",{}))
func _ready() -> void:
	root_panel=PanelContainer.new()
	preload("res://scripts/ui/wasteland_theme.gd").apply(root_panel)
	var frame=preload("res://scripts/ui/wasteland_theme.gd").box("panel_normal").duplicate()
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:frame.set_content_margin(side,preload("res://scripts/ui/wasteland_theme.gd").PANEL_PADDING)
	root_panel.add_theme_stylebox_override("panel",frame)
	root_panel.position=Vector2(56,44)
	root_panel.size=Vector2(1120,584)
	add_child(root_panel)
	scroll=ScrollContainer.new();scroll.custom_minimum_size=Vector2(1120,584);root_panel.add_child(scroll)
	content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(content)
	message=Label.new();preload("res://scripts/ui/wasteland_theme.gd").apply(message);message.position=Vector2(400,8);message.size=Vector2(380,60);message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(message)
	inventory_panel=InventoryPanel.new();inventory_panel.bind_state(state,services.inventory);add_child(inventory_panel)
	inventory_energy=Label.new()
	inventory_energy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var inventory_content:Node=inventory_panel.loot_panel
	inventory_content.add_child(inventory_energy);inventory_energy.position=Vector2(12,12)
	resource_status=Label.new();resource_status.position=Vector2(340,38);resource_status.set_meta("backdrop_rect",Rect2(-60,-14,300,78));add_child(resource_status)
	preload("res://scripts/ui/keeper_backdrop.gd").attach(resource_status)
	var energy_icon:=TextureRect.new();energy_icon.texture=Kit.symbol("station");energy_icon.position=Vector2(-44,2);energy_icon.size=Vector2(32,32);energy_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;energy_icon.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;resource_status.add_child(energy_icon)
	confirmation=ConfirmationDialog.new();confirmation.theme=preload("res://scripts/ui/wasteland_theme.gd").get_theme();add_child(confirmation)
	preload("res://scripts/ui/keeper_theme.gd").configure_dialog(confirmation)
	confirmation.canceled.connect(func():pending=Callable())
	confirmation.confirmed.connect(func():
		var action:=pending
		pending=Callable()
		if action.is_valid():action.call())
	show_buildings()
func button(label: String, callback: Callable, parent: Node = null) -> Button:
	var b:=Button.new();b.text=label;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.custom_minimum_size.y=preload("res://scripts/ui/wasteland_theme.gd").BUTTON_HEIGHT
	(parent if parent!=null else content).add_child(b);b.pressed.connect(callback)
	if label.begins_with("返回"):Kit.icon_button(b,"back",label)
	elif label.begins_with("维修"):b.icon=Kit.symbol("repair")
	elif label.begins_with("升级") or label.begins_with("强化"):b.icon=Kit.symbol("upgrade")
	return b
func clear(title: String) -> void:
	preload("res://scripts/ui/panel_transition.gd").reveal(root_panel)
	content.remove_meta("reference_custom")
	call_deferred("_arrange_reference",title)
	activity_label=null
	activity_id=""
	activity_kind=""
	scroll.set_deferred("scroll_vertical",0)
	scroll.custom_minimum_size=Vector2(1120,584)
	root_panel.size=Vector2(1120,584)
	for child in content.get_children():content.remove_child(child);child.queue_free()
	var label:=Label.new();label.text=title;content.add_child(label)
	button("关闭面板 · 继续鼠标施工",func():preload("res://scripts/ui/panel_transition.gd").dismiss(root_panel))
func report(ok: bool, success: String, failure: String = "操作被拒绝：请检查阶段、设施状态、材料及容量。") -> void:
	message.text=success if ok else failure
	message.add_theme_color_override("font_color",Kit.ACCENT if ok else Kit.WARNING)
	if ok and services.has("farming"): services.farming.collect_ready(state)
	if ok:world_changed.emit()
	if facility_layout!=null:facility_layout.reported(self)
func show_buildings() -> void:
	preload("res://scripts/ui/panel_transition.gd").reveal(root_panel);clear("基地建设")
	for type: String in ["generator","turret","farm"]:
		var construct:=button({"generator":"建造发电厂","turret":"建造炮塔","farm":"开垦农田"}[type],func():placement_requested.emit(type,"");preload("res://scripts/ui/panel_transition.gd").dismiss(root_panel))
		construct.icon=facility_art(type);construct.add_theme_constant_override("icon_max_width",36)
	button("扩建区域 / 居民位",func():report(services.building.expand(state),"扩建完成"))
	button("打开仓库与装备",func():inventory_panel.open_panel())
	var storage:=Label.new();storage.text="仓库等级 %d · \ue000 %.0f / %.0f
格子 %d × %d" % [state.base.get("station_level",1),state.base.energy_store.energy,state.base.energy_store.capacity,state.containers.warehouse.width,state.containers.warehouse.height];content.add_child(storage)
func inspect(id: String) -> void:
	if not state.base.buildings.has(id):return
	selected_building=id;preload("res://scripts/ui/panel_transition.gd").reveal(root_panel)
	var b: Dictionary=state.base.buildings[id]
	clear("设施：%s  等级%s
耐久 %.0f / %.0f" % [name_for(b.type),b.level,b.durability,b.maximum])
	var visual:=TextureRect.new()
	visual.texture=facility_art(b.type,b.durability<=0)
	visual.custom_minimum_size=Vector2(120,120)
	visual.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	visual.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(visual)
	visual.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var attributes:=Label.new()
	attributes.text={"warehouse":"仓储与无线充能","generator":"为基地提供能源","turret":"基地防御","technology":"研究与设施升级","quest":"接取及交付任务","farm":"种植与收获","trade":"物资交易与当日回购","workstation":"制作、维修与改装"}.get(b.type,"")
	if b.type=="warehouse":
		attributes.text+="\n%s  %.0f / %.0f    ·    %d × %d 格" % [Kit.STATION,state.base.energy_store.energy,state.base.energy_store.capacity,state.containers.warehouse.width,state.containers.warehouse.height]
	elif b.type=="farm":attributes.text+="\n"+farm_status(id)
	elif b.type=="workstation":attributes.text+="\n"+production_status(id)
	content.add_child(attributes)
	button("移动（免费）",func():placement_requested.emit(b.type,id);preload("res://scripts/ui/panel_transition.gd").dismiss(root_panel))
	button("维修 / 原位重建",func():report(services.building.repair(state,id),"设施修复完成");inspect(id))
	button("升级",func():report(upgrade_building(id),"设施升级完成");inspect(id))
	var demolish:=button("拆除并返还材料",func():report(services.building.demolish(state,id),"拆除完成","无法拆除：预置设施、未清订单/作物或退款空间不足。");show_buildings())
	demolish.add_theme_color_override("font_color",Kit.DANGER)
	if b.type=="workstation":
		button("制作与订单",func():show_production(id))
		button("维修 / 强化 / 拆解 / 插件",func():show_workstation(id))
	if b.type=="farm":button("农业批次",func():show_farm(id))
	if b.type=="trade":button("进入双篮交易",show_trade)
	if b.type=="warehouse":button("仓库 / 能源 / 装备",func():inventory_panel.open_panel())
	button("返回建设",show_buildings)
func facility_art(kind:String,ruined:bool=false)->Texture2D:
	return FortressArt.crop_texture("material",1) if kind=="farm" else FortressArt.facility_texture(kind,ruined)

func name_for(type: String) -> String:
	return {"generator":"发电厂","turret":"炮塔","farm":"农田","warehouse":"仓库能源站","technology":"科技终端","quest":"任务终端","workstation":"工作站","trade":"贸易站"}.get(type,"设施")
func show_production(id: String) -> void:
	if facility_layout!=null:
		facility_layout.open_activity(self,id,"orders","制作与订单")
		return
	clear("工作站 / 制作")
	content.set_meta("reference_custom",true)
	var layout=preload("res://scripts/ui/reference_layout.gd")
	var strip:=HBoxContainer.new();strip.add_theme_constant_override("separation",preload("res://scripts/ui/wasteland_theme.gd").GAP_SECTION);content.add_child(strip)
	var recipes=layout.column(strip,296)
	var recipe_rows:VBoxContainer=recipes
	var detail=layout.column(strip,440)
	var progress=layout.column(strip,312)
	if not services.production.recipes.has(selected_recipe):selected_recipe=services.production.recipes.keys()[0]
	for recipe:String in services.production.recipes:
		var r:Dictionary=services.production.recipes[recipe]
		var choice:=button(definition_name(r.output.keys()[0]),func():selected_recipe=recipe;show_production(id),recipe_rows)
		choice.custom_minimum_size=Vector2(264,preload("res://scripts/ui/keeper_theme.gd").BUTTON_HEIGHT)
		if recipe==selected_recipe:choice.add_theme_stylebox_override("normal",preload("res://scripts/ui/wasteland_theme.gd").box("button_selected"))
	var recipe_id:=selected_recipe
	var r:Dictionary=services.production.recipes[recipe_id]
	var name_label:=Label.new();name_label.text=definition_name(r.output.keys()[0]);name_label.add_theme_font_size_override("font_size",preload("res://scripts/ui/wasteland_theme.gd").FONT_SECTION);detail.add_child(name_label)
	var art:=TextureRect.new();art.texture=inventory_panel.item_icon(r.output.keys()[0]);art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;art.custom_minimum_size=Vector2(80,80);detail.add_child(art)
	var quantity:=SpinBox.new();quantity.min_value=1;quantity.max_value=99;detail.add_child(quantity)
	var cost:=Label.new();cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.add_child(cost)
	var update_cost=func(_v):cost.text="预付材料："+cost_text(r.cost)+" / 每份\n\ue000  "+str(float(r.energy)*quantity.value)+"\n按阶段产能交付，取消返还未产部分。"
	quantity.value_changed.connect(update_cost);update_cost.call(1)
	var submit:=button("制作 "+name_label.text,func():report(submit_order(id,recipe_id,int(quantity.value)),"已预付并下单",order_block_reason(id,recipe_id,int(quantity.value)));show_production(id),detail)
	submit.disabled=state.base.buildings[id].has("order")
	if submit.disabled:submit.text="当前设施已有订单"
	activity_id=id;activity_kind="production";activity_label=Label.new();activity_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;progress.add_child(activity_label);activity_label.text=production_status(id)
	button("取消订单 · 退还未产部分",func():report(services.production.cancel(state,id),"已取消并退未产成本",cancel_block_reason(id));show_production(id),progress)
	button("查看已产成品",func():
		var products:Array=[]
		for definition:Dictionary in services.production.recipes.values():products.append_array(definition.output.keys())
		load("res://scripts/ui/inventory/consumer_adapters.gd").production(inventory_panel,products),progress)
	button("返回设施",func():inspect(id),progress)
func show_farm(id: String) -> void:
	if facility_layout!=null:
		facility_layout.open_activity(self,id,"farm","农田种植")
		return
	clear("农田 · 独立批次")
	for crop: String in services.farming.crops:
		var c: Dictionary=services.farming.crops[crop]
		var plant:=button("种植 "+("催化作物" if crop=="catalyst" else "材料作物")+"\n"+cost_text(c.cost),func():report(services.farming.plant(state,id,crop),"已种植",plant_block_reason(id,crop));show_farm(id))
		plant.icon=FortressArt.crop_texture(crop,2);plant.add_theme_constant_override("icon_max_width",32)
	activity_id=id;activity_kind="farm"
	activity_label=Label.new();activity_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(activity_label)
	activity_label.text=farm_status(id)
	button("返回设施",func():inspect(id))
func select_item(filter: Callable, callback: Callable) -> void:
	inventory_panel.open_selector(filter,callback,true)
func show_workstation(id: String) -> void:
	if facility_layout!=null:
		facility_layout.open_activity(self,id,"bench","装备工坊")
		return
	clear("工作站 · 选择准确实例")
	for action: String in ["repair","dismantle"]:
		button({"repair":"维修指定装备","dismantle":"拆解指定物品"}[action],func():
			select_item(func(i):return true,func(item_id):
				pending=func():report(services.workstation.modify(state,id,item_id,action,"",true),"操作完成")
				var item:Dictionary=state.items[item_id]
				var maximum:float=services.inventory.definitions[item.definition_id].get("durability",0)
				var amount:int=maxi(1,ceili(services.workstation.config.repair_scrap*(1.0-float(item.durability)/maximum))) if maximum>0 else 0
				confirmation.title="维修装备" if action=="repair" else "拆解物品"
				confirmation.ok_button_text="维修" if action=="repair" else "拆解"
				confirmation.dialog_text="确认"+("维修" if action=="repair" else "拆解")+"："+inventory_panel.display_name(item_id)+"\n"+("消耗废料×"+str(amount) if action=="repair" else "返还废料×"+str(services.workstation.config.dismantle_scrap))+"；背包可能溢出。"
				confirmation.popup_centered()))
	button("强化 / 升级",func():
		select_item(func(i):return services.workstation.config.tiers.has(i.definition_id),func(item_id):
			clear("选择目标等级")
			var old: Dictionary=services.workstation.config.tiers[state.items[item_id].definition_id]
			for target_id: String in services.workstation.config.tiers:
				var tier: Dictionary=services.workstation.config.tiers[target_id]
				if tier.family==old.family and int(tier.level)==int(old.level)+1:
					button("升级 · 本次材料"+tier_difference(old,tier)+"  "+Kit.STATION+str(float(tier.energy)-float(old.energy)),func():report(services.workstation.modify(state,id,item_id,"upgrade",target_id),"升级完成，保留电量与插件");show_workstation(id))))
	button("装入插件",func():
		select_item(func(i):return services.inventory.definitions[i.definition_id].category=="ranged",func(weapon_id):
			select_item(func(i):return services.inventory.definitions[i.definition_id].category=="plugin",func(plugin_id):report(services.workstation.modify(state,id,weapon_id,"install",plugin_id),"插件已安装"))))
	button("卸下插件",func():
		select_item(func(i):return not i.plugins.is_empty(),func(weapon_id):
			clear("选择插件槽")
			for slot: String in state.items[weapon_id].plugins:button("卸下 "+slot,func():report(services.workstation.modify(state,id,weapon_id,"uninstall",slot),"已卸回仓库"))))
	button("返回设施",func():inspect(id))
func show_trade() -> void:
	if facility_layout!=null:
		for b:Dictionary in state.base.buildings.values():
			if b.type=="trade":
				facility_layout.open_activity(self,b.id,"trade","贸易站")
				return
		return
	clear("贸易 · 双方放入交易篮后统一结算")
	scroll.custom_minimum_size=Vector2(1120,584);root_panel.size=Vector2(1120,584)
	var columns:=HBoxContainer.new();content.add_child(columns)
	var net:=0
	for side in ["sell","buy"]:
		var half:=VBoxContainer.new();half.custom_minimum_size.x=548;columns.add_child(half)
		var header:=Label.new();header.add_theme_font_size_override("font_size",preload("res://scripts/ui/wasteland_theme.gd").FONT_SECTION);header.text="我方 · 出售" if side=="sell" else "商人 · 购买 / 当日回购";half.add_child(header)
		var pair:=HBoxContainer.new();half.add_child(pair)
		var available:=trade_column(pair)
		var basket_view:=trade_column(pair)
		var label:=Label.new();label.text="可选物品（点击放入）";available.add_child(label)
		var basket_title:=Label.new();basket_title.text="交易篮（点击撤回）";basket_view.add_child(basket_title)
		var locations:Array=["bag","warehouse","equipment"] if side=="sell" else ["shop","buyback"]
		var basket:Array=sell_basket if side=="sell" else buy_basket
		for location:String in locations:
			for item:Dictionary in services.inventory.items_in(state,location):
				var price:int=trade_price(item.id,side=="sell")
				var name:String=definition_name(item.definition_id)
				if name=="物资":name=inventory_panel.display_name(item.id)
				var origin:String={"bag":"背包","warehouse":"仓库","equipment":"已装备","shop":"商店","buyback":"当日回购"}[location]
				var label_text:String="%s ×%d\n%s %d  ·  %s" % [name,item.quantity,Kit.STATION,price,origin]
				var dest:Node=basket_view if item.id in basket else available
				var row:=button(label_text,func():
					if item.id in basket:basket.erase(item.id)
					else:basket.append(item.id)
					show_trade(),dest)
				row.icon=inventory_panel.item_icon(item.definition_id)
				row.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
				row.alignment=HORIZONTAL_ALIGNMENT_LEFT
				row.tooltip_text=name+"\n"+inventory_panel.item_attributes(item)+"\n"+("当日原价回购" if location=="buyback" else "价格不受电量影响")
				if item.id in basket:net+=price if side=="sell" else -price
	var summary:=Label.new();summary.add_theme_color_override("font_color",Kit.ACCENT);summary.text="卖出 %d 件 / 买入 %d 件  \ue000 %+d · 当前 %.0f / %.0f" % [sell_basket.size(),buy_basket.size(),net,state.base.energy_store.energy,state.base.energy_store.capacity];content.add_child(summary)
	var actions:=HBoxContainer.new();actions.add_theme_constant_override("separation",preload("res://scripts/ui/wasteland_theme.gd").GAP);content.add_child(actions)
	button("送到："+("仓库" if target=="warehouse" else "背包"),func():target="bag" if target=="warehouse" else "warehouse";show_trade(),actions)
	var settle:=button("统一成交",func():commit_trade(false),actions)
	settle.add_theme_stylebox_override("normal",Kit.button_box("selected"))
	button("清空两篮",func():sell_basket.clear();buy_basket.clear();show_trade(),actions)
	button("返回建设",show_buildings,actions)
	for action:Control in actions.get_children():action.custom_minimum_size=Vector2(262,preload("res://scripts/ui/keeper_theme.gd").BUTTON_HEIGHT)
func trade_column(parent:Node)->VBoxContainer:
	var frame:=PanelContainer.new();frame.custom_minimum_size=Vector2(262,360);frame.add_theme_stylebox_override("panel",preload("res://scripts/ui/wasteland_theme.gd").box("panel_inset"));parent.add_child(frame)
	var list:=ScrollContainer.new();list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;frame.add_child(list)
	var rows:=VBoxContainer.new();rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_child(rows)
	return rows
func trade_price(id: String, selling: bool) -> int:
	return services.trade.price(state,id,true) if selling else services.trade.purchase_price(state,id)
func commit_trade(confirmed: bool) -> void:
	var result:Dictionary=services.trade.transact(state,sell_basket,buy_basket,target,confirmed)
	if result.get("confirmation_required",false):
		confirmation.title="交易结算"
		confirmation.ok_button_text="确认成交"
		confirmation.dialog_text="储能损失  %.0f\n背包溢出  %d 件" % [result.get("lost_energy",0),result.get("overflow",[]).size()]
		pending=func():commit_trade(true)
		confirmation.popup_centered();return
	report(result.ok,trade_result_text(result),"交易未提交：检查资源、设施、阶段或已变动商品。")
	if result.ok:sell_basket.clear();buy_basket.clear()
	show_trade()


func upgrade_building(id: String) -> bool:
	var b: Dictionary=state.base.buildings[id]
	if b.type=="warehouse":
		if not state.base.get("technology",{}).has("storage") or int(b.level)>=2:
			message.text="仓库升级需要对应科技许可。"
			return false
	return services.building.upgrade(state,id)


func definition_name(type: String) -> String:
	return preload("res://scripts/content/catalog.gd").item_name(type)

func cost_text(cost: Dictionary) -> String:
	var parts:PackedStringArray=[]
	for type:String in cost:parts.append(definition_name(type)+"×"+str(cost[type]))
	return " / ".join(parts)
func tier_difference(old: Dictionary, next: Dictionary) -> String:
	var costs:Dictionary={}
	for key:String in next.materials:
		var difference:int=int(next.materials[key])-int(old.materials.get(key,0))
		if difference>0:costs[key]=difference
	return cost_text(costs)
func submit_order(id: String, recipe: String, quantity: int) -> bool:
	if services.workstation.config.recipes.has(recipe):return services.workstation.craft(state,id,recipe,quantity)
	return services.production.order(state,id,recipe,quantity)


func _process(_dt: float) -> void:
	if resource_status==null:return
	var ui_scale:=preload("res://scripts/ui/pixel_layout.gd").ui_scale(get_viewport().get_visible_rect().size)
	root_panel.scale=Vector2.ONE*ui_scale;root_panel.position=Vector2(56,44)*ui_scale
	resource_status.scale=Vector2.ONE*ui_scale;resource_status.position=Vector2(360,38)*ui_scale
	message.scale=Vector2.ONE*ui_scale
	message.position=Vector2((get_viewport().get_visible_rect().size.x-message.size.x*ui_scale)*0.5,8*ui_scale)
	if is_instance_valid(activity_label) and state.base.buildings.has(activity_id):
		activity_label.text=production_status(activity_id) if activity_kind=="production" else farm_status(activity_id)
	if facility_layout==null:
		var station_active:=false
		for b:Dictionary in state.base.buildings.values():
			if b.type=="warehouse":station_active=b.durability>0
		resource_status.tooltip_text="基地储能"
		resource_status.text="%.0f / %.0f\n无线充能站 / %s" % [state.base.energy_store.energy,state.base.energy_store.capacity,"运行中" if station_active else "废墟停用"]
		inventory_energy.position=Vector2(-360,-52)
		inventory_energy.size=Vector2(360,40);inventory_energy.clip_text=true
		inventory_energy.visible=false
		inventory_energy.text="\ue000 %.0f / %.0f" % [state.base.energy_store.energy,state.base.energy_store.capacity]
		resource_status.visible=not presentation_obscured and not inventory_panel.visible and not root_panel.visible
	else:
		resource_status.hide()
		inventory_energy.hide()
	message.visible=not presentation_obscured and not feedback_obscured and not inventory_panel.visible
	if facility_layout!=null:facility_layout.update_feedback(self,_dt)

func presentation_open() -> bool:
	return root_panel.visible or inventory_panel.visible or is_modal_open()

func is_modal_open() -> bool:
	return confirmation.visible or (inventory_panel!=null and inventory_panel.dialog.visible)


func trade_result_text(result: Dictionary) -> String:
	var text:="交易完成，\ue000 %+d。" % int(result.get("actual_net",0))
	var counts:Dictionary={}
	for destination:Dictionary in result.get("destinations",{}).values():
		var location:String=destination.get("destination","")
		counts[location]=int(counts.get(location,0))+1
	for location:String in counts:
		text+=" %s收到%d件。" % [{"bag":"背包","warehouse":"仓库","ground":"地面箱"}.get(location,"容器"),counts[location]]
	if not result.get("overflow",[]).is_empty():text+=" 背包缩容溢出已按确认安置。"
	return text


func phase_note() -> String:
	return {"morning":"清晨准备","day":"白天","dusk":"黄昏准备","night":"夜间"}.get(state.phase,"当前阶段")

func action_restriction() -> String:
	if state.base.get("combat",false):return "战斗中：不能下单、取消或种植。"
	if not services.building.preparation(state):return phase_note()+"：仅清晨或黄昏准备阶段可下单、取消或种植。"
	return phase_note()+"：可安排生产与种植。"

func production_status(id: String) -> String:
	var b:Dictionary=state.base.buildings[id]
	var text:=action_restriction()
	if not b.has("order"):
		return text+"\n当前无进行中订单。"+("设施已成废墟，修复后可开工。" if not services.building.active(state,id) else "可选择配方与数量。")
	var order:Dictionary=b.order
	var recipe:Dictionary=services.production.recipes[order.recipe]
	text+="\n配方："+definition_name(recipe.output.keys()[0])+"\n已产 %d / 总量 %d · 剩余 %d\n每阶段最多 %d 份" % [order.produced,int(order.produced)+int(order.remaining),order.remaining,recipe.capacity]
	if not services.building.active(state,id):text+="\n废墟暂停：保留订单与预付款，修复后继续。"
	elif not services.inventory.exchange(state,{},recipe.output,false).ok:text+="\n满仓暂停：下一份成品无法入库，请先腾出仓库空间。"
	else:text+="\n正常待产：白天或夜间结束时结算，不随现实等待产出。"
	return text

func farm_status(id: String) -> String:
	var b:Dictionary=state.base.buildings[id]
	var batches:Array=b.get("batches",[])
	var text:=action_restriction()+"\n已种 %d / %d 批" % [batches.size(),services.building.config.types.farm.plots]
	if not services.building.active(state,id):text+="\n废墟暂停：作物批次保留，修复后继续生长和收获。"
	if batches.is_empty():text+="\n当前没有作物。"
	for index in range(batches.size()):
		var batch:Dictionary=batches[index]
		var crop:Dictionary=services.farming.crops[batch.crop]
		var ready:bool=not batch.harvest.is_empty()
		var state_text:="生长中，等待阶段结束"
		if ready:
			state_text="成熟待收"
			if not services.inventory.exchange(state,{},batch.harvest,false).ok:state_text+=" · 满仓留田，请腾出仓库空间"
			else:state_text+=" · 入库空间已具备"
		if not services.building.active(state,id):state_text+=" · 设施已毁暂停"
		text+="\n第%d批 %s\n阶段 %d / %d · 剩余 %d 阶段\n%s" % [index+1,"催化作物" if batch.crop=="catalyst" else "材料作物",batch.age,crop.stages,maxi(0,int(crop.stages)-int(batch.age)),state_text]
	return text

func missing_materials(cost:Dictionary,quantity:int=1) -> String:
	var missing:PackedStringArray=[]
	for type:String in cost:
		var shortage:int=int(cost[type])*quantity-services.inventory.count(state,type,"warehouse")
		if shortage>0:missing.append(definition_name(type)+"缺"+str(shortage))
	return "、".join(missing)

func order_block_reason(id:String,recipe_id:String,quantity:int) -> String:
	if not services.building.preparation(state):return action_restriction()
	if not services.building.active(state,id):return "工作站已成废墟，请先修复。"
	if state.base.buildings[id].has("order"):return "已有生产订单；每设施仅一单，请完成或取消当前订单。"
	var recipe:Dictionary=services.production.recipes[recipe_id]
	var missing:=missing_materials(recipe.cost,quantity)
	if not missing.is_empty():return "材料不足："+missing
	if state.base.energy_store.energy<float(recipe.energy)*quantity:return "基地能源不足：整单需 "+str(float(recipe.energy)*quantity)
	for tech in recipe.get("requires",[]):
		if not state.base.get("technology",{}).has(tech):return "尚未解锁该配方所需科技。"
	return "无法下单，请重新检查设施与配方资格。"

func plant_block_reason(id:String,crop_id:String) -> String:
	if not services.building.preparation(state):return action_restriction()
	if not services.building.active(state,id):return "农田已成废墟，请先修复。"
	if state.base.buildings[id].get("batches",[]).size()>=services.building.config.types.farm.plots:return "农田批次已满，请等待收获入库。"
	var missing:=missing_materials(services.farming.crops[crop_id].cost)
	return "种植材料不足："+missing if not missing.is_empty() else "当前不能种植，请重新检查农田状态。"

func cancel_block_reason(id:String) -> String:
	if not services.building.preparation(state):return action_restriction()
	var b:Dictionary=state.base.buildings[id]
	if not b.has("order"):return "当前没有可取消的订单。"
	var order:Dictionary=b.order
	var recipe:Dictionary=services.production.recipes[order.recipe]
	var refund_energy:float=float(recipe.energy)*int(order.remaining)
	if state.base.energy_store.energy+refund_energy>state.base.energy_store.capacity:return "无法取消：退回未产部分能源后将超过储能上限，请先腾出储能空间。"
	return "无法取消：仓库放不下未产部分退料，请先腾出物品空间。"

func _arrange_reference(title:String):
	if facility_layout!=null and facility_layout.arrange(self,title):return
	preload("res://scripts/ui/reference_layout.gd").management(content,title)
