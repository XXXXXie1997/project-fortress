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

const Sections := {
	"mail":["来信","receipt"], "field":["调查记录","plans"], "people":["居民","resident"],
	"radio":["夜间收录","station"], "past":["交接与旧档","relics"]
}

static func sections(s:Dictionary) -> Dictionary:
	var groups := {"mail":Letters.inbox(s).keys(),"field":[],"people":[],"radio":[],"past":[]}
	if s.world.has("handover"):
		groups.past.append(["relics","第 %d 任　/　接任首日交接条" % s.run_number,s.world.handover])
	var story:Dictionary = s.world.get("story",{})
	for signal_data in story.get("bulletins",{}).values():
		groups.radio.append(["station","第 %d 夜收录　/　%s" % [signal_data.day,signal_data.title],signal_data.body,signal_data.day])
	groups.radio.sort_custom(func(a,b):return a[3]>b[3])
	for survey in story.get("surveys",{}).values():
		groups.field.append(["plans",survey.title,survey.body])
	if story.has("freight"):
		groups.field.append(["relics","装卸区　/　报站钟",preload("res://scripts/game/session/freight_sample.gd").note(s)])
	if story.has("clinic"):
		groups.field.append(["plans","停电诊所　/　值班表",preload("res://scripts/game/session/field_records.gd").clinic_note(story.clinic)])
	if not Road.bus(s).is_empty():
		groups.field.append(["station","十七路　/　终点站",Road.description(s)])
	for key in People.Stories:
		var detail := People.text(s,key)
		if detail.is_empty(): continue
		var record:Dictionary = People.Stories[key]
		groups.people.append(["resident",record.name+"　/　"+record.object,detail,key])
	groups.past.append_array(Succession.pages(s))
	return groups

static func notes(s:Dictionary) -> Array:
	var groups := sections(s)
	var result := []
	for key in ["past","radio","field","people"]:
		for row in groups[key]: result.append(row.slice(0,3))
	return result

static func start_section(s:Dictionary,groups:Dictionary) -> String:
	if s.get("expedition",{}).get("active",false) and not groups.field.is_empty():return "field"
	for letter in Letters.inbox(s).values():
		if not letter.has("answer"):return "mail"
	if s.day==1 and s.world.has("handover"):return "past"
	if People.watch_count(s,s.day-1)>0:return "people"
	if not groups.radio.is_empty() and groups.radio.front()[3]==s.day-1:return "radio"
	for key in ["field","people","radio","past","mail"]:
		if not groups[key].is_empty():return key
	return ""

static func select(ui,key:String,token:int) -> void:
	if not ui.presentation.live(token):return
	ui.presentation.journal.section=key
	ui.refresh()

static func draw(ui) -> void:
	var p = ui.presentation
	var groups := sections(p.state)
	var current:String = p.journal.section
	if groups.get(current,[]).is_empty():
		current=start_section(p.state,groups)
		p.journal.section=current
	if current.is_empty():
		p.copy(ui.rows,"还没有记录。")
		return
	var tabs:HBoxContainer=p.row(ui.rows,8)
	for key in Sections:
		if groups[key].is_empty():continue
		var title:String=Sections[key][0]+"   "+str(groups[key].size())
		var tab:Button=p.button(tabs,title,select.bind(ui,key,p.serial),Sections[key][1])
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if key==current:
			tab.add_theme_stylebox_override("normal",Screen.flat(Color("215057"),Screen.ICE,12,SIDE_BOTTOM))
			tab.add_theme_color_override("font_color",Screen.ICE)
	var board := ScrollContainer.new()
	board.custom_minimum_size = Vector2(1112,454)
	board.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board.follow_focus = true
	ui.rows.add_child(board)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",10)
	board.add_child(stack)
	for row in groups[current]:
		if current=="mail":
			letter_card(ui,stack,row)
			continue
		if current=="people":
			resident_card(ui,stack,row)
			continue
		var page:VBoxContainer = p.layout.plate(stack,Vector2(1080,106))
		var bar:HBoxContainer = p.row(page)
		Works.badge(bar,Works.icon(row[0]),32)
		p.line(bar,row[1],Screen.ICE,19,true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.copy(page,row[2],Screen.PAPER,18)

static func resident_card(ui,stack:VBoxContainer,row:Array) -> void:
	var p=ui.presentation
	var key:String=row[3]
	var person:Dictionary=People.records(p.state)[key]
	var status:=People.state_of(p.state,person)
	var page:VBoxContainer=p.layout.plate(stack,Vector2(1080,138))
	var bar:HBoxContainer=p.row(page,22)
	keepsake_view(bar,key)
	var lines:=VBoxContainer.new()
	lines.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(lines)
	var title:HBoxContainer=p.row(lines)
	var name_label:Label=p.line(title,row[1],Screen.PAPER,20,true)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var state_label:String={"alive":"在基地","left":"已离队","dead":"已阵亡"}[status]
	p.line(title,state_label,Screen.ICE if status=="alive" else Screen.AMBER,17,true)
	p.copy(lines,row[2],Screen.PAPER,18)

static func keepsake_view(host:Control,key:String) -> void:
	var view:=SubViewport.new()
	view.size=Vector2i(112,104)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	host.add_child(view)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=.64 if key=="plate" else .56
	view.add_child(cam)
	cam.position=Vector3(.39,.20,1.4)
	cam.look_at(Vector3.ZERO)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-25,-35,0)
	light.light_color=Color("ffe3bb")
	light.light_energy=1.55
	view.add_child(light)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0e202a")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c0d6e2")
	env.ambient_light_energy=.69
	cam.environment=env
	var model:=Node3D.new()
	view.add_child(model)
	preload("res://scripts/relay/story_props.gd").keepsake(model,key)
	var tx:=TextureRect.new()
	tx.texture=view.get_texture()
	tx.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	tx.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	tx.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(tx)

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
