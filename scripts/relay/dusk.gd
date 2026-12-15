extends HBoxContainer
## Display the same calculation used at departure. Do not resolve a night or
## advance the random stream to predict individual losses.
const Screen = preload("res://scripts/relay/screen.gd")
const Layout = preload("res://scripts/relay/blueprints.gd")
const Works = preload("res://scripts/relay/works.gd")
const Ratings := {"weak":"劣势","critical":"临界","advantage":"优势"}
const Dim := Color("aec1bb")
const Danger := Color("ff9778")
var plan:Dictionary
var layout := Layout.new()
var shell
var mode:String
var region:String
var spawn:String
var confirming := false

static func assess(s:Dictionary, cycle:DayCycle) -> Dictionary:
	var threat := cycle.threat
	var source := {"day":s.day}
	if s.has("threat"): source.threat = s.threat.duplicate(true)
	var snap := cycle.defense.capture(s,threat.strength(source),"preview")
	var score := cycle.defense.evaluate(snap)
	var station := false
	var turrets := 0
	var residents := 0
	for building in snap.base.buildings.values():
		if building.durability <= 0: continue
		if building.type == "warehouse": station = true
		if building.type == "turret": turrets += 1
	for person in snap.base.get("residents",[]):
		if person.get("hp",0)>0: residents += 1
	var reason := ""
	if not station: reason = "能源站停用，无法供电"
	elif score.raw_power <= 0: reason = "暂无可用居民或炮塔"
	elif score.energy <= 0: reason = "基地储能已耗尽"
	elif score.raw_power > score.power: reason = "储能限制了防守战力"
	elif score.rating == "weak": reason = "防守力量不足"
	elif score.rating == "critical": reason = "双方战力接近"
	else: reason = "基地战力占优"
	var day:int = s.day
	var period:int = threat.config.period
	var surge:bool = (day-int(source.threat.entered_day)+1)%period == 0
	var disturbance := false
	for event in source.threat.events.values():
		if event.day == day and event.strength > 0: disturbance = true
	var next:int = source.threat.stage
	for pending in s.quests.get("pending_stages",[]):
		if pending.effective_day == day+1: next = maxi(next,int(pending.stage))
	var gate:Dictionary = snap.base.shield
	return {"rating":score.rating,"label":Ratings[score.rating],"power":score.power,
		"raw":score.raw_power,"enemy":snap.enemy_power,"usable":score.energy,
		"store":snap.base.energy_store.energy,"shield":gate.energy,"maximum":gate.capacity,
		"turrets":turrets,"residents":residents,"reason":reason,"station":station,
		"day":day,"stage":source.threat.stage,"tomorrow":next,"surge":surge,"disturbance":disturbance,
		"warning":cycle.defense.warning_state(s).visible}

static func signs(view:Dictionary) -> String:
	var flags := PackedStringArray()
	if view.surge: flags.append("周期怪潮")
	if view.disturbance: flags.append("出现异常动静")
	if view.tomorrow > view.stage: flags.append("明晨进入阶段 %d" % view.tomorrow)
	return "    /    ".join(flags)

static func tone(view:Dictionary) -> Color:
	return Danger if view.rating=="weak" else (Screen.ICE if view.rating=="advantage" else Screen.AMBER)

static func number(value:float) -> String:
	return String.num(value,1).trim_suffix(".0")

func caption(host:Control,text:String,color:=Dim,px:=17):
	var line := Screen.line(host,text,color,px)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func reading(host:Control, name_text:String, value:String, icon:String, paint:=Screen.PAPER):
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 9)
	host.add_child(bar)
	Works.badge(bar,Works.icon(icon),32)
	var name_label := layout.line(bar,name_text,Dim,18)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layout.line(bar,value,paint,19,true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func spacer(host:Control):
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_child(gap)

func setup(session, action:String, map_id:String, point:String):
	shell = session
	mode = action
	region = map_id
	spawn = point
	plan = assess(shell.coordinator.state, shell.coordinator.services.cycle)
	add_theme_constant_override("separation", 14)
	var left := layout.plate(self, Vector2(464,454))
	var right := layout.plate(self, Vector2(468,454))
	var tint := tone(plan)
	layout.line(left,"第 %d 天    /    威胁阶段 %d" % [plan.day,plan.stage],Screen.PAPER,21,true)
	reading(left,"基地战力",number(plan.power),"manual",tint)
	reading(left,"怪潮战力",number(plan.enemy),"wave",Screen.AMBER)
	reading(left,"存活居民  /  可用炮塔","%d 人    /    %d 座" % [plan.residents,plan.turrets],"resident")
	reading(left,"可用储能  /  总储能","%s  /  %s" % [number(plan.usable),number(plan.store)],"station",Screen.ICE)
	reading(left,"护盾门","%s  /  %s" % [number(plan.shield),number(plan.maximum)],"shield",Screen.ICE if plan.shield else Screen.AMBER)
	spacer(left)
	layout.line(left,"自动防守    %s    /    %s" % [plan.label,plan.reason],tint,18,true)
	caption(left,"战力来自居民和炮塔，受可用储能限制。\n玩家装备不计入战力，护盾单独消耗。")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	right.add_child(top)
	Works.badge(top,Works.icon(mode),64)
	var explore := mode == "explore"
	layout.line(top, "夜间探索" if explore else "自动休息",Screen.PAPER,24,true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if explore:
		var map:Dictionary = shell.coordinator.services.exploration.maps[region]
		layout.line(right, "%s    /    %s" % [map.title,map.points[spawn].get("label","已知起点")], Screen.ICE,19,true)
		caption(right,"按出发时的基地状态守夜，返回后结算。\n带回的物资赶不上今晚的防守。",Screen.PAPER)
	else:
		caption(right,"你留在基地休息。守住后进入次日清晨。",Screen.PAPER)
	if not signs(plan).is_empty(): caption(right, signs(plan), Screen.AMBER)
	if plan.warning: caption(right, "基地损毁已接近失守条件。",Danger)
	match plan.rating:
		"weak": caption(right, "基地可能失守。取消后可继续整备，或按 F1 亲自守夜。",Danger,18)
		"critical": caption(right, "战况接近，可能出现人员伤亡和设施损毁。",Screen.AMBER)
		"advantage": caption(right, "战力占优，守夜仍会消耗储能，设施可能受损。",Screen.ICE)
	spacer(right)
	var commit:Button = shell.button("确认行动    /    接受风险" if plan.rating=="weak" else "确认行动", submit, true)
	commit.reparent(right, false)
	Works.decorate(commit,"approve")
	if plan.rating=="weak": commit.add_theme_stylebox_override("normal",Screen.flat(Danger,Screen.PAPER,14))
	var cancel:Button = shell.button("取消    /    返回整备",shell.cancel_overlay)
	cancel.reparent(right,false)
	Works.decorate(cancel,"return")

func submit():
	if not is_visible_in_tree() or confirming or shell.mounting or shell.mount_queued: return
	var c = shell.coordinator
	if c.state.phase!="dusk" or c.state.session.location!="base": return
	if assess(c.state,c.services.cycle) != plan:
		shell.confirm_night(mode,region,spawn)
		shell.status.text = "基地状态已变化，请重新核对。"
		return
	confirming = true
	var result:Dictionary = c.begin_night(mode,true,region,spawn)
	if result.ok and mode=="rest": result = c.finish_night()
	if result.ok:
		shell.queue_mount()
	else:
		confirming = false
		shell.report(result)
