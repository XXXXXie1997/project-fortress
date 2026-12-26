extends Control
## Presentation for the common InventoryPanel. All gestures, searches, IDs and
## transactions stay on the original component, including production and selection.
const Screen=preload("res://scripts/relay/screen.gd")
const Art=preload("res://scripts/relay/supplies.gd")
const Layout=preload("res://scripts/ui/pixel_layout.gd")
const Sample=preload("res://scripts/game/session/freight_sample.gd")
const LoadRules=preload("res://scripts/game/encumbrance_rules.gd")
const Icon=preload("res://scripts/ui/inventory/item_visual.gd")
const Paper=Screen.PAPER
const Gold=Screen.AMBER
const Ice=Screen.ICE
const Dim=Color("a9bcb9")
const Line=Color("354851")
const Ink=Color("0a161f")
const Sheet=Color("14242deF")
const Tile=Color("1c303b")
const Empty=Color("0e1c25")
const Red=Color("fa8e71")
const Slots=["护甲","背包","额外一","额外二","额外三","额外四"]
const Sources={"equipment":"已装备","bag":"背包","warehouse":"仓库"}
const Kind={"blueprint":"图纸","keepsake":"纪念物","battery":"电池","consumable":"消耗品","material":"物资","extra":"额外装备","ranged":"远程","melee":"近战","backpack":"背包","armor":"护甲","plugin":"插件"}
var p
var regular:Font
var heavy:Font
var portrait:=Control.new()
var close:Button
var selecting:=false
var last_hp:=-1.
# A hit is transient UI state. Never infer damage from equipment swaps or old HP.
var hit_left:=0.
var recent_hit:={}
var last_power:=-1.
var empty_slot:=StyleBoxEmpty.new()
var running:=false
var quick_counts:=PackedInt32Array()
var carried:=0
var burden:Dictionary={}
var packing_goal:Callable
var delivery:Dictionary={}
var gear_id:=""
var gear_goal:=""
var gear_before:Dictionary={}
var gear_slot:=""
var deposit:=Button.new()
var pending_store:Dictionary={}
var packing:Dictionary={}
var world:Node
var last_point:=Vector2.ZERO
var loose_cells:={}
var loose_size:={}
var selector_cells:={}
var selector_size:={}

# Ground and inherited items are stored as unbounded lists. Pack them into
# display rows without assigning permanent cells or changing the save.
func size_remote(location:String,dims:Dictionary)->Dictionary:
	loose_cells.clear()
	loose_size.clear()
	if location.is_empty() or dims.width!=0 or dims.height!=0:return dims
	loose_size=packed_size(location,loose_cells,4)
	return loose_size

# Filtered selection uses compact, read-only rows. Grid picks still resolve the original item ID.
func size_source(location:String,dims:Dictionary)->Dictionary:
	selector_cells.clear()
	selector_size.clear()
	if not p.selector_callback.is_valid() or location not in ["bag","warehouse"]:return dims
	selector_size=packed_size(location,selector_cells,8)
	return selector_size

func packed_size(location:String,cells:Dictionary,rows:int)->Dictionary:
	var cell:=Vector2i.ZERO
	var row_height:=0
	for entry in p.visible_items(location):
		var extent:Vector2i=p.inventory.dimensions(entry)
		if cell.x+extent.x>6:
			cell=Vector2i(0,cell.y+row_height)
			row_height=0
		cells[entry.id]=cell
		cell.x+=extent.x
		row_height=maxi(row_height,extent.y)
	return {"width":6,"height":maxi(rows,cell.y+row_height)}

func setup(panel):
	p=panel
	# Both opening and closing reset the panel, including reopen during fade-out.
	p.movement_lock_changed.connect(reset_hit)
	var root:Control=p.get_child(0)
	regular=Screen.Kit.pixel_font()
	heavy=Screen.headline()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(self)
	root.move_child(self,0)
	size=Vector2(1248,688)
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	for item in root.get_children():
		if item is Panel:item.add_theme_stylebox_override("panel",empty_slot)
		if item is Button and item not in [p.sort_bag_button]:
			close=item
	close.text="关闭   Esc"
	close.icon=null
	close.tooltip_text=""
	button(close,false)
	close.custom_minimum_size=Vector2(112,36)
	close.position=Vector2(1122,7)
	close.size=close.custom_minimum_size
	root.add_child(deposit)
	deposit.position=Vector2(740,7)
	deposit.size=Vector2(166,36)
	button(deposit,true)
	deposit.hide()
	deposit.button_down.connect(prepare_store)
	deposit.pressed.connect(store_requested)
	for b in [p.sort_bag_button,p.sort_warehouse_button]:
		b.icon=null
		b.text="整理"
		button(b,false)
		b.custom_minimum_size=Vector2(70,32)
	button(p.loot_take,true)
	for b in p.binding_row.get_children():
		slot_style(b)
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for b in p.tabs_by_source.values():
		button(b,false)
		b.custom_minimum_size=Vector2(116,36)
	p.weight_bar.add_theme_stylebox_override("background",Screen.flat(Line))
	p.tip.add_theme_stylebox_override("panel",tip_style())
	p.tip_title.add_theme_font_override("font",heavy)
	p.tip_title.add_theme_color_override("font_color",Gold)
	p.tip_text.add_theme_color_override("font_color",Paper)
	p.tip_action.add_theme_color_override("font_color",Ice)
	p.feedback.add_theme_color_override("font_color",Red)
	p.feedback.add_theme_font_size_override("font_size",16)
	p.feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	p.feedback.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	p.listing.add_theme_constant_override("separation",6)
	for scroll in p.grid_hscroll+p.grid_vscroll+[p.detail_scroll.get_v_scroll_bar()]:
		scroll.value_changed.connect(func(_v):queue_redraw())
		scroll.add_theme_stylebox_override("scroll",Screen.flat(Ink))
		for part in ["grabber","grabber_highlight","grabber_pressed"]:
			var style=Screen.flat(Color("54727a") if part=="grabber" else Ice)
			style.content_margin_left=6
			style.content_margin_right=6
			style.content_margin_top=6
			style.content_margin_bottom=6
			scroll.add_theme_stylebox_override(part,style)
	for surface in p.grid_surfaces:surface.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST

func tip_style()->StyleBoxFlat:
	var style:=Screen.flat(Color("08161afa"),Gold,16,SIDE_TOP)
	style.content_margin_top=13
	style.content_margin_bottom=12
	style.shadow_color=Color("03080c99")
	style.shadow_size=9
	return style

func button(b:Button,primary:bool):
	Screen.style_button(b,primary,true)
	b.custom_minimum_size.y=32
	b.add_theme_font_override("font",heavy)
	for part in ["normal","hover","pressed","disabled"]:
		var style=b.get_theme_stylebox(part)
		style.content_margin_left=9
		style.content_margin_right=9

func slot_style(b:Button):
	for state in ["normal","hover","disabled","pressed","focus"]:
		b.add_theme_stylebox_override(state,empty_slot)
	b.icon=null
	b.text=""

func prepare_portrait():
	if portrait.get_child_count()>0:return
	var node:=world
	if node==null:return
	var model
	if node.has_node("Compound"):model=node.get_node("Compound").stage
	elif "geometry" in node and is_instance_valid(node.geometry) and "stage" in node.geometry.scenery:
		model=node.geometry.scenery.stage
	if model==null:return
	var layout=preload("res://scripts/relay/blueprints.gd").new()
	layout.stage=model
	layout.art(portrait,"hero",false,154)
	portrait.get_child(-1).size=Vector2(154,154)

static func load_info(weight:float,limit:float,config:Dictionary)->Dictionary:
	var ratio:=LoadRules.comfort_ratio(config)
	var threshold:=limit*ratio
	var factors:=LoadRules.factors(weight,limit,config)
	var extra:=maxf(0.,weight-threshold) if limit>=0. else 0.
	var active:bool=extra>.000001 and (factors.speed_factor<1. or factors.stamina_factor>1.)
	var cue:=""
	if active:
		# 向上取整到 0.01 kg，避免减完屏幕给出的量仍然减速。
		var amount:=ceilf(extra*100.-.000001)/100.
		cue="减 %s kg 恢复"%String.num(amount,2).trim_suffix(".0")
	elif limit>0:
		cue="%s kg 内不减速"%String.num(floorf(threshold*100.+.000001)/100.,2).trim_suffix(".0")
	var speed:=roundi((1.-factors.speed_factor)*100.)
	var stamina:=roundi((factors.stamina_factor-1.)*100.)
	var effects:=""
	if active and factors.speed_factor<1.:
		effects="移速 -%d%%"%speed if speed>0 else "移速略降"
	if active and factors.stamina_factor>1.:
		if not effects.is_empty():effects+="    ·    "
		effects+="冲刺、闪避和近战"+("多耗 %d%% 体力"%stamina if stamina>0 else "略多耗体力")
	var amount_text:=String.num(weight,2).trim_suffix(".0")
	if limit>=0.:amount_text+=" / "+String.num(limit,2).trim_suffix(".0")
	return {"ratio":ratio,"active":active,"cue":cue,"effects":effects,"weight":"负重  "+amount_text+" kg"}

func show_gear(id:String,current:int,resume:Callable):
	gear_id=id
	gear_goal=id
	gear_before=p.state.player.equipment.duplicate()
	close.text="返回   Esc"
	p.movement_lock_changed.connect(end_gear.bind(resume),CONNECT_ONE_SHOT)
	gear_slot="weapon_%d"%current
	if not p.state.player.equipment[gear_slot].is_empty():
		for index in range(1,4):
			if p.state.player.equipment["weapon_%d"%index].is_empty():
				gear_slot="weapon_%d"%index
				break
	var item:Dictionary=p.state.items[id]
	var right:bool=item.container_id==p.remote_location()
	var pos:Vector2=p.item_rect(item,item.container_id,right).position-p.grid_origin(right)+p.grid_offset(right)
	p.grid_hscroll[int(right)].value=pos.x
	p.grid_vscroll[int(right)].value=pos.y
	p.refresh()

func end_gear(_locked:bool,resume:Callable):
	if p.closing:
		p.selected=""
		p.transition.finished.connect(resume.bind(gear_id),CONNECT_ONE_SHOT)
	gear_id=""
	gear_goal=""
	gear_before.clear()
	gear_slot=""
	close.text="关闭   Esc"
	queue_redraw()

func gear_hint():
	if not p.accessible_item(gear_id):return
	var item:Dictionary=p.state.items[gear_id]
	var equipped:bool=item.container_id=="equipment"
	var hint:="把%s拖到 %s 号武器槽"%[title(item),gear_slot.right(1)]
	if equipped:hint="%s已装备，返回出发页"%title(item)
	draw_texture_rect(Art.icon(item.definition_id),Rect2(356,7,34,34),false)
	label(Vector2(400,31),hint,Ice if equipped else Gold,17,true,520)

# The marker belongs to one opening of the shared bag. A new opening
# cancels the previous fade and its return to the quest list.
func show_delivery(target:String,required:int,resume:Callable,store:Callable):
	delivery={"store":store,"target":target,"required":required,"stored":-1,"carried":p.inventory.count(p.state,target,"bag")}
	close.text="返回   Esc"
	p.movement_lock_changed.connect(end_delivery.bind(resume),CONNECT_ONE_SHOT)
	for item in p.visible_items("bag"):
		if item.definition_id!=target: continue
		p.grid_hscroll[0].value=item.cell[0]*p.cell_size(false)
		p.grid_vscroll[0].value=item.cell[1]*p.cell_size(false)
		break
	refresh_delivery()

func refresh_delivery():
	if delivery.is_empty(): return
	var stored:int=p.inventory.count(p.state,delivery.target,"warehouse")
	if stored==delivery.stored: return
	delivery.stored=stored
	update_deposit()
	queue_redraw()

func update_deposit():
	var missing:int=delivery.required-delivery.stored
	deposit.visible=missing>0 and delivery.carried>=missing
	var unit:String={"medical_needle":"支","seed_catalyst":"颗","seed_material":"颗"}.get(delivery.target,"份")
	var action:="只存" if delivery.carried>missing else "存入"
	deposit.text="%s %d %s"%[action,maxi(0,missing),unit]
	deposit.tooltip_text="按任务缺口入库，优先存品质较低的物资，剩余物资留在背包里。"

func delivery_sources() -> Array:
	return p.visible_items("bag").filter(func(item):return item.definition_id==delivery.target)

func prepare_store():
	if delivery.is_empty(): return
	pending_store={"amount":delivery.required-delivery.stored,"items":delivery_sources().duplicate(true)}

func store_requested():
	var request:=pending_store
	pending_store={}
	if request.is_empty() or delivery.is_empty() or not deposit.is_visible_in_tree() or p.closing: return
	if selecting or not p.at_base or not p.external_container.is_empty() or p.remote_location()!="warehouse": return
	if not p.gesture.is_empty() or p.dialog.visible: return
	if request.items!=delivery_sources():
		p.fail_transfer("背包物资已变化，请重新核对。")
		return
	var error:String=delivery.store.call(request.amount)
	if not error.is_empty():
		p.fail_transfer(error)
		return
	p.last_feedback=""
	p.feedback.text=""
	if not p.accessible_item(p.selected):p.selected=""
	refresh_delivery()
	p.refresh()

func end_delivery(_locked:bool,resume:Callable):
	delivery.clear()
	pending_store.clear()
	deposit.hide()
	close.text="关闭   Esc"
	if p.closing: p.transition.finished.connect(resume,CONNECT_ONE_SHOT)
	queue_redraw()
	for surface in p.grid_surfaces: surface.queue_redraw()

# A field pickup may request a read-only preview for this opening only.
func show_packing_goal(assess:Callable):
	packing_goal=assess
	p.movement_lock_changed.connect(clear_packing_goal,CONNECT_ONE_SHOT)
	refresh_packing()
	queue_redraw()

func clear_packing_goal(_locked:bool):
	packing_goal=Callable()
	packing={}
	queue_redraw()
	p.grid_surfaces[0].queue_redraw()

func refresh_packing():
	if not packing_goal.is_valid():return
	packing={} if selecting or p.at_base or not p.remote_location().is_empty() else packing_goal.call(p.state,p.inventory)
	p.grid_surfaces[0].queue_redraw()

func arrange():
	if not is_instance_valid(world):
		world=p.get_parent()
		while world!=null and not ("session_context" in world):world=world.get_parent()
		if is_instance_valid(world) and is_instance_valid(world.get("player")) and world.player.has_signal("damage_taken"):
			world.player.damage_taken.connect(taken)
	var config:Dictionary=world.config if is_instance_valid(world) else {}
	burden=load_info(p.inventory.weight(p.state,"bag"),p.state.containers.bag.maximum_weight,config)
	selecting=p.selector_callback.is_valid()
	refresh_packing()
	for key in ["scrim","header","left_title","right_title","equipment_caption","detail_frame","bind_title","empty"]:
		p.reference_ui[key].hide()
	p.info.hide()
	p.weight_bar.position=Vector2(12,109)
	p.weight_bar.size=Vector2(384,4)
	p.weight_bar.add_theme_stylebox_override("fill",Screen.flat(Red if burden.active else Ice))
	p.equipment_layout.position=Vector2(12,127)
	p.loot_panel.position=Vector2(836,64)
	p.loot_take.position=Vector2(266,12)
	p.loot_take.size=Vector2(128,34)
	p.sort_warehouse_button.position=Vector2(324,12)
	p.sort_warehouse_button.size=Vector2(70,34)
	p.sort_warehouse_button.visible=p.at_base and p.remote_location()=="warehouse" and p.external_container.is_empty()
	p.sort_bag_button.position=Vector2(746,76)
	p.sort_bag_button.size=Vector2(70,34)
	p.tabs.position=Vector2(432,75)
	for key in p.tabs_by_source:
		var b:Button=p.tabs_by_source[key]
		b.add_theme_stylebox_override("normal",Screen.flat(Color("27444a") if key==p.source else Tile,Gold if key==p.source else Line,8,SIDE_BOTTOM))
		b.add_theme_color_override("font_color",Gold if key==p.source else Paper)
	p.binding_row.position=Vector2(12,609)
	for b in p.binding_row.get_children():
		b.text=""
		b.icon=null
		b.custom_minimum_size=Vector2(60,56)
	p.feedback.position=Vector2(262,1)
	p.feedback.size=Vector2(464 if deposit.visible else 848,47)
	p.detail_scroll.position=Vector2(12,350 if selecting else 430)
	p.detail_scroll.size=Vector2(384,304 if selecting else 130)
	for child in p.listing.get_children():
		if child.has_meta("pack_ready"):continue
		child.set_meta("pack_ready",true)
		if child is Label:
			child.add_theme_color_override("font_color",Paper)
			child.add_theme_font_size_override("font_size",16)
			child.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if child is Button:button(child,child.text!="清除选择")
	portrait.visible=selecting or not p.detail_scroll.visible
	portrait.position=Vector2(124,118) if selecting else Vector2(8,412)
	if portrait.visible:prepare_portrait()
	queue_redraw()

func arrange_equipment():
	if not gear_goal.is_empty():
		# 玩家可以改拿另一把，提示和返回时的手持对象都跟随实际装备结果。
		var equipped:Dictionary=p.state.player.equipment
		if not equipped.values().has(gear_id):gear_id=gear_goal
		for index in range(1,4):
			var key:="weapon_%d"%index
			var id:String=equipped[key]
			if id!=gear_before[key] and p.state.items.get(id,{}).get("durability",0)>0:gear_id=id
			gear_before[key]=id
	for slot in p.slot_buttons:
		var b:Button=p.slot_buttons[slot]
		slot_style(b)
		for i in 4:
			var card=b.get_node_or_null("Module"+str(i))
			if card==null:continue
			card.add_theme_stylebox_override("panel",Screen.flat(Empty))
			card.modulate=Color.WHITE
			var installed:String=p.state.items.get(p.state.player.equipment[slot],{}).get("plugins",{}).get(["scope","muzzle","capacitor","tactical"][i],"")
			var texture:TextureRect=card.get_node("Icon")
			texture.modulate=Color.WHITE
			if not p.state.items.has(installed):
				texture.size=Vector2(40,40)
				texture.position=Vector2(2,12)
				texture.texture=Art.icon(["slot_scope","slot_muzzle","slot_capacitor","slot_tactical"][i])

func details(item:Dictionary,tooltip:=false)->String:
	var d:Dictionary=p.inventory.definitions[item.definition_id]
	var dims:Vector2i=p.inventory.dimensions(item)
	var text:="%s   %d×%d 格"%[Kind.get(d.category,"物资"),dims.x,dims.y]
	if item.quantity>1:
		text+="    品质 %s\n%.2f kg × %d    共 %.2f kg"%[item.quality,d.weight,item.quantity,d.weight*item.quantity]
	else:
		text+="   %.1f kg"%d.weight
		if item.definition_id==Sample.ITEM:
			if item.container_id=="warehouse":
				text+="\n仓库门前展出中" if Sample.displayed(p.state) else "\n修好仓库后展出"
			else:
				text+="\n双击入库展出" if item.container_id=="bag" and p.remote_location()=="warehouse" and not selecting else "\n存入仓库自动陈列"
		text+=("\n品质 %s" if tooltip else "    品质 %s")%item.quality
	if item.capacity>0. or d.get("durability",0)>0:
		text+="\n"
		if item.capacity>0.:text+=("电量" if item.get("is_battery",false) else "电容")+" %d / %d    "%[item.energy,item.capacity]
		if d.get("durability",0)>0:text+="耐久 %d"%item.durability
	if d.category=="ranged" and not selecting:
		text+="\n"+preload("res://scripts/relay/work_quote.gd").performance(item)
	if d.has("benefit"):
		text+="\n"+d.benefit
		if d.has("on_return") and not p.state.base.get("technology",{}).has(d.on_return):
			text+="\n带回基地就能制作"
		elif d.get("throwable",false):text+="\n放进快捷栏，按对应键投掷"
	if not selecting:
		match item.definition_id:
			"drive":text+="\n黄昏装到炮塔，提速一晚"
			"rattle":text+="\n放进快捷栏，按对应键投掷"
			"lance_plan","arc_plan","pulse_plan":text+="\n带到装备工坊研究"
	if selecting:text+="\n"+Sources.get(item.container_id,"")+"    #"+str(item.id).trim_prefix("item_")
	return text

func title(item:Dictionary)->String:
	return p.inventory.definitions[item.definition_id].get("display_name",p.display_name(item.id))

func reset_hit(_locked:=false):
	if recent_hit.is_empty():return
	hit_left=0.
	recent_hit.clear()
	queue_redraw()

func taken(hp:float,armor:float,source:String,direction:Vector2):
	if not is_visible_in_tree() or p.at_base or p.closing or not p.state.get("expedition",{}).get("active",false):return
	var side:=preload("res://scripts/world/exploration/last_hit.gd").bearing(source,direction)
	var title:="遭到攻击"
	if source=="self_blast":title="被自己炸到"
	elif side>=0:
		title=preload("res://scripts/relay/recovery_bags.gd").Directions[side]+("来弹" if source=="round" else "近身攻击")
	recent_hit={"side":side,"title":title,"hp":hp,"armor":armor,"region":p.state.expedition.map_id}
	hit_left=1.8
	queue_redraw()

func _process(dt):
	if not is_visible_in_tree() or p.state.is_empty() or p.closing:return
	if hit_left>0.:
		hit_left=maxf(0.,hit_left-dt)
		if hit_left<=0. or p.at_base or recent_hit.region!=p.state.expedition.get("map_id",""):reset_hit()
	refresh_delivery()
	var hp:float=p.state.player.get("vitals",{}).get("hp",-1.)
	var charge:=0.
	var amounts:={}
	var ids:=[]
	for item in p.inventory.items_in(p.state,"bag"):
		if item.get("is_battery",false):charge+=item.energy
		amounts[item.definition_id]=amounts.get(item.definition_id,0)+item.quantity
		ids.append(item.id)
	var counts:=PackedInt32Array()
	for key in p.state.player.quick:counts.append(amounts.get(key,0))
	if not delivery.is_empty() and delivery.carried!=amounts.get(delivery.target,0):
		delivery.carried=amounts.get(delivery.target,0)
		update_deposit()
		queue_redraw()
	var signature:=hash([ids,amounts])
	# Items can be consumed and replenished without a grid action.
	if signature!=carried and p.gesture.is_empty() and not p.closing:
		if carried!=0 and not selecting:
			if not p.accessible_item(p.selected):p.selected=""
			p.refresh()
		carried=signature
	if hp!=last_hp or last_power!=charge or quick_counts!=counts or running!=(not p.gesture.is_empty()) or (running and last_point!=p.drag_pointer):
		last_point=p.drag_pointer
		quick_counts=counts
		running=not p.gesture.is_empty()
		last_hp=hp
		last_power=charge
		queue_redraw()

func label(at:Vector2,txt:String,tint:=Paper,px:=16,bold:=false,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(heavy if bold else regular,at,txt,align,width,Layout.readable_size(self,px),tint)

func sheet(x:float,w:float,h:float,edge:Color):
	draw_rect(Rect2(x,62,w,h),Sheet)
	draw_rect(Rect2(x,62,w,2),Line)
	draw_rect(Rect2(x,62,62,3),edge)

func _draw():
	if not is_instance_valid(p) or p.state.is_empty():return
	draw_rect(Rect2(-16,-16,1280,720),Ink if p.at_base else Color("06111c69"))
	draw_rect(Rect2(0,0,1248,49),Color("12202bf2"))
	if hit_left>0.:draw_hit()
	else:draw_heading()
	sheet(0,406,617,Gold)
	sheet(418,411,617,Ice)
	if selecting:draw_selection()
	else:draw_kit()
	if p.loot_panel.visible:draw_remote()
	elif not p.at_base and not selecting:
		if not packing.is_empty():draw_packing()
		var area:=Rect2(862,610,367,59)
		draw_rect(area,Color("0a161fea"))
		draw_rect(Rect2(862,610,3,59),Red)
		label(Vector2(882,646),"野外时间仍在流逝",Paper,17,true)
	if not selecting:
		label(Vector2(433,100),"背包",Paper,20,true)
		var bag:Dictionary=p.state.containers.bag
		label(Vector2(498,100),"%d × %d"%[bag.width,bag.height],Dim,16)
		grid_footer(false,bag)
	if p.loot_panel.visible and p.accessible_location(p.remote_location()):grid_footer(true,p.state.containers[p.remote_location()] if loose_size.is_empty() else loose_size)

func draw_heading():
	draw_rect(Rect2(0,0,4,49),Gold)
	draw_texture_rect(Art.icon("backpack_small"),Rect2(17,5,38,38),false)
	var heading:="选择物品" if selecting else ("基地整备" if p.at_base else ("搜刮物资" if p.box_id!="" else "随身装备"))
	label(Vector2(66,33),heading,Paper,24,true)
	if not p.feedback.visible:
		label(Vector2(243,31),"第 %d 天"%p.state.day,Dim)
		if not delivery.is_empty():
			var title:=preload("res://scripts/content/catalog.gd").item_name(delivery.target)
			var missing:int=delivery.required-delivery.stored
			var hint:="%s已存够，返回查看任务"%title
			if missing>0:
				hint="%s　·　双击物品整组入库"%title if delivery.carried>=missing else "%s还缺 %d 份"%[title,missing-delivery.carried]
			draw_texture_rect(Art.icon(delivery.target),Rect2(356,7,34,34),false)
			label(Vector2(400,31),hint,Gold if missing>0 else Ice,17,true,332)
		elif not gear_id.is_empty():
			gear_hint()
		elif not selecting and burden.get("active",false):
			label(Vector2(360,31),burden.effects,Gold,17,true,554,HORIZONTAL_ALIGNMENT_CENTER)
		if last_hp>=0.:label(Vector2(755,31),"生命  %d / %d"%[ceili(last_hp),p.state.player.vitals.max_hp],Red if last_hp<30 else Paper,17,true,338.,HORIZONTAL_ALIGNMENT_RIGHT)

func loss_text(value:float)->String:
	if value<.01:return "<0.01"
	return "-"+("%.2f"%value).trim_suffix("0").trim_suffix("0").trim_suffix(".")

func draw_hit():
	# Only the non-interactive strip changes. Keep transfer errors, focus and close in place.
	var ink:=Red if recent_hit.hp>0. else Ice
	draw_rect(Rect2(0,0,250,49),Color("59251e") if recent_hit.hp>0. else Color("15424a"))
	draw_rect(Rect2(0,0,5,49),ink)
	var side:int=recent_hit.side
	if side>=0:
		var center:=Vector2(36,24)
		draw_circle(center,19,Ink)
		draw_circle(center,4,Paper)
		for i in 8:
			var v:=Vector2.from_angle(i*PI/4.)
			if i==side:
				var tip:=center+v*19.
				var tail:=center+v*8.
				var width:=v.orthogonal()*7.
				draw_colored_polygon(PackedVector2Array([tip,tail-width,tail+width]),ink)
			else:draw_line(center+v*13.,center+v*16.,Dim,2.)
	else:
		label(Vector2(25,35),"!",ink,30,true)
	label(Vector2(68,33),recent_hit.title,Paper,23,true,178)
	if p.feedback.visible:return
	var x:=422
	for key in ["hp","armor"]:
		var loss:float=recent_hit[key]
		if loss<=0.:continue
		var icon:=preload("res://scripts/relay/signals.gd").icon("armor") if key=="armor" else preload("res://scripts/relay/insignia.gd").icon("vitality")
		draw_texture_rect(icon,Rect2(x,6,36,36),false)
		label(Vector2(x+42,33),loss_text(loss),Red if key=="hp" else Ice,22,true)
		x+=158
	label(Vector2(755,31),"生命  %d / %d"%[ceili(p.state.player.vitals.hp),p.state.player.vitals.max_hp],ink,17,true,338.,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_packing():
	var fits:bool=packing.area.has_area()
	var light:bool=packing.shortage.is_empty()
	draw_rect(Rect2(862,390,367,204),Sheet)
	draw_rect(Rect2(862,390,3,204),Ice if fits and light else Gold)
	draw_texture_rect(Art.icon(packing.icon),Rect2(878,402,52,52),false)
	label(Vector2(944,436),packing.title,Paper,19,true)
	var space:String=("%d × %d 空位已标出" if fits else "还要腾出 %d × %d 连续空位")%packing.size
	label(Vector2(882,483),space,Ice if fits else Gold,17,true)
	label(Vector2(882,523),"负重足够" if light else packing.shortage,Ice if light else Gold,17,true)
	var hint:="关背包后，靠近报站钟按 F" if fits else "试试拖动物品或点整理"
	if not light:hint="穿上装备或消耗物资能减重"
	if packing.missing>0:hint="还差 %d 格，先装备或用掉物品"%packing.missing
	label(Vector2(882,568),hint,Dim,16)

func grid_footer(right:bool,c:Dictionary):
	var x:=848 if right else 432
	var scroll:ScrollBar=p.grid_hscroll[int(right)]
	if scroll.visible:
		label(Vector2(x,675),"第 %d – %d 列    /    %d"%[int(scroll.value/64)+1,ceili((scroll.value+scroll.page)/64.),c.width],Dim,14)
	if c.height<=0 or c.width<=0:return
	var count:=0
	for entry in p.displayed_items(p.remote_location() if right else "bag"):
		var dim:Vector2i=p.inventory.dimensions(entry)
		count+=dim.x*dim.y
	var y:=minf(512.,float(c.height)*64.)+128
	if y<470 and not scroll.visible:
		draw_rect(Rect2(x,y+17,384,1),Line)
		label(Vector2(x,y+46),"占用    %d / %d 格"%[count,c.width*c.height],Dim)
		if not right:label(Vector2(x+158,y+46),"随身电量    %d"%int(last_power),Ice,16,true,225.,HORIZONTAL_ALIGNMENT_RIGHT)
	elif not right:
		label(Vector2(x+158,675),"随身电量    %d"%int(last_power),Ice,16,true,225.,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_selection():
	label(Vector2(16,101),"当前来源",Dim)
	label(Vector2(190,101),Sources[p.source],Gold,19,true,200.,HORIZONTAL_ALIGNMENT_RIGHT)
	label(Vector2(20,306),"可选物品   %d 件"%p.entries().size(),Paper,19,true,365.,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(12,330,380,1),Line)
	if p.entries().is_empty():
		label(Vector2(441,161),"此处没有符合条件的物品",Dim)
	if p.at_base and p.accessible_item(p.selected):
		sheet(840,408,617,Gold)
		var item:Dictionary=p.state.items[p.selected]
		label(Vector2(860,100),"所选物品",Paper,20,true)
		draw_rect(Rect2(856,128,376,109),Ink)
		draw_texture_rect(Art.icon(item.definition_id),Rect2(872,161,40,40),false)
		label(Vector2(936,178),title(item),Gold,20,true)
		label(Vector2(936,212),Sources[item.container_id]+"    #"+str(item.id).trim_prefix("item_"),Dim)

func draw_remote():
	var box:bool=p.box_id!=""
	var caption:="战利品" if box else ("可领取" if p.external_container!="" else "仓库")
	if p.external_container=="ground":caption="地面箱"
	if p.external_container.begins_with("relics_"):caption="遗物"
	if p.box_id.begins_with("death_"):caption="遗物袋"
	var count:int=p.displayed_items(p.remote_location()).size()
	var h:float=p.grid_surfaces[1].size.y
	sheet(840,408,617 if not box else minf(617.,h+133),Gold if box else Ice)
	label(Vector2(850,100),caption,Paper,20,true)
	var status:=("%d 组" if not p.external_container.is_empty() else "%d 件")%count
	if box:status="已取空" if not count else "已查 %d / %d"%[p.visible_items(p.remote_location()).size(),count]
	label(Vector2(937,100),status,Gold if box else Dim)
	if p.external_container.begins_with("relics_"):
		label(Vector2(1006,100),"第 %s 任"%p.external_container.trim_prefix("relics_"),Ice,16,true)
	elif count==0 and not box:
		label(Vector2(995,99),"暂无物品",Dim,14)

func draw_kit():
	label(Vector2(13,99),"装备",Paper,20,true)
	if not burden.is_empty():
		var cue:String=burden.cue if packing.is_empty() else ("移速受限" if burden.active else "移速正常")
		label(Vector2(76,98),cue,Gold if burden.active else Dim,16,false,157.)
		if p.state.containers.bag.maximum_weight>0:
			var tick:=roundf(12.+384.*burden.ratio)
			draw_rect(Rect2(tick-1,105,3,12),Gold)
	label(Vector2(218,98),burden.get("weight",p.info.text),Red if burden.get("active",false) else Dim,16,false,176.,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 6:
		label(Vector2(12+64*i,349),Slots[i] if i<2 else "扩展",Dim,14,false,60.,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(12,419,382,1),Line)
	if not p.detail_scroll.visible:
		label(Vector2(163,467),"幸存者",Paper,19,true)
		var state:Dictionary=p.state
		var armor:Dictionary=state.items.get(state.player.equipment.armor,{})
		label(Vector2(163,504),"护甲耐久    "+("—" if armor.is_empty() else str(ceili(armor.durability))),Dim)
		var supply:Dictionary=p.state.items.get(p.battery_id,{})
		if supply.is_empty():
			label(Vector2(163,539),"已装备    %d 件"%p.inventory.items_in(p.state,"equipment").size(),Dim)
		else:label(Vector2(163,539),"供电电池    %d"%int(supply.energy),Ice,16,true)
	label(Vector2(12,598),"快捷栏",Paper,17,true)
	for i in 6:
		var at:=Vector2(12+i*64,609)
		var id:String=p.state.player.quick[i]
		var count:int=quick_counts[i] if quick_counts.size()==6 else p.inventory.quick_count(p.state,i)
		var tile:=Rect2(at,Vector2(60,56))
		draw_rect(tile,Empty)
		var pointer:Vector2=get_global_transform_with_canvas().affine_inverse()*p.drag_pointer
		if not p.gesture.is_empty() and tile.has_point(pointer):draw_rect(tile,Gold,false,2.)
		label(at+Vector2(4,18),str(i+1),Dim if id.is_empty() else Gold,14,true)
		if not id.is_empty():
			draw_texture_rect(Art.icon(id),Rect2(at+Vector2(10,8),Vector2(40,40)),false,Color.WHITE if count else Color("667078"))
			label(at+Vector2(21,51),str(count),Paper if count else Red,14,true,34.,HORIZONTAL_ALIGNMENT_RIGHT)

func slot(canvas:Control,key:String,item:Dictionary):
	var rect:=Rect2(Vector2.ZERO,canvas.size)
	var b:Button=canvas.get_parent()
	var slot_id:String=item.get("id","")
	var match_id:bool=slot_id!="" and p.selected==slot_id
	if not gear_id.is_empty():
		match_id=slot_id==gear_id if p.state.items.get(gear_id,{}).get("container_id")=="equipment" else key==gear_slot
	var highlight:bool=b.is_hovered() or b.has_focus()
	canvas.draw_rect(rect,Tile if not item.is_empty() or highlight else Empty)
	canvas.draw_rect(rect,Gold if match_id else (Ice if highlight else Line),false,2 if match_id else 1)
	var center:=canvas.size*.5
	if key.begins_with("weapon_"):
		canvas.draw_string(heavy,Vector2(11,25),"0"+key.right(1),HORIZONTAL_ALIGNMENT_LEFT,35,Layout.readable_size(canvas,15),Dim)
		if item.is_empty():
			canvas.draw_string(regular,Vector2(53,39),"空槽",HORIZONTAL_ALIGNMENT_CENTER,86,Layout.readable_size(canvas,16),Dim)
		else:
			var d:Dictionary=p.inventory.definitions[item.definition_id]
			var stats:="耐久" if not item.capacity else "电容"
			canvas.draw_string(regular,Vector2(124,24),stats,HORIZONTAL_ALIGNMENT_RIGHT,56,Layout.readable_size(canvas,14),Dim)
			canvas.draw_string(heavy,Vector2(124,50),str(int(item.energy if item.capacity else item.durability)),HORIZONTAL_ALIGNMENT_RIGHT,56,Layout.readable_size(canvas,16),Ice if item.capacity else Paper)
			canvas.draw_rect(Rect2(1,60,190*clampf(item.durability/maxf(d.get("durability",1.),1.),0.,1.),3),Gold)
	elif item.is_empty():
		canvas.draw_rect(Rect2(center-Vector2(6,1),Vector2(12,2)),Line)
		canvas.draw_rect(Rect2(center-Vector2(1,6),Vector2(2,12)),Line)
	if not item.is_empty():Icon.draw_icon(canvas,Art.icon(item.definition_id),center,item.rotated)

func background(canvas:Control,area:Rect2):
	if not packing.is_empty() and canvas==p.grid_surfaces[0]:
		var cell:=Vector2i((area.position-p.grid_origin(false)+p.grid_offset(false))/p.cell_size(false))
		if packing.area.has_point(cell):
			canvas.draw_rect(area.grow(-1),Color("194248"))
			canvas.draw_rect(area.grow(-2),Ice,false,2.)
			return
	canvas.draw_rect(area.grow(-1),Empty)
	canvas.draw_rect(area.grow(-1),Color("293c44"),false,1.)

func draw_item(canvas:Control,area:Rect2,item:Dictionary):
	var focused:bool=p.selected==item.id or gear_id==item.id
	var highlight:bool=p.hover_id==item.id
	var colors:=Color("35352e") if focused else (Color("2b4550") if highlight else Tile)
	var outline:=Gold if focused else (Ice if highlight else Color("3e545b"))
	if not delivery.is_empty() and item.definition_id==delivery.target:
		if item.container_id=="bag" and delivery.stored<delivery.required:
			highlight=true
			outline=Gold
		elif item.container_id=="warehouse":
			highlight=true
			outline=Ice
	canvas.draw_rect(area.grow(-1),colors)
	canvas.draw_rect(area.grow(-1),outline,false,2. if focused or highlight else 1.)
	var stack:bool=item.quantity>1
	var level:bool=item.capacity>0.
	var offset:=Vector2.UP*7 if (stack or level) and area.size.x<100. and area.size.y<85. else Vector2.ZERO
	var center:=area.get_center()+offset
	Icon.draw_icon(canvas,Art.icon(item.definition_id),center,item.rotated)
	var font_size:=Layout.readable_size(canvas,14)
	if area.size.y>=104. or area.size.x>=170.:
		var pos:=area.position+Vector2(5,4+font_size)
		var width:=area.size.x-10.
		if area.size.y<104:
			width=(width-40)*.5
			if heavy.get_string_size(title(item),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:width=0
		var name_text:=title(item)
		if heavy.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=width:
			canvas.draw_string(heavy,pos,name_text,HORIZONTAL_ALIGNMENT_LEFT,width,font_size,Paper)
	if stack or level:
		var amount:="×%d"%item.quantity if stack else str(int(item.energy))
		var w:=heavy.get_string_size(amount,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+6
		canvas.draw_rect(Rect2(area.end-Vector2(w+3,font_size+6),Vector2(w,font_size+4)),Ink)
		canvas.draw_string(heavy,area.end-Vector2(w+5,6),amount,HORIZONTAL_ALIGNMENT_RIGHT,w,font_size,Ice if level else Paper)
	if level:canvas.draw_rect(Rect2(area.position.x+3,area.end.y-4,(area.size.x-6)*item.energy/maxf(1.,item.capacity),2),Ice)
