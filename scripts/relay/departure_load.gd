extends RefCounted
## 复用出发时的真实背包。剩余格数不代表可以放下某件特定形状的物品。
const LoadRules = preload("res://scripts/game/encumbrance_rules.gd")
const Art = preload("res://scripts/relay/supplies.gd")
const Works = preload("res://scripts/relay/works.gd")
const Screen = preload("res://scripts/relay/screen.gd")

static func region_row(parent:VBoxContainer,title:String,goals:String,lead:String)->HBoxContainer:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	row.custom_minimum_size.y=62
	row.add_theme_constant_override("separation",6)
	var info:=PanelContainer.new()
	row.add_child(info)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_stylebox_override("panel",Screen.flat(Color("152733"),Screen.ICE if goals.is_empty() else Screen.AMBER,12))
	var lines:=VBoxContainer.new()
	info.add_child(lines)
	lines.alignment=BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation",0)
	var heading:=HBoxContainer.new()
	lines.add_child(heading)
	heading.add_theme_constant_override("separation",10)
	Screen.line(heading,title,Screen.PAPER,19).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not lead.is_empty():
		Works.badge(heading,Works.icon("receipt"),24)
		Screen.line(heading,lead,Screen.ICE,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not goals.is_empty():
		Screen.line(lines,goals,Screen.AMBER,17).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return row

static func supplies(shell, pending:Array, night:bool):
	var bar:=HBoxContainer.new()
	bar.name="PendingSupplies"
	bar.add_theme_constant_override("separation",8)
	shell.rows.add_child(bar)
	if pending.size()>1:
		Screen.line(bar,"待入库",Screen.AMBER,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var page:int=shell.rows.get_child(0).get_instance_id()
	for job in pending:
		var title:=preload("res://scripts/content/catalog.gd").item_name(job.target)
		var amount:="× %d"%job.deposit
		var caption:=title+" "+amount if pending.size()<=3 else amount
		if pending.size()==1: caption="打开背包　·　交任务前先存入"+caption
		var pick:Button=shell.button(caption,shell.prepare_supplies.bind(job,night,page))
		pick.reparent(bar,false)
		pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pick.set_meta("supply",job.target)
		pick.icon=Art.icon(job.target)
		pick.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		pick.add_theme_constant_override("icon_max_width",32)
		pick.add_theme_constant_override("h_separation",8)
		pick.tooltip_text="打开背包，存入%s %s"%[title,amount]
		pick.accessibility_name=pick.tooltip_text

static func measure(state:Dictionary, inv:InventoryService, config:Dictionary) -> Dictionary:
	var bag:Dictionary = state.containers.bag
	var slots:int = bag.width*bag.height
	for item in inv.items_in(state,"bag"):
		var size := inv.dimensions(item)
		slots -= size.x*size.y
	var weight := inv.weight(state,"bag")
	var remaining:float = bag.maximum_weight-weight
	var factors := LoadRules.factors(weight,bag.maximum_weight,config)
	var limited:bool = bag.maximum_weight>=0
	var weight_text := "不限重"
	if limited:
		if remaining<=0.00001: weight_text="已满载"
		elif remaining<0.01: weight_text="余不足 0.01 kg"
		else: weight_text="余 %s kg"%String.num(remaining,2).trim_suffix(".0")
	var space := "空 %d 格"%slots if slots>0 else "没有空格"
	return {"space":space+"   ·   "+weight_text, "full":slots<=0 or (limited and remaining<=0.00001),
		"speed":roundi(100*(1.-factors.speed_factor)),"stamina":roundi(100*(factors.stamina_factor-1.))}

static func bag_row(parent:Control,arena:Node2D):
	var info:=measure(arena.state,arena.inventory,arena.config)
	var bar:=HBoxContainer.new()
	bar.name="DepartureLoad"
	bar.add_theme_constant_override("separation",9)
	parent.add_child(bar)
	var equipped:Dictionary=arena.state.items.get(arena.state.player.equipment.get("backpack",""),{})
	if not equipped.is_empty(): Works.badge(bar,Art.icon(equipped.definition_id),32)
	else: Screen.line(bar,"没带背包",Screen.AMBER,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var color:=Screen.AMBER if info.full or info.speed>0 else Screen.ICE
	Screen.line(bar,info.space,color,18).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if info.speed>0:
		var cost:=Screen.line(bar,"移速 -%d%%"%info.speed,Screen.AMBER,17)
		cost.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		cost.mouse_filter=Control.MOUSE_FILTER_STOP
		cost.tooltip_text="负重让你走得更慢，冲刺、闪避和近战多耗 %d%% 体力。"%info.stamina

static func amount(value:float) -> String:
	return String.num(value,2).trim_suffix(".0")

static func deficit(arena:Node, item:Dictionary) -> float:
	var spec:Dictionary=arena.weapons.get(item.definition_id,{})
	if spec.get("kind")!="ranged": return 0.
	return maxf(0.,spec.energy_cost-item.energy)

static func preparation(arena:Node, energy:float) -> Dictionary:
	var state:Dictionary=arena.state
	var current:Dictionary=arena.player.item()
	var reason:="没拿武器"
	if not current.is_empty():
		reason="武器已损坏"
		if current.durability>0:
			var missing:=deficit(arena,current)
			if missing<=0: return {}
			reason="电量不够开一枪"
			if energy>=missing: return {"tip":reason+"，取消出发后按 R 充电。"}
	for offset in [1,-1]:
		var slot:=posmod(arena.player.slot-1+offset,3)+1
		var other:Dictionary=state.items.get(state.player.equipment["weapon_%d"%slot],{})
		if other.get("durability",0)>0 and deficit(arena,other)<=0:
			return {"tip":"%s，取消出发后按 %s 换成%s。"%[reason,OS.get_keycode_string(InputBindings.KEYS.weapon_next if offset==1 else InputBindings.KEYS.weapon_previous),preload("res://scripts/content/catalog.gd").item_name(other.definition_id)]}
	var low:bool=current.get("durability",0)>0
	if low and arena.station_active() and state.base.energy_store.energy>0:
		return {"tip":reason+"，取消出发后到仓库旁自动充电。"}
	var spare:=stored_weapon(arena,reason,low)
	if not spare.is_empty(): return spare
	if low:
		if not arena.station_active(): return {"tip":reason+"，按 B 修好仓库才能自动充电。"}
		return {"tip":reason+"，基地也没电了，无法自动充电。"}
	return {"tip":reason+"，没找到能换上的武器。"}

static func stored_weapon(arena:Node, reason:String, require_ready:bool) -> Dictionary:
	var state:Dictionary=arena.state
	var locations:={"bag":"背包","warehouse":"仓库"}
	var boxes:Array=state.containers.keys().filter(func(k):return k.begins_with("relics_"))
	boxes.sort_custom(func(a,b):return int(a.trim_prefix("relics_"))>int(b.trim_prefix("relics_")))
	for box:String in boxes: locations[box]="第 %s 任遗物箱"%box.trim_prefix("relics_")
	locations["ground"]="基地地面箱"
	var available:={}
	for item:Dictionary in state.items.values():
		var id:String=item.container_id
		if not locations.has(id) or arena.inventory.definitions[item.definition_id].category not in ["ranged","melee"] or item.durability<=0: continue
		var ready:=deficit(arena,item)<=0
		if not ready and require_ready: continue
		if not available.has(id) or ready:
			available[id]={"item":item,"ready":ready}
	var best:={}
	for id:String in locations:
		if not available.has(id): continue
		if best.is_empty() or available[id].ready:
			var title:=preload("res://scripts/content/catalog.gd").item_name(available[id].item.definition_id)
			best={"tip":"%s　·　打开%s，装备%s%s"%[reason,locations[id],title,"" if available[id].ready else "（需充电）"],"location":id}
			if available[id].ready: break
	return best

static func equipment(parent:Control,arena:Node2D,weapon:Dictionary,gear:String,energy:float):
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",10)
	parent.add_child(bar)
	if not weapon.is_empty(): Works.badge(bar,Art.icon(weapon.definition_id),40)
	Screen.line(bar,gear,Screen.PAPER,18).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Works.badge(bar,Art.icon("battery_basic"),32)
	var cells:=Screen.line(bar,amount(energy),Screen.ICE,18)
	cells.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cells.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cells.mouse_filter=Control.MOUSE_FILTER_STOP
	cells.tooltip_text="背包里所有电池的剩余电量"
	bag_row(bar,arena)
