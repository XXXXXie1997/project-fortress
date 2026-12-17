extends VBoxContainer
## One receipt per settlement ID, including outstanding rewards from inherited runs.
const Works = preload("res://scripts/relay/works.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Gear = preload("res://scripts/relay/supplies.gd")
const Catalog = preload("res://scripts/content/catalog.gd")
const Dusk = preload("res://scripts/relay/dusk.gd")
var shell
var ledger := ScrollContainer.new()
var list := VBoxContainer.new()

static func title(id:String) -> String:
	var day:=id.get_slice(":",id.get_slice_count(":")-1)
	if day.is_valid_float() and float(day)==floorf(float(day)): day=str(int(float(day)))
	if id.begins_with("legacy:"):return "前代遗留    /    第 %s 夜"%day if day.is_valid_int() else "前代遗留"
	return "第 %s 夜"%day if id.begins_with("night:") and day.is_valid_int() else "往期守夜"

static func goods(reward:Dictionary) -> String:
	var parts:=PackedStringArray()
	for code in reward: parts.append("%s × %d"%[Catalog.item_name(code),reward[code]])
	return "    ".join(parts)

func setup(session):
	shell=session
	var s:Dictionary=shell.coordinator.state
	var pending:Dictionary=s.cycle.pending_loot
	var last:Dictionary=s.session.get("last_night",{})
	var day:int=s.day-1
	var outcome:Dictionary=s.cycle.results.get("night:%d"%day,s.cycle.results.get("night:%d.0"%day,{}))
	add_theme_constant_override("separation",12)
	if not outcome.is_empty():
		var bar:=HBoxContainer.new()
		add_child(bar)
		bar.add_theme_constant_override("separation",12)
		Works.badge(bar,Works.icon("manual"),32)
		var summary:="第 %d 夜    /    守住基地"%day
		if last.get("day",0)==day and last.get("downed",false) and not last.manual_complete:
			summary+="    /    倒下后转自动防守"
		if outcome.energy_spent>0: summary+="    ·    自动防守消耗 "+Dusk.number(outcome.energy_spent)+" 储能"
		Screen.line(bar,summary,Screen.ICE,18).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Screen.line(self,"待领 %d 份    /    领取后送入仓库，空间不足时整份保留。"%pending.size(),Screen.PAPER)
	ledger.follow_focus=true
	ledger.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	ledger.custom_minimum_size.y=minf(332,86*maxi(1,pending.size()))
	add_child(ledger)
	list.add_theme_constant_override("separation",8)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ledger.add_child(list)
	# 每行只核对这一份能否立即入库。领取后会用更新的仓库重新核对。
	var capacity:Dictionary={}
	for id in pending:
		var reward:Dictionary=pending[id]
		if not capacity.has(reward):
			var result:Dictionary=shell.coordinator.services.inventory.exchange(s,{},reward,false)
			capacity[reward]=result.get("reason")=="reward_capacity"
		add_receipt(id,reward,capacity[reward])
	if pending.is_empty():
		var none:=Screen.line(list,"没有待领的战利品",Screen.ICE,20)
		none.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		none.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		none.custom_minimum_size.y=72
	var close:Button=shell.button("关闭",shell.cancel_overlay)
	var footer:=HBoxContainer.new()
	add_child(footer)
	if s.phase=="morning" and not preload("res://scripts/base/morning_report.gd").current(s).is_empty():
		var report:Button=shell.button("返回战报",shell.show_report)
		report.reparent(footer,false)
		report.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Works.decorate(report,"receipt")
	close.reparent(footer,false)
	close.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Works.decorate(close,"return")

func add_receipt(id:String,reward:Dictionary,full:bool):
	var box:=PanelContainer.new()
	box.add_theme_stylebox_override("panel",Screen.flat(Color("192d38"),Color("496370"),15))
	box.custom_minimum_size.y=78
	list.add_child(box)
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",14)
	box.add_child(bar)
	Works.badge(bar,Gear.icon(reward.keys()[0]) if not reward.is_empty() else Works.icon("loot"),40)
	var day:=Screen.line(bar,title(id),Screen.AMBER,17)
	day.custom_minimum_size.x=190
	day.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var text:=goods(reward)
	if full:text+="\n仓库放不下这一份"
	var detail:=Screen.line(bar,text,Screen.AMBER if full else Screen.PAPER,19)
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var pick:Button=shell.button("领取入库",claim.bind(id),not full)
	pick.reparent(bar,false)
	pick.custom_minimum_size.x=164
	pick.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	pick.set_meta("settlement",id)
	Works.decorate(pick,"loot")

func claim(id:String):
	if not is_visible_in_tree() or shell.mounting or shell.mount_queued: return
	var c=shell.coordinator
	if c.state.session.location!="base" or c.state.phase not in ["morning","dusk"]: return
	if not c.state.cycle.pending_loot.has(id):return
	var text:=goods(c.state.cycle.pending_loot[id])
	var updated:Dictionary=c.transact(func(trial:Dictionary)->Dictionary:
		return {"ok":c.services.cycle.claim_loot(trial,id)})
	if not updated.ok:
		shell.status.text="仓库空间不足，战利品仍保留。请腾出空间后再领。"
		return
	shell.refresh_phase_controls()
	shell.show_night_loot()
	shell.status.text="已入库    /    "+text
