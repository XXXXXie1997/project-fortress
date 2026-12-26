extends HBoxContainer
## Display the same calculation used at departure. Do not resolve a night or
## advance the random stream to predict individual losses.
const Screen = preload("res://scripts/relay/screen.gd")
const Layout = preload("res://scripts/relay/blueprints.gd")
const Works = preload("res://scripts/relay/works.gd")
const Ratings := {"weak":"吃力","critical":"势均力敌","advantage":"占优"}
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
const Drive=preload("res://scripts/base/turret_drive.gd")
var drive:Dictionary
const Desk=preload("res://scripts/relay/field_desk.gd")

# 只在做准备时提示未来的广播，战报始终使用结算时的信号。
static func broadcast_notice(s:Dictionary)->String:
	var event:Dictionary=s.get("threat",{}).get("events",{}).get("distress",{})
	var night:=int(event.get("day",-1))
	if night<s.day or event.get("strength",0)<=0:return ""
	var when:="今晚" if night==s.day else "第 %d 夜"%night
	return "%s，广播会引来更多感染者"%when

static func assess(s:Dictionary, cycle:DayCycle, fee:=0, install:Dictionary={}) -> Dictionary:
	var threat := cycle.threat
	var signals := threat.forecast(s)
	var snap := cycle.defense.capture(s,signals.enemy,"preview")
	if not install.is_empty() and install==Drive.offer(s,install.get("tower","")):snap.drive=install
	snap.base.energy_store.energy -= fee
	var score := cycle.defense.evaluate(snap)
	var cost := cycle.defense.automatic_cost(snap,score)
	var station := false
	var turrets := 0
	var residents := 0
	for building in snap.base.buildings.values():
		if building.durability <= 0: continue
		if building.type == "warehouse": station = true
		if building.type == "turret": turrets += 1
	for person in snap.base.get("residents",[]):
		if person.get("hp",0)>0: residents += 1
	var collapse:=cycle.defense.automatic_collapse(snap,score)
	var reason := ""
	if collapse:reason="自动防守会失守"
	elif not station: reason = "能源站停用，无法供电"
	elif score.raw_power <= 0: reason = "暂无可用居民或炮塔"
	elif score.energy <= 0: reason = "基地储能已耗尽"
	elif score.raw_power > score.power: reason = "电力只够发挥 %s 战力" % precise(score.power)
	elif score.rating == "weak": reason = "防守力量不足"
	elif score.rating == "critical": reason = "双方都有机会取胜"
	else: reason = "能发挥全部战力"
	var day:int = s.day
	var stage:int = s.get("threat",{}).get("stage",1)
	var next:int = stage
	for pending in s.quests.get("pending_stages",[]):
		if pending.effective_day == day+1: next = maxi(next,int(pending.stage))
	var gate:Dictionary = snap.base.shield
	var generation:=preload("res://scripts/relay/power_plan.gd").output(s,cycle.services.building.config)
	return {"rating":score.rating,"label":Ratings[score.rating],"power":score.power,
		"raw":score.raw_power,"enemy":snap.enemy_power,"usable":score.energy,
		"cost":cost,"remaining":snap.base.energy_store.energy-cost,
		"generation":generation,"capacity":snap.base.energy_store.capacity,
		"store":snap.base.energy_store.energy,"shield":gate.energy,"maximum":gate.capacity,
		"turrets":turrets,"residents":residents,"reason":reason,"station":station,
		"day":day,"stage":stage,"tomorrow":next,"surge":signals.surge,"disturbance":signals.disturbance,
		"broadcast":signals.broadcast,"capped":signals.capped,
		"collapse":collapse,"warning":cycle.defense.warning_state(s).visible}

static func sources(view:Dictionary) -> Array:
	var flags := []
	if view.surge: flags.append(["wave","周期怪潮"])
	if view.disturbance:
		var title := "广播回声" if view.get("broadcast",false) else "异常动静"
		flags.append(["station",title])
	if flags.size()==2:
		flags = [["damage","周期 + "+flags[1][1]]]
	if view.get("tomorrow",0)>view.get("stage",0):
		flags.append(["morning","明早怪潮升到 %d 级" % view.tomorrow])
	return flags

static func signs(view:Dictionary) -> String:
	var flags := PackedStringArray()
	for flag in sources(view): flags.append(flag[1])
	return "    /    ".join(flags)

static func tone(view:Dictionary) -> Color:
	return Danger if view.get("collapse",false) or view.rating=="weak" else (Screen.ICE if view.rating=="advantage" else Screen.AMBER)

static func number(value:float) -> String:
	return String.num(value,1).trim_suffix(".0")

# Keep 3.99 distinct from the 4.00 rating threshold.
static func precise(value:float) -> String:
	return number(value) if is_equal_approx(value,snappedf(value,.1)) else String.num(value,2)

# 先扣收录和自动防守，发电在战损结算后。这里只给出发电厂继续运转时的估算。
static func dawn_hint(view:Dictionary,action:String) -> String:
	if view.generation==0:return "发电厂已停机，明早不发电。"
	if action=="manual":return "发电厂若正常运转，明早可发 %d 电。"%view.generation
	var credit:=minf(view.generation,maxf(0.,view.capacity-view.remaining))
	if credit<view.generation:
		if credit<=0:return "储电已满，明早的电存不下。"
		return "受储电上限限制，明早最多再存 %s 电。"%precise(credit)
	return "发电厂若不停机，明早 +%s，共 %s 电。"%[precise(credit),precise(view.remaining+credit)]

func receiver_hint(host:Control):
	if not offer.enabled:
		var reason := "先修好仓库能源站，才能收录。"
		if plan.station: reason = "还差 %s 电才能收录。"%precise(offer.fee-plan.store)
		caption(host,reason,Danger,16)
		return
	var selected := not order.is_empty()
	var cycle:DayCycle = shell.coordinator.services.cycle
	var state:Dictionary = shell.coordinator.state
	var free := assess(state,cycle,0,drive) if selected else plan
	var paid := plan if selected else assess(state,cycle,offer.fee,drive)
	var note := "收录后剩 %s 电，自动防守战力不变。"%precise(paid.store)
	var hue := Dim
	if paid.power<free.power:
		note = "收录后战力 %s → %s　%s → %s"%[precise(free.power),precise(paid.power),free.label,paid.label]
		if free.rating==paid.rating: note = "收录后战力 %s → %s，仍然%s。"%[precise(free.power),precise(paid.power),paid.label]
		hue = tone(paid) if paid.rating!=free.rating else Screen.AMBER
	caption(host,note,hue,16)
	caption(host,"确认行动才扣电，守住后按 J 查看记录。",Dim,16)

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

func setup(session, action:String, map_id:String, point:String, receive:=false, mount:Dictionary={}):
	drive=mount.duplicate(true)
	shell = session
	mode = action
	region = map_id
	spawn = point
	offer = Receiver.offer(shell.coordinator.state)
	if receive and offer.get("enabled",false): order = offer.duplicate(true)
	plan = assess(shell.coordinator.state, shell.coordinator.services.cycle,order.get("fee",0),drive)
	add_theme_constant_override("separation", 14)
	var left := layout.plate(self, Vector2(692,454))
	var right := layout.plate(self, Vector2(468,454))
	for section in [left,right]:
		var surface:=Screen.flat(Desk.Oil,Desk.Edge,16,SIDE_BOTTOM)
		surface.content_margin_top=14
		surface.content_margin_bottom=14
		section.get_parent().add_theme_stylebox_override("panel",surface)
	var tint := tone(plan)
	var row:=HBoxContainer.new()
	left.add_child(row)
	row.add_theme_constant_override("separation",16)
	var sketch=preload("res://scripts/relay/drive_board.gd").new()
	sketch.preview(row,shell.arena,plan,drive,route_drive)
	var stats:=VBoxContainer.new()
	stats.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation",10)
	stats.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_child(stats)
	reading(stats,"自动防守战力",precise(plan.power),"manual",tint)
	reading(stats,"怪潮战力",precise(plan.enemy),"wave",Screen.AMBER)
	reading(stats,"居民与炮塔","%d 人    /    %d 座" % [plan.residents,plan.turrets],"resident")
	var power_label := "收录后可用" if not order.is_empty() else "可用电量"
	var available := precise(plan.usable) if plan.station else "0  /  存有 %s"%precise(plan.store)
	reading(stats,power_label,available,"power",Screen.ICE if plan.usable>0 else Danger)
	reading(stats,"护盾门","%s  /  %s" % [number(plan.shield),number(plan.maximum)],"shield",Screen.ICE if plan.shield else Screen.AMBER)
	if not offer.is_empty():
		var prefix := "收录" if order.is_empty() else "取消收录"
		if not offer.enabled: prefix = "供电不足" if plan.station else "停电"
		var pick:Button = shell.button("%s  %s   ·   %d 电" % [prefix,offer.title,offer.fee],toggle_receiver)
		pick.disabled = not offer.enabled
		pick.reparent(left,false)
		Desk.button(pick)
		Works.decorate(pick,"station" if order.is_empty() else "approve")
		if not order.is_empty():
			pick.add_theme_stylebox_override("normal",Screen.flat(Color("18413f"),Screen.ICE,14))
		receiver_hint(left)
	if not Drive.available(shell.coordinator.state).is_empty():
		var label:="预装驱动匣" if drive.is_empty() else preload("res://scripts/relay/yard_markers.gd").facility_name("turret",drive.tower)+"   ·   开夜消耗 1 匣"
		var socket:Button=shell.button(label,route_drive)
		socket.icon=preload("res://scripts/relay/supplies.gd").icon("drive")
		socket.reparent(left,false)
		Desk.button(socket,false,not drive.is_empty())
		if plan.turrets==0:
			socket.text="驱动匣留用   ·   没有完好的炮塔"
			socket.disabled=true
	spacer(left)
	var reason:String="设施损伤过重" if plan.collapse else plan.reason
	layout.line(left,"自动防守  %s  /  %s" % [plan.label,reason],tint,18,true)
	caption(left,"自动防守只算居民和炮塔，充护盾不加战力。",Dim,16)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	right.add_child(top)
	Works.badge(top,Works.icon(mode),48)
	var explore := mode == "explore"
	layout.line(top, {"explore":"夜间探索","manual":"亲自守夜","rest":"自动休息"}[mode],Screen.PAPER,24,true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if explore:
		var map:Dictionary = shell.coordinator.services.exploration.maps[region]
		layout.line(right, "%s    /    %s" % [map.title,map.points[spawn].get("label","已知起点")], Screen.ICE,19,true)
		var guide = preload("res://scripts/relay/objective_guide.gd")
		var jobs:Array=guide.collect(shell.coordinator.state,shell.coordinator.services.quests.config.definitions)
		var goals:String=guide.destination(shell.coordinator.state,jobs,region)
		var lead:String=guide.letter_lead(shell.coordinator.state,jobs,region)
		if not lead.is_empty():
			Works.badge(top,Works.icon("receipt"),28)
			layout.line(top,lead,Screen.ICE,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		if not goals.is_empty():
			var route := HFlowContainer.new()
			route.add_theme_constant_override("h_separation",16)
			route.add_theme_constant_override("v_separation",2)
			right.add_child(route)
			for goal in goals.split("  ·  "):
				Screen.line(route,goal,Screen.AMBER,17)
		preload("res://scripts/relay/departure_load.gd").bag_row(right,shell.arena)
		caption(right,"夜探期间由基地自动防守。" if plan.collapse else "基地自动防守。带回的物资明早能用。",Screen.PAPER)
	elif mode=="manual":
		caption(right,"耗电看实战。要是你倒下，基地会接手防守。",Screen.PAPER)
		if not drive.is_empty():
			var board=preload("res://scripts/relay/drive_board.gd")
			var cap:=board.capacitor_view(shell.coordinator.state.base.buildings[drive.tower],plan.usable)
			var id:=preload("res://scripts/relay/yard_markers.gd").facility_name("turret",drive.tower)
			caption(right,id+"  "+board.charge_note(cap,plan.turrets>1),Danger if cap.short>0. else Screen.PAPER,18)
	else:
		caption(right,"你休息一晚，基地自动防守。",Screen.PAPER)
	var will_fall:bool=plan.collapse and mode!="manual"
	if mode!="manual":
		var remaining := "战后剩余" if will_fall else ("发电前剩余" if plan.station else "停用中的存电")
		reading(right,"防守用 %s 电"%precise(plan.cost),"%s %s 电"%[remaining,precise(plan.remaining)],
			"power",Screen.ICE if plan.station and plan.remaining>0 else Danger)
	if not will_fall:caption(right,dawn_hint(plan,mode),Screen.ICE if plan.generation>0 else Screen.AMBER,16)
	var notice:=broadcast_notice(shell.coordinator.state)
	var info:=signs(plan)
	if not notice.is_empty() and not plan.broadcast:
		info+=("    /    " if not info.is_empty() else "")+notice
	if not info.is_empty():caption(right,info,Screen.AMBER)
	if will_fall:
		caption(right,"现在%s，基地会失守。"%("去夜探" if explore else "休息"),Danger,18)
		caption(right,"取消后按 F1 亲自守夜，或按 B 维修再评估。",Screen.PAPER,16)
	else:
		if plan.warning:caption(right,"基地快守不住了，先修建筑再守夜。",Danger)
		match plan.rating:
			"weak":
				if not plan.warning: caption(right, "自动防守很吃力，注意保护建筑。" if mode=="manual" else "可能守不住。可取消后按 F1 亲自守夜。",Danger,18)
			"critical": caption(right, "居民可能阵亡，建筑也可能受损。" if plan.residents>0 else "双方实力接近，建筑可能严重受损。",Screen.AMBER)
			"advantage": caption(right, "左侧战力只算自动防守，没算上你。" if mode=="manual" else "我们占上风，建筑仍可能受损。",Screen.ICE)
	spacer(right)
	var label:="确认行动    /    接受风险" if plan.rating=="weak" else "确认行动"
	if will_fall:label="确认行动    /    接受失守"
	var commit:Button = shell.button(label, submit, true)
	commit.reparent(right, false)
	Desk.button(commit,true)
	Works.decorate(commit,"approve")
	if will_fall or plan.rating=="weak": commit.add_theme_stylebox_override("normal",Screen.flat(Danger,Screen.PAPER,14))
	var cancel:Button = shell.button("取消    /    返回整备",shell.cancel_overlay)
	cancel.reparent(right,false)
	Desk.button(cancel)
	Works.decorate(cancel,"return")

func route_drive(tower:=""):
	if not is_visible_in_tree() or confirming or shell.mounting or shell.mount_queued:return
	var board=preload("res://scripts/relay/drive_board.gd").new()
	board.init_tower=tower
	board.open(shell,mode,region,spawn,not order.is_empty(),drive,assess,order.get("fee",0))

func toggle_receiver():
	if not is_visible_in_tree() or confirming or shell.mounting or shell.mount_queued: return
	shell.confirm_night(mode,region,spawn,order.is_empty(),drive)

func submit():
	if not is_visible_in_tree() or confirming or shell.mounting or shell.mount_queued: return
	var c = shell.coordinator
	if c.state.phase!="dusk" or c.state.session.location!="base": return
	var changed:=not drive.is_empty() and Drive.offer(c.state,drive.tower)!=drive
	if changed or Receiver.offer(c.state)!=offer or assess(c.state,c.services.cycle,order.get("fee",0),drive) != plan:
		shell.confirm_night(mode,region,spawn)
		shell.status.text = "基地状态已变化，请重新核对。"
		return
	confirming = true
	var result:Dictionary = c.begin_night(mode,true,region,spawn,order,drive)
	if result.ok and mode=="rest": result = c.finish_night()
	if result.ok:
		shell.queue_mount()
	else:
		confirming = false
		shell.report(result)
