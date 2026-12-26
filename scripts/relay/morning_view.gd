extends RefCounted
const Report = preload("res://scripts/base/morning_report.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")
const Map = preload("res://scripts/relay/compound_map.gd")
const Dusk = preload("res://scripts/relay/dusk.gd")
const Maintenance = preload("res://scripts/relay/maintenance.gd")
const Modes := {"manual":"亲自守夜","rest":"自动休息","explore":"夜间探索"}

static func metric(host:Control, icon:String, caption:String, tone:=Screen.PAPER) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	host.add_child(row)
	Works.badge(row,Works.icon(icon),32)
	Screen.line(row,caption,tone,18).vertical_alignment = VERTICAL_ALIGNMENT_CENTER

# The defense snapshot is taken after payment. Later base activity must
# never change the figures shown for this particular night.
static func energy_rows(report:Dictionary) -> Array:
	var fee:float = report.get("bulletin",{}).get("fee",0)
	var rows := [["黄昏储电",report.before+fee]]
	if fee>0: rows.append(["收录",-fee])
	var delta:float = report.after-report.before+report.automatic
	if report.mode=="manual":
		rows.append(["亲自守夜",delta])
	elif not is_zero_approx(delta):
		rows.append(["其他变动",delta])
	if report.mode!="manual" or report.converted:
		rows.append(["自动防守",-report.automatic])
	if report.has("morning_energy"):
		rows.append(["发电存入",report.morning_energy-report.after])
		rows.append(["清晨储电",report.morning_energy])
	else:
		rows.append(["发电前",report.after])
	return rows

static func power_strip(host:Control, report:Dictionary) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",4)
	host.add_child(bar)
	var rows := energy_rows(report)
	for i in rows.size():
		var balance := i==0 or i==rows.size()-1
		var value:float = rows[i][1]
		var color := Screen.PAPER if balance else (Screen.AMBER if value<0 else Screen.ICE)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",Screen.flat(Color("1a303b") if balance else Color("132731")))
		bar.add_child(card)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation",0)
		card.add_child(stack)
		Screen.line(stack,rows[i][0],Color("adc3bf"),16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var prefix := "+" if not balance and value>0 else ""
		var number := "0" if is_zero_approx(value) else prefix+Dusk.precise(value)
		Screen.line(stack,number,color,21).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# 准备区报价取自当前基地。战报中的耐久和电量保留结算时的数值。
static func repair_note(state:Dictionary, services:Dictionary, quote:Dictionary) -> String:
	var inv:InventoryService=services.inventory
	var count:int=quote.damaged.size()
	if count==0:return "设施完好"
	if quote.price.size()!=1 or not quote.price.has("scrap"):return "待修 %d 处　去建设页查看用料"%count
	var need:int=quote.price.scrap
	var stock:=inv.count(state,"scrap","warehouse")
	var text:="修好 %d 处要 %d 废料　仓库 %d"%[count,need,stock]
	if stock>=need:return text+"　修完剩 %d"%(stock-need)
	var bag:=inv.count(state,"scrap","bag")
	if stock+bag>=need:
		if not can_store_bag(state,services):return text+"　先腾出仓库空间"
		return text+"　背包有 %d，先存入仓库"%bag
	var option:=Maintenance.power_option(state,quote)
	if not option.is_empty():
		var price:int=option.bill.price.scrap
		var hint:="还缺 %d"%(price-stock-bag)
		if stock>=price:hint="够修"
		elif stock+bag>=price:hint="先存背包废料" if can_store_bag(state,services) else "先腾仓库"
		return "全修 %d 废料　%s %d　%s"%[need,option.title,price,hint]
	if bag>0:text+="　背包 %d"%bag
	return text+"　还缺 %d"%(need-stock-bag)

class ShieldPreview extends Label:
	var session
	var balances:=[]
	var battery_ids:Array[String]=[]
	func _process(_dt:float):
		if not is_visible_in_tree() or session.mounting or session.mount_queued:return
		var base:Dictionary=session.coordinator.state.get("base",{})
		if not base.has("shield"):return
		var state:Dictionary=session.coordinator.state
		var cells:=0.
		for id in battery_ids:
			var item:Dictionary=state.items.get(id,{})
			if item.get("container_id")=="bag":cells+=item.energy
		var loadout=preload("res://scripts/relay/departure_load.gd")
		var needs_charge:bool=loadout.needs_station(session.arena,cells)
		var values:=[base.energy_store.energy,base.shield.energy,base.shield.capacity,needs_charge]
		if balances==values:return
		balances=values
		var store:Dictionary=base.energy_store.duplicate()
		var shield:Dictionary=base.shield.duplicate()
		var transfer:=EnergyService.transfer(store,shield,shield.capacity)
		var full:bool=shield.energy>=shield.capacity
		add_theme_color_override("font_color",Screen.ICE if full else Screen.AMBER)
		if transfer<=0:
			text="护盾已满　基地还剩 %s 电"%Dusk.precise(store.energy) if full else "基地没电，暂时不能补盾"
			return
		if needs_charge and store.energy<=0:
			text="储电 %s　补盾后剩 0　枪没电，先到仓库旁充电"%Dusk.precise(values[0])
			return
		var key:=""
		for button in session.phase_row.get_children():
			if button.accessibility_name=="补充基地护盾":
				key="　关闭后按 F%d"%(button.get_index()+1)
				break
		var action:="补满护盾用" if full else "护盾只能补"
		text="储电 %s　%s %s　补完剩 %s%s"%[Dusk.precise(values[0]),action,Dusk.precise(transfer),Dusk.precise(store.energy),key]

static func can_store_bag(state:Dictionary, services:Dictionary) -> bool:
	var plans=preload("res://scripts/relay/blueprints.gd")
	return plans.deposit(state.duplicate(true),services,plans.scrap_batch(state,services.inventory)).is_empty()

# 只在打开战报且维修缺料时试算。逐份尝试，避免把装不下的整份奖励算作库存。
static func loot_hint(state:Dictionary, services:Dictionary, price:Dictionary) -> String:
	if price.size()!=1 or not price.has("scrap"):return ""
	var inv:InventoryService=services.inventory
	var gap:int=price.scrap-inv.count(state,"scrap","warehouse")
	var bag:=inv.count(state,"scrap","bag")
	if gap<=0 or (gap<=bag and can_store_bag(state,services)):return ""
	var trial:=state.duplicate(true)
	var blocked:=false
	for reward in state.cycle.pending_loot.values():
		var amount:=int(reward.get("scrap",0))
		if amount<=0:continue
		if not inv.exchange(trial,{},reward).ok:
			blocked=true
			continue
		gap-=amount
		if gap<=0:return "可补齐"
	if bag>0:
		if not can_store_bag(trial,services):return "仓库放不下"
		gap-=bag
	if gap<=0:return "加上背包够修"
	if blocked:return "仓库放不下"
	return "领后还缺 %d"%gap

static func preparation(shell,estimate:Dictionary,report:Dictionary) -> void:
	var state:Dictionary=shell.coordinator.state
	var card:=PanelContainer.new()
	card.name="MorningSummary"
	var style:=Screen.flat(Color("152e38"),Screen.ICE,12)
	style.content_margin_top=6
	style.content_margin_bottom=6
	card.add_theme_stylebox_override("panel",style)
	shell.rows.add_child(card)
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",12)
	card.add_child(bar)
	var now:=Screen.line(bar,"现在",Screen.ICE,19)
	now.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var notes:=VBoxContainer.new()
	notes.add_theme_constant_override("separation",4)
	notes.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(notes)
	var repair:=HBoxContainer.new()
	notes.add_child(repair)
	Works.badge(repair,Works.icon("repair"),26)
	var caption:=repair_note(state,shell.coordinator.services,estimate)
	var info:=Screen.line(repair,caption,Screen.AMBER if not estimate.damaged.is_empty() else Screen.PAPER,17)
	info.name="RepairNote"
	info.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if state.base.has("shield"):
		var charge:=HBoxContainer.new()
		notes.add_child(charge)
		Works.badge(charge,Works.icon("shield"),26)
		var preview:=ShieldPreview.new()
		preview.name="ShieldNote"
		preview.session=shell
		for cell in shell.arena.inventory.items_in(state,"bag"):
			if cell.get("is_battery",false):preview.battery_ids.append(cell.id)
		preview.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		preview.add_theme_font_size_override("font_size",17)
		charge.add_child(preview)
	if not estimate.damaged.is_empty():
		var open:Button=shell.button("去维修",open_repairs.bind(shell,report.id))
		open.reparent(bar,false)
		Works.decorate(open,"service")
		open.tooltip_text="打开基地建设，确认维修费用后再动手"

static func can_open(shell,id:String) -> bool:
	var state:Dictionary=shell.coordinator.state
	if shell.writing or shell.exiting or shell.mounting or shell.mount_queued:return false
	if not shell.panel.visible or not shell.rows.has_node("MorningSummary"):return false
	return state.phase=="morning" and state.session.location=="base" and Report.current(state).get("id")==id

static func open_repairs(shell,id:String):
	if not can_open(shell,id):return
	shell.cancel_overlay()
	shell.arena.management.show_buildings()

static func open_loot(shell,id:String):
	if not can_open(shell,id) or shell.coordinator.state.cycle.pending_loot.is_empty():return
	shell.show_night_loot()

static func show_report(shell, report:Dictionary) -> void:
	var mode:String = Modes[report.mode]
	if report.converted: mode += "　/　你倒下后基地接手防守" if report.downed else "　/　基地接手防守"
	var signals:Dictionary = report.get("signals",{})
	if not signals.is_empty() and not Dusk.signs(signals).is_empty(): mode+="　/　"+Dusk.signs(signals)
	metric(shell.rows,report.mode,mode+"　·　守住基地",Screen.ICE)
	if report.has("drive"):
		var part:Dictionary=report.drive
		var name:=Map.Markers.facility_name("turret",part.tower)
		var action:="驱动匣用尽"
		if report.mode=="manual":
			action+="  ·  %d 发，电容用电 %s"%[part.shots,Dusk.precise(part.spent)]
			if report.converted:action+="  ·  接管用电 "+Dusk.precise(report.automatic)
		else:action+="  ·  全线自动防守用电 "+Dusk.precise(report.automatic)
		if part.destroyed:action+="  ·  塔已毁"
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		shell.rows.add_child(row)
		var entry:={"id":part.tower,"type":"turret"}
		var gone:=Report.locate(shell.coordinator.state,entry).is_empty()
		var link:Button=shell.button(name+("  已拆" if gone else "  定位"),locate_drive.bind(shell,report.id,entry,weakref(row)))
		link.name="DriveTower"
		link.reparent(row,false)
		link.disabled=gone
		link.tooltip_text="这座炮塔已拆除" if gone else "在基地地图上查看这座炮塔的当前位置"
		link.icon=preload("res://scripts/relay/supplies.gd").icon("drive")
		link.add_theme_constant_override("icon_max_width",30)
		link.custom_minimum_size.y=38
		preload("res://scripts/relay/field_desk.gd").button(link,false,true)
		Screen.line(row,action,Screen.AMBER,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	power_strip(shell.rows,report)
	var losses:=HBoxContainer.new()
	losses.add_theme_constant_override("separation",24)
	shell.rows.add_child(losses)
	if report.has("shield"):
		metric(losses,"shield","护盾　%s → %s" % [Dusk.number(report.shield.before),Dusk.number(report.shield.after)])
	metric(losses,"resident","守夜居民 %d 人　阵亡 %d 人" % [report.guards.size(),report.fallen],Screen.AMBER if report.fallen>0 else Screen.PAPER)
	metric(losses,"damage","昨夜受损 %d 处"%report.damage.size(),Screen.AMBER if not report.damage.is_empty() else Screen.PAPER)
	var estimate:=Maintenance.quote(shell.coordinator.state)
	preparation(shell,estimate,report)
	var first := preload("res://scripts/game/session/resident_memories.gd").watch_count(shell.coordinator.state,report.day)
	if first>0 or report.has("bulletin"):
		var links := HBoxContainer.new()
		links.add_theme_constant_override("separation",10)
		shell.rows.add_child(links)
		if first>0: book_link(shell,links,report.id,"people","resident","首次守夜记录　%d 条"%first)
		if report.has("bulletin"):
			book_link(shell,links,report.id,"radio","station","收录《%s》"%report.bulletin.title)
	if not report.damage.is_empty():
		var scroll := ScrollContainer.new()
		var rows := 3 if first>0 or report.has("bulletin") else 4
		if report.has("drive"):rows-=1
		scroll.custom_minimum_size.y = mini(rows,report.damage.size())*50-4
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		shell.rows.add_child(scroll)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation",4)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for entry in report.damage:
			var b:Dictionary = Report.locate(shell.coordinator.state,entry)
			var label:String = Map.Markers.facility_name(entry.type,entry.id)
			var status := "已移除" if b.is_empty() else ("已修复" if b.durability>=b.maximum else "地图定位")
			if not b.is_empty() and b.durability<=0: status = "废墟定位"
			var caption := "%s　　%s → %s　　/　%s" % [label,Dusk.number(entry.before),Dusk.number(entry.after),status]
			var target:Button = shell.button(caption,locate.bind(shell,report.id,entry))
			target.disabled = b.is_empty()
			Works.decorate(target,Map.Symbols.get(entry.type,"damage"))
			target.reparent(list,false)
	var footer:=HBoxContainer.new()
	footer.add_theme_constant_override("separation",10)
	shell.rows.add_child(footer)
	var pending:int=shell.coordinator.state.cycle.pending_loot.size()
	if pending>0:
		var scrap:=0
		for reward in shell.coordinator.state.cycle.pending_loot.values():
			scrap+=int(reward.get("scrap",0))
		var label:="待领战利品　%d 份"%pending
		if scrap>0:
			label+="　含 %d 废料"%scrap
			var state:Dictionary=shell.coordinator.state
			var option:=Maintenance.power_option(state,estimate)
			var priority:bool=not option.is_empty() and shell.coordinator.services.inventory.count(state,"scrap","warehouse")<option.bill.price.scrap
			var hint:=loot_hint(state,shell.coordinator.services,option.bill.price if priority else estimate.price)
			if priority and not hint.is_empty():hint="供电维修"+hint
			if not hint.is_empty():label="待领战利品　含 %d 废料　%s"%[scrap,hint]
		var loot:Button=shell.button(label,open_loot.bind(shell,report.id))
		loot.reparent(footer,false)
		loot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Works.decorate(loot,"loot")
	var close:Button=shell.button("关闭　Esc",shell.cancel_overlay)
	close.reparent(footer,false)
	close.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func book_link(shell,links:Control,id:String,key:String,icon:String,title:String) -> void:
	var pick:Button = shell.button(title,open_book.bind(shell,id,key))
	pick.reparent(links,false)
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.tooltip_text = "打开站务簿"
	Works.decorate(pick,icon)
	pick.add_theme_color_override("font_color",Screen.ICE)

static func open_book(shell,id:String,key:String) -> void:
	if not can_open(shell,id):return
	shell.cancel_overlay()
	var panel = shell.arena.player.progression_panel
	panel.open_view("quests")
	var journal = panel.presentation.journal
	journal.section = key
	journal.toggle_book(panel.presentation.serial)

static func locate_drive(shell,id:String,entry:Dictionary,origin:WeakRef) -> void:
	if not can_open(shell,id):return
	var row=origin.get_ref()
	if not is_instance_valid(row) or row.get_parent()!=shell.rows or not row.is_visible_in_tree():return
	if Report.current(shell.coordinator.state).get("drive",{}).get("tower","")!=entry.id:return
	locate(shell,id,entry)

static func locate(shell,id:String,entry:Dictionary) -> void:
	var s:Dictionary = shell.coordinator.state
	if not can_open(shell,id):return
	if Report.locate(s,entry).is_empty() or not is_instance_valid(shell.arena.hud.navigator): return
	shell.cancel_overlay()
	shell.arena.hud.navigator.locate(entry.id)
