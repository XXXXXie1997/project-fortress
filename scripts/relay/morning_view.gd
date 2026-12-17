extends RefCounted
const Report = preload("res://scripts/base/morning_report.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")
const Map = preload("res://scripts/relay/compound_map.gd")
const Dusk = preload("res://scripts/relay/dusk.gd")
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
		var number := "0" if is_zero_approx(value) else prefix+Dusk.number(value)
		Screen.line(stack,number,color,21).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func show_report(shell, report:Dictionary) -> void:
	var mode:String = Modes[report.mode]
	if report.converted: mode += "　/　你倒下后基地接手防守" if report.downed else "　/　基地接手防守"
	var signals:Dictionary = report.get("signals",{})
	if not signals.is_empty() and not Dusk.signs(signals).is_empty(): mode+="　/　"+Dusk.signs(signals)
	metric(shell.rows,report.mode,mode+"　·　守住基地",Screen.ICE)
	power_strip(shell.rows,report)
	if report.has("shield"):
		metric(shell.rows,"shield","护盾　%s → %s" % [Dusk.number(report.shield.before),Dusk.number(report.shield.after)])
	metric(shell.rows,"resident","守夜居民 %d 人　　阵亡 %d 人　　设施受损 %d 处" % [report.guards.size(),report.fallen,report.damage.size()],
		Screen.AMBER if report.fallen>0 else Screen.PAPER)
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
		var space := 156 if first>0 or report.has("bulletin") else 206
		scroll.custom_minimum_size.y = mini(space,report.damage.size()*55)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		shell.rows.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for entry in report.damage:
			var b:Dictionary = Report.locate(shell.coordinator.state,entry)
			var label:String = Map.Names.get(entry.type,"设施")
			var status := "已移除" if b.is_empty() else ("已修复" if b.durability>=entry.before else "地图定位")
			if not b.is_empty() and b.durability<=0: status = "废墟定位"
			var caption := "%s　　%s → %s　　/　%s" % [label,Dusk.number(entry.before),Dusk.number(entry.after),status]
			var target:Button = shell.button(caption,locate.bind(shell,report.id,entry))
			target.disabled = b.is_empty()
			Works.decorate(target,Map.Symbols.get(entry.type,"damage"))
			target.reparent(list,false)
		Screen.line(shell.rows,"点选受损设施，在地图上查看它现在的位置。",Color("adc3bf"),16)
	shell.button("关闭　Esc",shell.cancel_overlay)

static func book_link(shell,links:Control,id:String,key:String,icon:String,title:String) -> void:
	var pick:Button = shell.button(title,open_book.bind(shell,id,key))
	pick.reparent(links,false)
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.tooltip_text = "打开站务簿"
	Works.decorate(pick,icon)
	pick.add_theme_color_override("font_color",Screen.ICE)

static func open_book(shell,id:String,key:String) -> void:
	var s:Dictionary = shell.coordinator.state
	if s.phase!="morning" or s.session.location!="base" or Report.current(s).get("id")!=id:return
	if shell.writing or shell.exiting or shell.mounting or shell.mount_queued or not shell.panel.visible:return
	shell.cancel_overlay()
	var panel = shell.arena.player.progression_panel
	panel.open_view("quests")
	var journal = panel.presentation.journal
	journal.section = key
	journal.toggle_book(panel.presentation.serial)

static func locate(shell,id:String,entry:Dictionary) -> void:
	var s:Dictionary = shell.coordinator.state
	if s.phase!="morning" or s.session.location!="base" or Report.current(s).get("id")!=id: return
	if Report.locate(s,entry).is_empty() or not is_instance_valid(shell.arena.hud.navigator): return
	shell.cancel_overlay()
	shell.arena.hud.navigator.locate(entry.id)
