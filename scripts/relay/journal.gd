extends RefCounted
## The J view and the terminal share one record. Only the terminal exposes
## offers and settlement. The player may abandon an active task in either view.
const Book = preload("res://scripts/relay/station_book.gd")
const Summary = preload("res://scripts/relay/quest_quote.gd")
const Badge = preload("res://scripts/relay/insignia.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Art = preload("res://scripts/relay/supplies.gd")
const Works = preload("res://scripts/relay/works.gd")
const Catalog = preload("res://scripts/content/catalog.gd")
const Dim := Color("aec1bb")
const Danger := Color("ff9778")
var ui
var report
var current := ""
var abandoning := false
var reading := false
var section := ""
var topic := ""
var archive := ""
var list:ScrollContainer
var cards := {}
var navigation:Array[Button] = []
var selected := {}
var offset := 0
var resume_card:Dictionary={}

func _init(owner_ui):
	ui = owner_ui
	report = Summary.new(ui.actor.arena.state, ui.actor.arena.inventory)

func begin():
	reading = false
	section = ""
	topic = ""
	archive = ""
	current = resume_card.get("id","")
	offset = resume_card.get("scroll",0)
	resume_card.clear()
	abandoning = false

func signature() -> Array:
	var p = ui.presentation
	var s:Dictionary = report.s
	var sig := [s.day,hash(s.quests),p.terminal("quest"),p.permitted(),hash(s.world.get("story",{}))]
	if reading:
		for resident in s.base.get("residents",[]):
			sig.append([resident.id,resident.get("source_id",""),resident.hp>0])
		return [sig,[]]
	var balance:=[]
	if p.permitted():
		var shield:Dictionary=s.base.get("shield",{})
		balance=[shield.get("energy"),s.base.energy_store.energy]
		# Track inputs while any reward could overflow. Selection itself must
		# not invalidate the new page or rerun the purchase preview each frame.
		for task in s.quests.active.values():
			var reward:Dictionary=report.service.config.definitions[task.definition].reward
			if s.base.energy_store.energy+reward.energy<=s.base.energy_store.capacity: continue
			balance.append_array([p.facility("warehouse").get("durability",0)>0,p.facility("trade").get("durability",0)>0])
			for item:Dictionary in s.items.values():
				if item.container_id in ["shop","bag","equipment","plugin"]: balance.append(hash(item))
			break
		sig.append_array([s.phase,shield.get("capacity"),s.base.energy_store.capacity,
			hash(ui.actor.arena.warehouse_signature),s.world.get("exploration",{}).get("unlocked",[]).size()])
		for field in ["offers","active"]:
			for task in s.quests[field].values():
				var key:String = task if field == "offers" else task.definition
				for cost in report.service.config.definitions[key].materials:
					sig.append(p.inv.count(s,cost,"bag"))
	return [sig,balance]

# Only navigation may finish across a change in the live power preview.
# It immediately redraws from current data. Never defer a transaction check.
func balance_only(previous:Array,now:Array) -> bool:
	return previous.size()==2 and now.size()==2 and previous[0]==now[0]

func navigating() -> bool:
	for b in navigation:
		if is_instance_valid(b) and b.is_pressed():return true
	return false

func label(q:Dictionary) -> String:
	if q.main: return "主线 · " + ui.quest_name(q.key)
	return "每日委托 %d    /    第 %d 天" % [q.number,q.issued]

func draw():
	navigation.clear()
	var p = ui.presentation
	var terminal:bool = p.terminal("quest")
	var home:bool = p.permitted()
	var ids:Array = report.order(terminal)
	var active:int = report.daily_count()
	var caption := "任务终端" if terminal else "任务记录"
	var hint := "第 %d 天    /    每日委托 %d / 5" % [report.s.day,active]
	var item:=Book.People.display_name(report.s) if terminal and not reading else ""
	if not item.is_empty():hint="第 %d 天　委托 %d/5"%[report.s.day,active]
	var inbox=preload("res://scripts/relay/inbox.gd")
	var pending:int=inbox.pending(report.s)
	if reading: hint = "第 %d 天" % report.s.day
	if pending>0:
		hint+=("　本任待回信 %d" if report.s.get("run_number",1)>1 else "　待回信 %d")%pending
		var known:int=inbox.ready_topics(report.s).size()
		if known>0:hint+="　有线索 %d"%known
	p.header("站务簿" if reading else caption, "main_1", hint)
	if Book.available(report.s):
		var top:HBoxContainer = ui.rows.get_child(-1)
		var toggle:Button = p.button(top, "返回任务" if reading else "站务簿",toggle_book.bind(p.serial),"return" if reading else "receipt")
		navigation.append(toggle)
		top.move_child(toggle,top.get_child_count()-2)
		if not item.is_empty():
			var keepsake:Button=p.button(top,"查看"+item,open_keepsakes.bind(p.serial),"resident")
			navigation.append(keepsake)
			top.move_child(keepsake,toggle.get_index())
		if reading:
			cards.clear()
			selected = {}
			Book.draw(ui)
			return
	if ids.is_empty():
		cards.clear()
		list = null
		selected = {}
		current = ""
		abandoning = false
		empty_page(home)
		return
	var body := p.row(ui.rows,14) as HBoxContainer
	var tasks:VBoxContainer = p.layout.plate(body,Vector2(370,518))
	var detail:VBoxContainer = p.layout.plate(body,Vector2(364,518))
	var bill:VBoxContainer = p.layout.plate(body,Vector2(358,518))
	cards.clear()
	p.line(tasks, "主线与每日委托" if terminal else "正在追踪", Screen.PAPER,20,true)
	list = ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tasks.add_child(list)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",5)
	list.add_child(stack)
	if current not in ids:
		abandoning = false
		current = ids.front() if not ids.is_empty() else ""
		for id in ids:
			if report.s.quests.active.has(id):
				current = id
				break
			if report.s.quests.completed.has(current): current = id
	selected = {}
	for id in ids:
		var q:Dictionary = report.describe(id,terminal,home)
		if id==current: selected = q
		add_card(stack,q)
	p.copy(tasks, "点左边的任务，查看要求和奖励" if terminal else "到基地任务终端按 F 接任务、交任务",Dim,16)
	details(detail,selected,home)
	invoice(bill,selected,home,terminal)
	restore_scroll.call_deferred(p.serial)

func open_keepsakes(token:int):
	if not ui.presentation.live(token,true) or reading or not ui.presentation.terminal("quest"):return
	if Book.People.display_name(report.s).is_empty():return
	section="people"
	toggle_book(token)

func toggle_book(token:int):
	if not ui.presentation.live(token,true): return
	reading = not reading
	abandoning = false
	ui.refresh()

func empty_page(home:bool):
	var p = ui.presentation
	var panel:VBoxContainer = p.layout.plate(ui.rows,Vector2(1120,518))
	panel.alignment = BoxContainer.ALIGNMENT_CENTER
	if home:
		ui.actor.arena.management.facility_layout.art(panel, "quest", p.facility("quest").get("durability",0)<=0, 186)
	else:
		Works.badge(panel,Badge.icon("map"),80)
	p.line(panel,"当前没有进行中的任务",Screen.PAPER,22,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.line(panel,"清晨或黄昏，靠近基地任务终端按 %s 查看主线与今日委托。" % OS.get_keycode_string(InputBindings.KEYS.interact),Screen.ICE,18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.line(panel,"主线不限时。委托最多同时接 5 个，做完记得在到期前回来交。").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_note(panel)

func stage_note(host:Control):
	var p = ui.presentation
	for stage in report.s.quests.pending_stages:
		if stage.effective_day<=report.s.day:continue
		p.copy(host,"从第 %d 天起，怪潮升到 %d 级" % [stage.effective_day,stage.stage],Screen.AMBER,16)
	if not report.s.quests.ending.is_empty():
		p.copy(host,"已恢复外界通信，可继续生存。",Screen.ICE,16)

func restore_scroll(token:int):
	if not is_instance_valid(ui) or ui.presentation.serial!=token or not is_instance_valid(list): return
	list.scroll_vertical = offset
	if cards.has(current): list.ensure_control_visible(cards[current])

func task_icon(q:Dictionary) -> Texture2D:
	if q.objective == "deliver": return Art.icon(q.target)
	if not q.main and q.objective == "reach": return Badge.icon("map")
	return Badge.icon(q.key)

func add_card(host:Control, q:Dictionary):
	var p = ui.presentation
	var b:Button = p.button(host,"",select.bind(q.id,p.serial),"")
	navigation.append(b)
	cards[q.id] = b
	b.accessibility_name = label(q) + "    " + q.tag
	b.custom_minimum_size.y = 84
	var chosen:bool = current==q.id
	var accent := Screen.AMBER if q.main else Screen.ICE
	b.add_theme_stylebox_override("normal",Screen.flat(Color("215057") if chosen else Color("0e202a"),accent if chosen else Color("39505c")))
	b.add_theme_stylebox_override("pressed",Screen.flat(Color("245060"),accent))
	var entry := HBoxContainer.new()
	entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_theme_constant_override("separation",8)
	b.add_child(entry)
	entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	entry.offset_left = 9
	entry.offset_right = -8
	Works.badge(entry,task_icon(q),40)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation",2)
	entry.add_child(text)
	p.line(text,ui.quest_name(q.key),Screen.PAPER,18,true)
	var prefix := "主线" if q.main else "每日委托 %d" % q.number
	if q.active and not q.main: prefix = "委托%d · 剩%d天" % [q.number,q.days]
	if q.expired: prefix = "每日委托"
	var tone := Danger if q.near or q.expired else (Screen.ICE if q.ready else Dim)
	p.line(text,"%s  /  %s" % [prefix, q.tag],tone,16)

func details(host:Control, q:Dictionary, home:bool):
	var p = ui.presentation
	var heading:HBoxContainer = p.row(host)
	Works.badge(heading,task_icon(q),80)
	var title:Label = p.line(heading,ui.quest_name(q.key),Screen.PAPER,20,true)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.line(host, "主线任务" if q.main else label(q), Screen.AMBER if q.main else Screen.ICE, 17,true)
	var supplied:bool = q.stock.get("found",0)>=q.total
	if q.expired or q.done:
		p.line(host,"原任务区域    "+q.area,Dim,18)
	elif q.active and (supplied or q.progress>=q.total):
		var note := "调查已完成。"
		if q.objective=="kill": note = "已击败 %d 名感染者。"%q.total
		elif q.objective=="deliver": note = "物资已找齐。"
		elif q.key=="main_2": note = "通信站已启动。"
		if q.stock.get("missing",0)>0:note+="交任务还缺%s × %d。"%[Catalog.item_name(q.stock.material),q.stock.missing]
		elif report.s.expedition.get("active",false): note += "到撤离点按 F 回基地。"
		p.copy(host,note,Screen.PAPER,18)
		p.price(host,Badge.icon("map"),"交付地点    基地任务终端",40)
	else:
		p.copy(host,q.goal,Screen.PAPER,18)
		var target:String = {"reach":"去这里","kill":"任务范围","deliver":"可以去这里找"}[q.objective]
		p.price(host,Badge.icon("map"),target + "    " + q.area,40)
	var deadline := "主线不限期"
	if not q.main:
		deadline = "%d 天内交付" % q.days
		if q.expired: deadline = "已过期"
		elif q.near: deadline = "仅剩今天，需在今日交付"
		elif q.active: deadline = "剩余 %d 天" % q.days
	var timer:HBoxContainer = p.row(host)
	Works.badge(timer, Badge.icon("time"),40)
	p.line(timer,deadline,Danger if q.near or q.expired else Dim,17).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if q.active and not q.expired:
		var meter := ProgressBar.new()
		meter.custom_minimum_size.y = 7
		meter.show_percentage = false
		meter.max_value = q.total
		meter.value = q.progress
		meter.add_theme_stylebox_override("background",Screen.flat(Screen.INK))
		meter.add_theme_stylebox_override("fill",Screen.flat(Screen.ICE))
		host.add_child(meter)
		if q.objective=="deliver":
			var caption:="仓库已存    %d / %d" if home else "已找到 %d / %d（含仓库）"
			p.line(host,caption%[q.progress,q.total],Screen.ICE,18,true)
		else: p.line(host,"目标进度    %d / %d" % [q.progress,q.total],Screen.ICE,18,true)
	p.spacer(host)
	if q.expired:
		p.line(host,"已释放委托名额",Dim)
	elif q.done:
		p.line(host,"已交付",Screen.ICE)
	elif not q.cost.is_empty():
		for key in q.cost:
			p.price(host,Art.icon(key),"要交    %s × %d" % [Catalog.item_name(key),q.cost[key]],40)
			p.line(host,"仓库 %d    /    背包 %d" % [p.inv.count(report.s,key,"warehouse"),p.inv.count(report.s,key,"bag")],Dim)
			if not home and q.stock.get("deposit",0)>0:
				p.line(host,"回基地后先存入 %d 份，再交任务。"%q.stock.deposit,Screen.AMBER,16)
	else:
		p.line(host,"不用交物资",Dim)

# 交付需要整笔奖励都能入库。接取时只提醒，不能用预计溢出的余额代替真实到账。
func reward_balance(host:Control,q:Dictionary):
	var p=ui.presentation
	var base:Dictionary=report.s.base
	var store:Dictionary=base.energy_store
	var after:float=store.energy+q.reward.energy
	const fmt=preload("res://scripts/relay/dusk.gd")
	if after<=store.capacity:
		p.line(host,"交付后储能    %s / %s"%[fmt.precise(after),fmt.precise(store.capacity)],Dim,16)
		return
	if not q.active and q.action!="accept":return
	var limit:float=store.capacity-q.reward.energy
	var current:=fmt.precise(store.energy)
	if current.to_float()<=limit:current="略高于 "+fmt.precise(limit)
	p.line(host,"当前储能    %s / %s"%[current,fmt.precise(store.capacity)],Dim,16)
	if limit<0:
		p.copy(host,"奖励超过储能上限，升级仓库后再交付。",Danger,17)
		return
	var prefix:="可先接取，" if not q.active else ""
	p.copy(host,"%s领奖前最多留 %s 电。"%[prefix,fmt.precise(limit)],Screen.AMBER,17)
	if not q.get("power_blocked",false):return
	host.add_theme_constant_override("separation",6)
	if not q.reward.materials.is_empty() and not p.inv.exchange(report.s,q.cost,q.reward.materials,false).ok:
		p.copy(host,"仓库也放不下奖励，先腾出物品格。",Screen.AMBER,17)
		return
	var shield:Dictionary=base.get("shield",{}).duplicate()
	var trial:=store.duplicate()
	var spent:=EnergyService.transfer(trial,shield,shield.get("capacity",0))
	var shortcut:=""
	if spent>0:
		for button in ui.actor.arena.session_context.shell.phase_row.get_children():
			if button.accessibility_name=="补充基地护盾":
				shortcut="F%d"%(button.get_index()+1)
				break
	if shortcut!="" and trial.energy+q.reward.energy<=store.capacity:
		p.copy(host,"关闭后按 %s 补盾会用 %s 电。\n领奖后剩 %s 电。"%[shortcut,fmt.precise(spent),fmt.precise(trial.energy+q.reward.energy)],Screen.ICE,17)
		return
	var room:float=report.wireless_room() if ui.actor.arena.station_active() else 0.
	if room>0 and store.energy-room+q.reward.energy<=store.capacity:
		p.copy(host,"到仓库旁自动充电，最多能充 %s 电。"%fmt.precise(room),Screen.ICE,17)
		return
	if room>0 and shortcut!="" and trial.energy-room+q.reward.energy<=store.capacity:
		p.copy(host,"关闭后按 %s 先补盾，用掉 %s 电。\n再到仓库旁充 %s 电。"%[shortcut,fmt.precise(spent),fmt.precise(room)],Screen.ICE,17)
		return
	var battery:Dictionary=report.take_battery(q)
	if not battery.is_empty():
		p.copy(host,"关闭后按 Tab，把仓库里的%s放进背包，能充入 %s 电。"%[battery.title,fmt.precise(battery.spent)],Screen.ICE,17)
		return
	if p.facility("trade").get("durability",0)>0:
		var market=ui.actor.arena.management
		var offer:Dictionary=report.purchase(q,market.services.trade,market.target)
		if not offer.is_empty():
			p.copy(host,"贸易站可买%s（%d 电）。"%[offer.title,offer.cost],Dim,17)
			return
	p.copy(host,"暂时交不了。用掉一些基地储能再来，别错过期限。" if not q.main else "用掉一些基地储能再来交任务。",Dim,17)

func invoice(host:Control, q:Dictionary, home:bool, terminal:bool):
	var p = ui.presentation
	if abandoning and q.active:
		p.line(host,"确认放弃",Danger,21,true)
		p.copy(host,ui.quest_name(q.key),Screen.PAPER,20)
		p.copy(host,"放弃后，进度会清零，用掉的物资也不会退回。",Dim,18)
		if not q.main: p.copy(host,"会空出一个名额，但这张委托不能再接。")
		p.spacer(host)
		var confirm:Button = p.button(host,"确认放弃",perform.bind("abandon",p.serial),"cancel",true,true)
		confirm.add_theme_stylebox_override("normal",Screen.flat(Danger,Screen.PAPER,14))
		p.button(host,"保留任务",ask.bind(false,p.serial),"return")
		return
	p.line(host,"已领取奖励" if q.done else ("原定奖励" if q.expired else "交付奖励"),Screen.PAPER,20,true)
	p.price(host,Badge.icon("experience"),"经验    +%d" % q.reward.xp,40)
	p.price(host,Art.icon("hud_station"),"储能    +%d" % q.reward.energy,24)
	for key in q.reward.materials:
		p.price(host,Art.icon(key),"%s    × %d" % [Catalog.item_name(key), q.reward.materials[key]],40)
	if home and not q.done and not q.expired:
		reward_balance(host,q)
	if q.stage>0 and not q.done and q.tag != "未解锁":
		p.copy(host,"交完后，明天的怪潮会升到 %d 级" % q.stage,Screen.AMBER,16)
	stage_note(host)
	p.spacer(host)
	# The center column already names the terminal. Keep actual blockers and material instructions.
	var repeats_destination:bool = q.active and not q.expired and not terminal and (q.ready or (not home and (q.objective=="deliver" or q.progress>=q.total)))
	if q.active and not q.expired and q.key=="main_2" and q.stock.get("missing",0)>0:
		p.copy(host,"通信站保险箱和城区市场都能找到废料。",Screen.ICE,17)
	elif q.active and not q.expired and q.objective=="deliver" and q.stock.found<q.total:
		p.copy(host,"还缺%s × %d，仓库和背包里的都算。"%[Catalog.item_name(q.target),q.total-q.stock.found],Screen.ICE,17)
	elif q.active and not q.expired and q.progress<q.total and q.objective!="deliver":
		p.copy(host,next_step(q),Screen.ICE,17)
	elif q.reason and not q.done and not q.get("power_blocked",false) and not repeats_destination:
		p.copy(host,q.reason,Danger if q.expired or q.near or terminal else Dim,17)
	if terminal and q.done and q.key=="main_1" and not report.s.quests.active.has("main_2") and not report.s.quests.completed.has("main_2"):
		var available:bool="city" in report.s.world.exploration.unlocked
		p.copy(host,"废弃城区已开放。" if available else "废弃城区明早开放，今天就能接任务。",Screen.ICE,17)
		p.button(host,"查看下一条主线",select.bind("main_2",p.serial),"map",true,true)
	if q.expired or q.done: return
	if report.s.expedition.get("active",false) and q.active:
		if q.progress>=q.total:
			var short:bool=q.stock.get("missing",0)>0
			p.button(host,"先撤离" if short else "查看撤离路线",route.bind(p.serial,true),"map",true,not short)
		elif q.objective=="reach" and q.region==report.s.expedition.map_id:
			p.button(host,"地图指路",route.bind(p.serial,false),"map",true,true)
	if home and q.stock.get("deposit",0)>0:
		p.button(host,"打开背包",open_supplies.bind(p.serial),"warehouse",true,true)
	if terminal:
		var label_text := "确认交付" if q.active else "接取任务"
		var command:String = "deliver" if q.active else "accept"
		p.button(host,label_text,perform.bind(command,p.serial),"approve",q.action==command,true)
	if q.active:
		p.button(host,"放弃任务",ask.bind(true,p.serial),"cancel")

func next_step(q:Dictionary)->String:
	var s:Dictionary=report.s
	if q.objective=="kill":return "还要击败 %d 名感染者，去哪张地图都行。"%(q.total-q.progress)
	if s.expedition.get("active",false):
		if s.expedition.map_id!=q.region:return "目标不在这张地图。去%s才能调查。"%q.area
		return "点下方按钮，在地图上看路线。"
	if s.base.get("combat",false):return "守完夜再出发。"
	if q.region not in s.world.exploration.unlocked:return "%s明早开放。"%q.area if q.key=="main_2" else "%s还没开放。"%q.area
	return "关掉任务页，按 F1 选%s。"%q.area if s.phase=="morning" else "关掉任务页，按 F3 夜探%s。"%q.area

func route(token:int,returning:bool):
	if not ui.presentation.live(token) or abandoning or not report.s.expedition.get("active",false):return
	var chart=ui.actor.arena.hud.navigator
	if selected!=report.describe(current,false,false) or not chart.show_job_route(current,selected.instance,returning):
		ui.refresh()
		ui.feedback.text="路线有变化，请重新选任务。"
		return
	ui.close()

func open_supplies(token:int):
	var p=ui.presentation
	if not p.live(token) or not p.permitted() or selected.stock.get("deposit",0)<=0: return
	var card:={"id":current,"scroll":list.scroll_vertical,"terminal":p.terminal("quest")}
	ui.close()
	open_delivery(selected,return_to_card.bind(card))

func open_delivery(q:Dictionary,resume:Callable):
	var inventory:InventoryPanel=ui.actor.arena.management.inventory_panel
	var token:int=ui.presentation.serial
	var bookmark:={"id":q.id,"instance":q.instance,"key":q.key,"target":q.stock.material,"total":q.stock.required,
		"day":report.s.day,"phase":report.s.phase}
	if not valid_delivery(token,bookmark) or inventory.visible or q.stock.get("deposit",0)<=0: return
	inventory.at_base=true
	inventory.open_panel()
	inventory.presentation.show_delivery(bookmark.target,bookmark.total,resume_supplies.bind(token,bookmark,resume),
		store_supplies.bind(token,bookmark))

func valid_delivery(token:int,bookmark:Dictionary) -> bool:
	if not is_instance_valid(ui) or not ui.is_inside_tree() or ui.get_tree().paused: return false
	var shell=ui.actor.arena.session_context.shell
	if shell.exiting or shell.mounting or shell.mount_queued or shell.arena!=ui.actor.arena: return false
	if ui.presentation.serial!=token or not ui.presentation.permitted(): return false
	var s:Dictionary=report.s
	if s.session.location!="base" or s.day!=bookmark.day or s.phase!=bookmark.phase: return false
	var task:Dictionary=s.quests.active.get(bookmark.id,{})
	return task.get("instance")==bookmark.instance and task.definition==bookmark.key and (task.deadline<=0 or task.deadline>s.day)

func store_supplies(amount:int,token:int,bookmark:Dictionary) -> String:
	if not valid_delivery(token,bookmark): return "任务已变化，请返回重新查看。"
	var stock:=Summary.Guide.supplies(report.s,bookmark.target,bookmark.total)
	if amount<=0 or stock.deposit!=amount: return "物资数量已变化，请重新核对。"
	if not report.inv.store_amount(report.s,bookmark.target,amount): return "仓库放不下，物资仍在背包里。"
	return ""

func resume_supplies(token:int,bookmark:Dictionary,resume:Callable):
	if not valid_delivery(token,bookmark) or ui.actor.arena.session_context.shell.interface_open(): return
	resume.call()

func return_to_card(bookmark:Dictionary):
	# A journal shortcut never grants remote access to the terminal.
	resume_card=bookmark
	ui.open_view("quests",bookmark.terminal and ui.terminal_in_range()=="quest")

func select(id:String, token:int):
	if not ui.presentation.live(token,true): return
	current = id
	abandoning = false
	offset = list.scroll_vertical
	ui.refresh()

func ask(yes:bool, token:int):
	if not ui.presentation.live(token): return
	abandoning = yes
	offset = list.scroll_vertical
	ui.refresh()

func perform(action:String, token:int):
	var p = ui.presentation
	if not p.live(token) or selected.is_empty(): return
	var terminal:bool = p.terminal("quest")
	if selected != report.describe(current, terminal, p.permitted()):
		abandoning = false
		ui.refresh()
		ui.feedback.text = "任务有变化，请重新核对"
		return
	if action == "abandon":
		if not abandoning or not selected.active or selected.expired: return
		abandoning = false
	elif not terminal or selected.action!=action or abandoning:
		return
	offset = list.scroll_vertical
	var previous:int = report.s.progression.get("ui_revision",0)
	ui.quest_action(action,current)
	if report.s.progression.get("ui_revision",0) > previous:
		ui.feedback.text = {"accept":"已接取，开始追踪","deliver":"已交付，奖励已发放","abandon":"已放弃任务"}[action]
