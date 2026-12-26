extends HBoxContainer
## The list and invoice are presentation only. Checkout and cancellation use
## the same workstation, warehouse and order as the shared management panel.
const Schedule = preload("res://scripts/relay/production_time.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")
const Art = preload("res://scripts/relay/supplies.gd")
const Dim := Color("aec1bb")
const Danger := Color("ffa080")
const Ink := Color("0e202a")
var ui:BaseManagementUI
var layout
var station:String
var recipes:Dictionary
var choices := {}
var detail:VBoxContainer
var list:ScrollContainer
var quantity:SpinBox
var inputs := {}
var note:Label
var submit:Button
var price:Label
var duration:Label

func setup(owner_ui:BaseManagementUI, id:String):
	ui=owner_ui
	layout=ui.facility_layout
	station=id
	recipes=ui.services.production.recipes
	add_theme_constant_override("separation",14)
	var catalog:VBoxContainer=layout.plate(self,Vector2(320,518))
	detail=layout.plate(self,Vector2(400,518))
	var right:VBoxContainer=layout.plate(self,Vector2(372,518))
	var building:Dictionary=ui.state.base.buildings[id]
	if not recipes.has(ui.selected_recipe): ui.selected_recipe=building.get("order",{}).get("recipe",recipes.keys()[0])
	layout.line(catalog,"制作配方    /    %d"%recipes.size(),Screen.PAPER,20,true)
	list=ScrollContainer.new()
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus=true
	list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	catalog.add_child(list)
	var entries:=VBoxContainer.new()
	entries.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation",4)
	list.add_child(entries)
	for key:String in recipes:
		var r:Dictionary=recipes[key]
		var output:String=r.output.keys()[0]
		var button:=ui.button(title(key),select_recipe.bind(key),entries)
		Screen.style_button(button,false,true)
		button.custom_minimum_size.y=55
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode=TextServer.AUTOWRAP_OFF
		button.add_theme_constant_override("h_separation",10)
		button.icon=Art.icon(output)
		button.tooltip_text="%s    /    储能 %d"%[layout.cost(ui,r.cost),r.energy]
		if needs_tech(r):
			button.tooltip_text+="    /    "+requirement(r)
			button.add_theme_color_override("font_color",Dim)
		choices[key]=button
	show_order(right,building)
	select_recipe(ui.selected_recipe)
	scroll_to_choice.call_deferred()

func scroll_to_choice():
	if is_inside_tree(): list.ensure_control_visible(choices[ui.selected_recipe])

func title(key:String) -> String:
	var label:=ui.definition_name(recipes[key].output.keys()[0])
	if key in ui.state.expedition.get("new_recipes",[]):return label+"   ·   刚学会"
	# Both existing formulas produce a needle. Reveal the tradeoff before selection.
	if key in ["medical","medical_needle"]:
		var r:Dictionary=recipes[key]
		return "%s · 废料%d 电%d"%[label,r.cost.scrap,r.energy]
	return label

func requirement(recipe:Dictionary)->String:
	var source:String=ui.services.inventory.definitions[recipe.output.keys()[0]].get("source","")
	if not source.is_empty():return source
	if "lance" in recipe.get("requires",[]):return "从武器库带回图纸，在装备工坊研究"
	return "需要仓储技术"

func needs_tech(recipe:Dictionary) -> bool:
	for tech in recipe.get("requires",[]):
		if not ui.state.base.get("technology",{}).has(tech): return true
	return false

func select_recipe(key:String):
	for id in choices:
		var button:Button=choices[id]
		button.add_theme_stylebox_override("normal",Screen.flat(Color("215057") if key==id else Ink,Screen.ICE if key==id else Color("2b4149"),10))
	if ui.selected_recipe!=key: layout.order_amount=1
	ui.selected_recipe=key
	for node in detail.get_children():
		detail.remove_child(node)
		node.queue_free()
	inputs.clear()
	var r:Dictionary=recipes[key]
	var output:String=r.output.keys()[0]
	var intro:=HBoxContainer.new()
	intro.add_theme_constant_override("separation",12)
	detail.add_child(intro)
	Works.badge(intro,Art.icon(output),80)
	var text:=VBoxContainer.new()
	text.alignment=BoxContainer.ALIGNMENT_CENTER
	intro.add_child(text)
	layout.line(text,ui.definition_name(output),Screen.PAPER,21,true)
	var tech:=requirement(r) if needs_tech(r) else ("已学会制作" if r.has("requires") and not r.requires.is_empty() else "基础配方")
	var definition:Dictionary=ui.services.inventory.definitions[output]
	if definition.get("category")=="ranged" and definition.has("source") and needs_tech(r):tech="待研究图纸"
	if definition.has("on_return"):
		tech=("枪口" if definition.slot=="muzzle" else "瞄具")+("  ·  待解锁" if needs_tech(r) else "  ·  已学会制作")
	layout.line(text,tech,Screen.AMBER if needs_tech(r) else Dim)
	var benefit:String=definition.get("benefit","")
	if not benefit.is_empty():
		var effect:Label=layout.line(detail,benefit,Screen.ICE,16)
		effect.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",8)
	detail.add_child(bar)
	var label:=Screen.line(bar,"制作份数",Screen.PAPER)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var minus:=ui.button("−",step.bind(-1),bar)
	quantity=SpinBox.new()
	quantity.min_value=1
	quantity.max_value=99
	quantity.step=1
	quantity.value=layout.order_amount
	quantity.custom_minimum_size=Vector2(96,40)
	quantity.alignment=HORIZONTAL_ALIGNMENT_CENTER
	quantity.accessibility_name="制作份数"
	quantity.get_line_edit().add_theme_stylebox_override("normal",Screen.flat(Ink))
	bar.add_child(quantity)
	var plus:=ui.button("＋",step.bind(1),bar)
	for b:Button in [minus,plus]:
		Screen.style_button(b,false,true)
		b.custom_minimum_size=Vector2(46,40)
	duration=Screen.line(detail,"",Dim,17)
	price=layout.line(detail,"",Screen.AMBER,18,true)
	for code:String in r.cost:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		detail.add_child(row)
		Works.badge(row,Art.icon(code),40)
		var material:=Screen.line(row,ui.definition_name(code),Screen.PAPER)
		material.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		material.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var total:=Screen.line(row,"",Dim,17)
		total.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		inputs[code]=total
	note=Screen.line(detail,"",Dim,17)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_vertical=Control.SIZE_EXPAND_FILL
	note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	submit=ui.button("制作 "+ui.definition_name(output),submit_order.bind(key),detail)
	quantity.value_changed.connect(update_totals)
	update_totals(quantity.value)

func step(change:int):
	quantity.value+=change

func update_totals(value:float):
	var r:Dictionary=recipes[ui.selected_recipe]
	var amount:=int(value)
	layout.order_amount=amount
	duration.text="一次 %d 份  ·  %s"%[r.capacity,Schedule.order(ui.state,amount,r.capacity)]
	var power:int=int(r.energy)*amount
	var low:bool=ui.state.base.energy_store.energy<power
	price.text="下单扣除    /    储能 %d"%power
	price.add_theme_color_override("font_color",Danger if low else Screen.AMBER)
	var shortfall:=PackedStringArray()
	for code:String in inputs:
		var cost:int=int(r.cost[code])*amount
		var have:int=ui.services.inventory.count(ui.state,code,"warehouse")
		var line:Label=inputs[code]
		line.text="需 %d    /    有 %d"%[cost,have]
		line.add_theme_color_override("font_color",Danger if cost>have else Screen.ICE)
		if cost>have: shortfall.append(ui.definition_name(code)+"缺 %d"%(cost-have))
	if low:shortfall.append("储能缺 %d"%ceili(power-float(ui.state.base.energy_store.energy)))
	if needs_tech(r):shortfall.append(requirement(r))
	var building:Dictionary=ui.state.base.buildings[station]
	if building.has("order") or building.durability<=0 or not ui.services.building.preparation(ui.state):
		duration.text="每天早晚各做一次，每次最多 %d 份"%r.capacity
	if not ui.services.building.preparation(ui.state):shortfall=PackedStringArray(["清晨或黄昏才能下单"])
	elif building.durability<=0:shortfall=PackedStringArray(["工作站坏了，修好再下单"])
	elif building.has("order"):shortfall=PackedStringArray(["工作站已有订单，完成或取消后可再下单"])
	submit.disabled=not shortfall.is_empty()
	note.text="、".join(shortfall) if submit.disabled else "下单时从仓库扣材料。做好的东西会自动存进仓库。"
	note.add_theme_color_override("font_color",Screen.AMBER if submit.disabled else Dim)
	Screen.style_button(submit,not submit.disabled)
	Works.decorate(submit,"plans")

func submit_order(key:String):
	if not is_inside_tree() or key!=ui.selected_recipe or not ui.root_panel.visible:return
	quantity.apply()
	if submit.disabled:return
	var amount:=int(quantity.value)
	var ok:=ui.submit_order(station,key,amount)
	ui.report(ok,"已下单 %d 份，材料和电已扣除"%amount,"" if ok else ui.order_block_reason(station,key,amount))
	if ok:layout.order_amount=1
	ui.show_production(station)

func show_order(host:Control,building:Dictionary):
	layout.line(host,"当前订单",Screen.PAPER,20,true)
	if not building.has("order"):
		layout.art(host,"workstation",building.durability<=0,146)
		var paused:bool=building.durability<=0
		layout.line(host,"工作站坏了" if paused else "工作站空闲",Screen.AMBER if paused else Screen.ICE,20,true)
		var caption:=Screen.line(host,"每次接一单，早晚各做一次。仓库放不下就停工。",Dim,18)
		caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		caption.size_flags_vertical=Control.SIZE_EXPAND_FILL
	else:
		var order:Dictionary=building.order
		var recipe:Dictionary=recipes[order.recipe]
		var row:=HBoxContainer.new()
		host.add_child(row)
		Works.badge(row,Art.icon(recipe.output.keys()[0]),40)
		var tag:Label=layout.line(row,title(order.recipe),Screen.PAPER,18,true)
		tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var reason:=Schedule.order(ui.state,order.remaining,recipe.capacity)
		var available:bool=ui.services.inventory.exchange(ui.state,{},recipe.output,false).ok
		if building.durability<=0:reason="工作站坏了，修好后继续做"
		elif not available:reason="仓库放不下，腾出空间才能继续"
		layout.line(host,reason,Screen.ICE if building.durability>0 and available else Screen.AMBER,18,true)
		Screen.line(host,"已做好 %d / %d    ·    还剩 %d 份"%[order.produced,order.produced+order.remaining,order.remaining],Screen.PAPER)
		var gauge:=ProgressBar.new()
		gauge.max_value=order.produced+order.remaining
		gauge.value=order.produced
		gauge.show_percentage=false
		gauge.custom_minimum_size.y=6
		gauge.add_theme_stylebox_override("fill",Screen.flat(Screen.ICE))
		gauge.add_theme_stylebox_override("background",Screen.flat(Ink))
		host.add_child(gauge)
		var refund:Dictionary={}
		for key:String in recipe.cost:refund[key]=int(recipe.cost[key])*int(order.remaining)
		var energy:int=int(recipe.energy)*int(order.remaining)
		var store:Dictionary=ui.state.base.energy_store
		var why:=""
		if not ui.services.building.preparation(ui.state):why="清晨或黄昏才能取消"
		elif store.energy+energy>store.capacity:why="储能空间不足，放不下退回的电"
		elif not ui.services.inventory.exchange(ui.state,{},refund,false).ok:why="仓库放不下退回的材料"
		var hint:=Screen.line(host,"取消可退 %d 电和以下材料\n%s\n%s"%[energy,layout.cost(ui,refund),why],Dim,17)
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_vertical=Control.SIZE_EXPAND_FILL
		if not why.is_empty():hint.add_theme_color_override("font_color",Screen.AMBER)
		var stop:=ui.button("取消订单",cancel_order,host)
		stop.disabled=not why.is_empty()
		layout.move_button(stop,host,false,"cancel")
	layout.move_button(ui.button("查看仓库成品",view_stock,host),host,false,"collect")
	layout.move_button(ui.button("返回设施",ui.inspect.bind(station),host),host,false,"return")

func cancel_order():
	if not is_inside_tree() or not ui.root_panel.visible:return
	var ok:bool=ui.services.production.cancel(ui.state,station)
	ui.report(ok,"订单已取消，没做的部分已退回材料和电","" if ok else ui.cancel_block_reason(station))
	ui.show_production(station)

func view_stock():
	var products:Array=[]
	for r:Dictionary in recipes.values():products.append_array(r.output.keys())
	preload("res://scripts/ui/inventory/consumer_adapters.gd").production(ui.inventory_panel,products)
