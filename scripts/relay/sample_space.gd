extends Control
## 只读示意图。由公共背包服务在副本里试放，不改玩家物品。
const Sample=preload("res://scripts/game/session/freight_sample.gd")
const LoadRules=preload("res://scripts/game/encumbrance_rules.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const Art=preload("res://scripts/relay/supplies.gd")
var dimensions:Vector2i
var occupied:Array[Rect2i]=[]
var preview:=Rect2i()

func setup(shell)->bool:
	var s:Dictionary=shell.coordinator.state
	var inv:InventoryService=shell.coordinator.services.inventory
	var bag:Dictionary=s.containers.bag
	var d:Dictionary=inv.definitions[Sample.ITEM]
	dimensions=Vector2i(bag.width,bag.height)
	for item in inv.items_in(s,"bag"):
		occupied.append(Rect2i(Vector2i(item.cell[0],item.cell[1]),inv.dimensions(item)))
	var after:float=inv.weight(s,"bag")+d.weight
	var limit:float=bag.maximum_weight
	var heavy:=limit>=0 and after>limit
	# 分别判断重量和占位，避免玩家清完一种障碍才知道还有另一种。
	var trial:=s.duplicate(true)
	if heavy:trial.containers.bag.maximum_weight=-1.
	var fits:bool=Sample.decision(trial,inv,"take").ok
	if fits:
		var placed:=Sample.specimen(trial)
		preview=Rect2i(Vector2i(placed.cell[0],placed.cell[1]),inv.dimensions(placed))
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	shell.rows.add_child(row)
	Works.badge(row,Art.icon(Sample.ITEM),66)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(info)
	Screen.line(info,"报站钟样机   ·   %d × %d 格"%d.size,Screen.PAPER,20)
	var weight:="带上后  %.1f / %.1f kg"%[after,limit] if limit>=0 else "带上后  %.1f kg"%after
	if heavy:
		weight="还得减重 %.2f kg"%(after-limit) if after-limit>=.01 else "还得减重，不足 0.01 kg"
	Screen.line(info,"%.1f kg   ·   "%d.weight+weight,Screen.AMBER if heavy else Screen.ICE,17)
	custom_minimum_size=Vector2(108,84)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	name="SampleSpace"
	row.add_child(self)
	if not fits:
		Screen.line(shell.rows,"背包里还要腾出一块 %d × %d 的空位。"%d.size,Screen.AMBER)
	elif not heavy:
		var loadout:=LoadRules.factors(after,limit,shell.arena.player.effective_config())
		if loadout.load_fraction>0:
			Screen.line(shell.rows,"移速降至 %d%%，冲刺、闪避和近战多耗 %d%% 体力。"%[
				roundi(loadout.speed_factor*100),roundi((loadout.stamina_factor-1.)*100)],Screen.AMBER,17)
	return fits and not heavy

func _draw():
	var side:=mini(22,floori(minf(size.x/dimensions.x,size.y/dimensions.y)))
	var start:=((size-Vector2(dimensions*side))*.5).floor()
	for y in dimensions.y:
		for x in dimensions.x:
			var cell:=Vector2i(x,y)
			var color:=Color("334954")
			for area in occupied:
				if area.has_point(cell):
					color=Color("84949a")
					break
			if preview.has_point(cell):color=Screen.ICE
			draw_rect(Rect2(start+Vector2(cell*side),Vector2.ONE*(side-2)),color)
