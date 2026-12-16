extends RefCounted
## Optional journal tab. Readouts use current facts, never a copied inventory.
const Succession = preload("res://scripts/game/session/succession.gd")
const Letters = preload("res://scripts/game/session/letters.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
const People = preload("res://scripts/game/session/resident_memories.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")

static func available(s:Dictionary) -> bool:
	return s.world.has("handover") or s.world.has("archives") or not s.world.get("story",{}).is_empty()

static func notes(s:Dictionary) -> Array:
	var result := []
	if s.world.has("handover"):
		result.append(["relics","第 %d 任　/　接任首日交接条" % s.run_number,s.world.handover])
	var story:Dictionary = s.world.get("story",{})
	for signal_data in story.get("bulletins",{}).values():
		result.append(["station","第 %d 夜收录　/　%s" % [signal_data.day,signal_data.title],signal_data.body])
	for survey in story.get("surveys",{}).values():
		result.append(["plans",survey.title,survey.body])
	if story.has("freight"):
		result.append(["relics","装卸区　/　报站钟",preload("res://scripts/game/session/freight_sample.gd").note(s)])
	if story.has("clinic"):
		result.append(["plans","停电诊所　/　夜班换页",preload("res://scripts/game/session/field_records.gd").clinic_note(story.clinic)])
	if not Road.bus(s).is_empty():
		result.append(["station","十七路　/　终点站",Road.description(s)])
	for key in People.Stories:
		var detail := People.text(s,key)
		if detail.is_empty(): continue
		var record:Dictionary = People.Stories[key]
		result.append(["resident",record.name+"　/　"+record.object,detail])
	result.append_array(Succession.pages(s))
	return result

static func draw(ui) -> void:
	var p = ui.presentation
	var board := ScrollContainer.new()
	board.custom_minimum_size = Vector2(1112,500)
	board.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board.follow_focus = true
	ui.rows.add_child(board)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",12)
	board.add_child(stack)
	for topic in Letters.inbox(p.state):
		letter_card(ui,stack,topic)
	for row in notes(p.state):
		var page:VBoxContainer = p.layout.plate(stack,Vector2(1080,106))
		var bar:HBoxContainer = p.row(page)
		Works.badge(bar,Works.icon(row[0]),32)
		p.line(bar,row[1],Screen.ICE,19,true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.copy(page,row[2],Screen.PAPER,18)

static func letter_card(ui,stack:VBoxContainer,topic:String) -> void:
	var p = ui.presentation
	var letter:Dictionary = Letters.inbox(p.state)[topic]
	var page:VBoxContainer = p.layout.plate(stack,Vector2(1080,112))
	p.line(page,letter.from+"　/　"+("已回复" if letter.has("answer") else "来信"),Screen.AMBER,19,true)
	p.copy(page,letter.question,Screen.PAPER,18)
	if letter.has("answer"):
		p.copy(page,"第 %d 天寄出　%s" % [letter.sent_day,letter.answer],Screen.ICE,17)
		return
	if not p.permitted():
		p.copy(page,"返回基地后可以回信。")
		return
	var answer := Letters.answer(p.state,topic)
	var hint := "先去调查，或如实答复。"
	if not answer.is_empty(): hint = "可答　"+answer
	var summary:Label = p.copy(page,hint,Screen.ICE)
	var options:HBoxContainer = p.row(page)
	var confirm:HBoxContainer = p.row(page)
	confirm.hide()
	for response in [answer,Letters.UNKNOWN]:
		if response.is_empty(): continue
		var title := "尚不清楚" if response==Letters.UNKNOWN else "按记录回信"
		var choose := func():
			if not p.live(p.serial) or not options.is_visible_in_tree(): return
			summary.text = "将寄出　"+response
			options.hide()
			confirm.show()
			for old in confirm.get_children():
				confirm.remove_child(old)
				old.queue_free()
			p.button(confirm,"确认寄出",send_reply.bind(ui,topic,response,p.serial,confirm),"approve",true,true)
			p.button(confirm,"暂缓",func():
				summary.text=hint
				confirm.hide()
				options.show(),"return")
		p.button(options,title,choose,"receipt")

static func send_reply(ui, topic:String, text:String, token:int, confirm:Control) -> void:
	if not is_instance_valid(confirm) or not confirm.is_visible_in_tree(): return
	if not ui.presentation.live(token) or not ui.presentation.permitted(): return
	var coordinator = ui.actor.arena.session_context.coordinator
	var result:Dictionary = coordinator.commit_story(func(s): return Letters.send(s,topic,text))
	ui.refresh()
	ui.feedback.text = "回信已寄出" if result.ok else "未能寄出，请核对记录和存档。"
