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

# Both screens use the same dry run. A free footprint does not imply enough weight.
static func assess(s:Dictionary,inv:InventoryService)->Dictionary:
	var d:Dictionary=inv.definitions[Sample.ITEM]
	var after:float=inv.weight(s,"bag")+d.weight
	var limit:float=s.containers.bag.maximum_weight
	var heavy:=limit>=0 and after>limit
	var trial:=s.duplicate(true)
	if heavy:trial.containers.bag.maximum_weight=-1.
	var area:=Rect2i()
	if Sample.decision(trial,inv,"take").ok:
		var placed:=Sample.specimen(trial)
		area=Rect2i(Vector2i(placed.cell[0],placed.cell[1]),inv.dimensions(placed))
	var shortage:=""
	if heavy:
		var kg:=ceilf((after-limit)*100.-.000001)/100.
		shortage="还得减重 %.2f kg"%kg if kg>=.01 else "还得减重，不足 0.01 kg"
	var free:int=s.containers.bag.width*s.containers.bag.height
	for item in inv.items_in(s,"bag"):
		var size:=inv.dimensions(item)
		free-=size.x*size.y
	return {"area":area,"free":free,"missing":maxi(0,d.size[0]*d.size[1]-free),"shortage":shortage,"after":after,"limit":limit,"size":d.size,
		"icon":Sample.ITEM,"title":"报站钟样机    %.1f kg"%d.weight}

func setup(shell)->bool:
	var s:Dictionary=shell.coordinator.state
	var inv:InventoryService=shell.coordinator.services.inventory
	var bag:Dictionary=s.containers.bag
	var d:Dictionary=inv.definitions[Sample.ITEM]
	dimensions=Vector2i(bag.width,bag.height)
	for item in inv.items_in(s,"bag"):
		occupied.append(Rect2i(Vector2i(item.cell[0],item.cell[1]),inv.dimensions(item)))
	var plan:=assess(s,inv)
	var free:int=plan.free
	var after:float=plan.after
	var limit:float=plan.limit
	var heavy:bool=not plan.shortage.is_empty()
	preview=plan.area
	var fits:=preview.has_area()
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
		weight=plan.shortage
	Screen.line(info,"%.1f kg   ·   "%d.weight+weight,Screen.AMBER if heavy else Screen.ICE,17)
	custom_minimum_size=Vector2(108,84)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	name="SampleSpace"
	row.add_child(self)
	if not fits:
		var advice:="空格是散的，点整理试试腾出 %d × %d 的空位。"%d.size
		if plan.missing>0:advice="还差 %d 格，先腾出 %d × %d 的空位。"%[plan.missing,d.size[0],d.size[1]]
		Screen.line(shell.rows,advice,Screen.AMBER,17)
	elif not heavy:
		var loadout:=LoadRules.factors(after,limit,shell.arena.player.effective_config())
		if loadout.load_fraction>0:
			Screen.line(shell.rows,"移速降至 %d%%，冲刺、闪避和近战多耗 %d%% 体力。"%[
				roundi(loadout.speed_factor*100),roundi((loadout.stamina_factor-1.)*100)],Screen.AMBER,17)
		else:
			var remaining:=free-preview.get_area()
			var taking:="带走就装满了" if remaining==0 else "带走剩 %d 格"%remaining
			Screen.line(shell.rows,taking+"，拓印剩 %d 格。移速都不变。"%free,Screen.ICE,17)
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
