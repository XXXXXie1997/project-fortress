extends RefCounted
## 复用出发时的真实背包。剩余格数不代表可以放下某件特定形状的物品。
const LoadRules = preload("res://scripts/game/encumbrance_rules.gd")
const Art = preload("res://scripts/relay/supplies.gd")
const Works = preload("res://scripts/relay/works.gd")
const Screen = preload("res://scripts/relay/screen.gd")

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

static func equipment(parent:Control,arena:Node2D,weapon:Dictionary,gear:String,energy:float):
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",10)
	parent.add_child(bar)
	if not weapon.is_empty(): Works.badge(bar,Art.icon(weapon.definition_id),40)
	Screen.line(bar,gear,Screen.PAPER,18).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Works.badge(bar,Art.icon("battery_basic"),32)
	var cells:=Screen.line(bar,"%.0f"%energy,Screen.ICE,18)
	cells.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cells.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cells.mouse_filter=Control.MOUSE_FILTER_STOP
	cells.tooltip_text="背包里所有电池的剩余电量"
	bag_row(bar,arena)
