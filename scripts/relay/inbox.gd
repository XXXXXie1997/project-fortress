extends RefCounted
## Drafts live only in the current detail panel. Changing topic or refreshing
## invalidates the confirmation, and the session verifies the reply again.
const Letters = preload("res://scripts/game/session/letters.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")
const Icons := {"bus":"station","clinic":"plans","freight":"relics"}

static func pending(s:Dictionary) -> int:
	var n:=0
	for letter in Letters.inbox(s).values():
		if not letter.has("answer"): n+=1
	return n

# 只统计未寄出、当前确实能生成答复的信件。顺序与收件箱一致。
static func ready_topics(s:Dictionary) -> Array[String]:
	var inbox:=Letters.inbox(s)
	var topics:Array[String]=[]
	for key in Letters.Questions:
		if not inbox.has(key) or inbox[key].has("answer"):continue
		if not Letters.answer(s,key).is_empty():topics.append(key)
	return topics

static func hint(s:Dictionary,topic:String) -> String:
	match topic:
		"bus":
			if Road.has_driver(s):return "以前有人接过这趟车。现在没有林秋的确切消息。"
			return "去城郊的断联公路，听听十七路站牌旁的电台。"
		"clinic":return "去废弃城区的诊所，找找值班表。白天和夜里都能查。"
		"freight":
			if Letters.Sample.taken(s):return "去封锁武器库的装卸区，拓印箱里留下的铭牌。"
			return "去封锁武器库的装卸区。拓印钟上的铭文就够了。"
	return ""

static func select(ui,topic:String,token:int) -> void:
	if not ui.presentation.live(token):return
	ui.presentation.journal.topic=topic
	ui.refresh()

static func draw(ui) -> void:
	var p=ui.presentation
	var inbox:=Letters.inbox(p.state)
	var ready:=ready_topics(p.state)
	var selected:String=p.journal.topic
	if not inbox.has(selected):
		selected=inbox.keys().front()
		for key in Letters.Questions:
			if inbox.has(key) and not inbox[key].has("answer"):
				selected=key
				break
		if not ready.is_empty():selected=ready.front()
		p.journal.topic=selected
	var body:HBoxContainer=p.row(ui.rows,14)
	var list:VBoxContainer=p.layout.plate(body,Vector2(348,454))
	var page:VBoxContainer=p.layout.plate(body,Vector2(758,454))
	var title:="第 %d 任　/　收件箱"%int(p.state.run_number) if p.state.get("run_number",1)>1 else "收件箱"
	p.line(list,title,Screen.PAPER,21,true)
	for key in Letters.Questions:
		if not inbox.has(key):continue
		var letter:Dictionary=inbox[key]
		var sent:=letter.has("answer")
		var known:bool=key in ready
		var state_label:="已寄出" if sent else "暂无消息"
		if known:state_label="可按记录回信" if p.permitted() else "回基地可回信"
		var b:Button=p.button(list,letter.from+"\n"+state_label,select.bind(ui,key,p.serial),Icons[key])
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=92
		b.add_theme_font_size_override("font_size",18)
		b.add_theme_stylebox_override("normal",Screen.flat(Color("215057") if key==selected else Screen.INK,
			Screen.ICE if key==selected else Color("39505c"),14))
		if known:b.add_theme_color_override("font_color",Screen.ICE)
		elif sent and key!=selected:b.add_theme_color_override("font_color",Color("adc3bf"))
	p.spacer(list)
	p.copy(list,"来信不会过期。",Color("adc3bf"),17)
	detail(ui,page,selected,inbox[selected])

static func detail(ui,page:VBoxContainer,topic:String,letter:Dictionary) -> void:
	var p=ui.presentation
	var token:int=p.serial
	var top:HBoxContainer=p.row(page)
	Works.badge(top,Works.icon(Icons[topic]),40)
	var name_label:Label=p.line(top,letter.from,Screen.AMBER,22,true)
	name_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.line(top,"第 %d 天收到"%letter.day).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	p.copy(page,letter.question,Screen.PAPER,21)
	page.add_child(HSeparator.new())
	if letter.has("answer"):
		p.line(page,"第 %d 天已寄出"%letter.sent_day,Screen.ICE,19,true)
		p.copy(page,letter.answer,Screen.PAPER,20)
		return
	var answer:=Letters.answer(p.state,topic)
	var title:Label=p.line(page,"调查方向" if answer.is_empty() else "根据记录可以这样回",Screen.ICE,19,true)
	var summary:Label=p.copy(page,hint(p.state,topic) if answer.is_empty() else answer,Screen.PAPER,19)
	p.spacer(page)
	if not p.permitted():
		p.copy(page,"回到基地后才能寄信。")
		return
	var prompt:="寄出后不能改。"
	if answer.is_empty() and not (topic=="bus" and Road.has_driver(p.state)):
		prompt="可以先去调查，也可以现在回信。"+prompt
	var notice:Label=p.copy(page,prompt,Color("adc3bf"),17)
	var actions:HBoxContainer=p.row(page)
	for response in [answer,Letters.UNKNOWN]:
		if response.is_empty():continue
		var unknown:bool=response==Letters.UNKNOWN
		var choose:=func():
			if not p.live(token) or not actions.is_visible_in_tree() or actions.has_meta("chosen"):return
			actions.set_meta("chosen",true)
			actions.hide()
			title.text="即将寄出"
			summary.text=response
			notice.text="每封信只能回复一次。寄出后不能改。"
			notice.add_theme_color_override("font_color",Screen.AMBER)
			var confirm:HBoxContainer=p.row(page)
			# Keep the final action away from both possible first clicks.
			confirm.alignment=BoxContainer.ALIGNMENT_END
			p.button(confirm,"暂缓",select.bind(ui,topic,token),"return")
			p.button(confirm,"确认寄出",send.bind(ui,topic,response,token),"approve",true,true)
		p.button(actions,"尚不清楚，照实说" if unknown else "按记录回信",choose,"receipt" if unknown else "approve",true,not unknown)

static func send(ui,topic:String,text:String,token:int) -> void:
	var p=ui.presentation
	if not p.live(token) or not p.permitted() or p.journal.topic!=topic:return
	var coordinator=ui.actor.arena.session_context.coordinator
	var result:Dictionary=coordinator.commit_story(func(s):return Letters.send(s,topic,text))
	ui.refresh()
	if result.ok:
		ui.feedback.text="回信已寄出"
	elif result.get("reason")=="save":
		ui.feedback.text="保存失败，信没寄出。请重新回信。"
	else:
		ui.feedback.text="未寄出，请重新核对记录。"
