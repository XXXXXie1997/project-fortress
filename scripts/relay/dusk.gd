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
const Receiver = preload("res://scripts/base/night_receiver.gd")
var offer:Dictionary
var order := {}

static func assess(s:Dictionary, cycle:DayCycle, fee:=0) -> Dictionary:
	var threat := cycle.threat
	var signals := threat.forecast(s)
	var snap := cycle.defense.capture(s,signals.enemy,"preview")
	snap.base.energy_store.energy -= fee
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
	var stage:int = s.get("threat",{}).get("stage",1)
	var next:int = stage
	for pending in s.quests.get("pending_stages",[]):
		if pending.effective_day == day+1: next = maxi(next,int(pending.stage))
	var gate:Dictionary = snap.base.shield
	return {"rating":score.rating,"label":Ratings[score.rating],"power":score.power,
		"raw":score.raw_power,"enemy":snap.enemy_power,"usable":score.energy,
		"store":snap.base.energy_store.energy,"shield":gate.energy,"maximum":gate.capacity,
		"turrets":turrets,"residents":residents,"reason":reason,"station":station,
		"day":day,"stage":stage,"tomorrow":next,"surge":signals.surge,"disturbance":signals.disturbance,
		"broadcast":signals.broadcast,"capped":signals.capped,
		"warning":cycle.defense.warning_state(s).visible}

static func sources(view:Dictionary) -> Array:
	var flags := []
	if view.surge: flags.append(["wave","周期怪潮"])
	if view.disturbance:
		var title := "广播回声" if view.get("broadcast",false) else "异常动静"
		flags.append(["station",title])
	if flags.size()==2:
		flags = [["damage","周期 + "+flags[1][1]]]
	if view.get("tomorrow",0)>view.get("stage",0):
		flags.append(["morning","明晨进入阶段 %d" % view.tomorrow])
	return flags

static func signs(view:Dictionary) -> String:
	var flags := PackedStringArray()
	for flag in sources(view): flags.append(flag[1])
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

func setup(session, action:String, map_id:String, point:String, receive:=false):
	shell = session
	mode = action
	region = map_id
	spawn = point
	offer = Receiver.offer(shell.coordinator.state)
	if receive and offer.get("enabled",false): order = offer.duplicate(true)
	plan = assess(shell.coordinator.state, shell.coordinator.services.cycle,order.get("fee",0))
	add_theme_constant_override("separation", 14)
	var left := layout.plate(self, Vector2(464,454))
	var right := layout.plate(self, Vector2(468,454))
	var tint := tone(plan)
	layout.line(left,"第 %d 天    /    威胁阶段 %d" % [plan.day,plan.stage],Screen.PAPER,21,true)
	reading(left,"基地战力",number(plan.power),"manual",tint)
	reading(left,"怪潮战力",number(plan.enemy),"wave",Screen.AMBER)
	reading(left,"存活居民  /  可用炮塔","%d 人    /    %d 座" % [plan.residents,plan.turrets],"resident")
	reading(left,"付费后可用  /  总储能" if not order.is_empty() else "可用储能  /  总储能","%s  /  %s" % [number(plan.usable),number(plan.store)],"station",Screen.ICE)
	reading(left,"护盾门","%s  /  %s" % [number(plan.shield),number(plan.maximum)],"shield",Screen.ICE if plan.shield else Screen.AMBER)
	if not offer.is_empty():
		var prefix := "收录" if order.is_empty() else "取消收录"
		if not offer.enabled: prefix = "供电不足"
		var pick:Button = shell.button("%s  %s   ·   %d 电" % [prefix,offer.title,offer.fee],toggle_receiver)
		pick.disabled = not offer.enabled
		pick.reparent(left,false)
		Works.decorate(pick,"station")
		if order.is_empty():
			caption(left,"确认行动才扣费，守住后在清晨收录。",Screen.AMBER,16)
		else:
			var before := assess(shell.coordinator.state,shell.coordinator.services.cycle)
			caption(left,"储能 %s → %s　　战力 %s → %s" % [number(before.store),number(plan.store),number(before.power),number(plan.power)],Screen.AMBER,16)
	spacer(left)
	layout.line(left,"自动防守    %s    /    %s" % [plan.label,plan.reason],tint,18,true)
	caption(left,"战力来自居民和炮塔，受可用储能限制。\n玩家装备不计入战力，护盾单独消耗。")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	right.add_child(top)
	Works.badge(top,Works.icon(mode),64)
	var explore := mode == "explore"
	layout.line(top, {"explore":"夜间探索","manual":"亲自守夜","rest":"自动休息"}[mode],Screen.PAPER,24,true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if explore:
		var map:Dictionary = shell.coordinator.services.exploration.maps[region]
		layout.line(right, "%s    /    %s" % [map.title,map.points[spawn].get("label","已知起点")], Screen.ICE,19,true)
		caption(right,"按出发时的基地状态守夜，返回后结算。\n带回的物资赶不上今晚的防守。",Screen.PAPER)
	elif mode=="manual":
		caption(right,"你亲自上阵。倒下后由基地接手，按当时的状态结算。",Screen.PAPER)
	else:
		caption(right,"你留在基地休息。守住后进入次日清晨。",Screen.PAPER)
	if not signs(plan).is_empty(): caption(right, signs(plan), Screen.AMBER)
	if plan.warning: caption(right, "基地损毁已接近失守条件。",Danger)
	match plan.rating:
		"weak": caption(right, "自动防线薄弱，留意设施损失。" if mode=="manual" else "基地可能失守。取消后可继续整备，或按 F1 亲自守夜。",Danger,18)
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

func toggle_receiver():
	if not is_visible_in_tree() or confirming or shell.mounting or shell.mount_queued: return
	shell.confirm_night(mode,region,spawn,order.is_empty())

func submit():
	if not is_visible_in_tree() or confirming or shell.mounting or shell.mount_queued: return
	var c = shell.coordinator
	if c.state.phase!="dusk" or c.state.session.location!="base": return
	if Receiver.offer(c.state)!=offer or assess(c.state,c.services.cycle,order.get("fee",0)) != plan:
		shell.confirm_night(mode,region,spawn)
		shell.status.text = "基地状态已变化，请重新核对。"
		return
	confirming = true
	var result:Dictionary = c.begin_night(mode,true,region,spawn,order)
	if result.ok and mode=="rest": result = c.finish_night()
	if result.ok:
		shell.queue_mount()
	else:
		confirming = false
		shell.report(result)
