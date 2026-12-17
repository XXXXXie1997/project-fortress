extends RefCounted
## The handover is a dated snapshot. Only the ordinary base inventory
## screen can show current contents or move an item.
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const CURRENT:="current"

static func choose(ui,key:String,token:int):
	if not ui.presentation.live(token):return
	ui.presentation.journal.archive=key
	ui.refresh()

static func open_storage(ui,token:int):
	var p=ui.presentation
	if not p.live(token) or not p.permitted() or p.journal.archive!=CURRENT:return
	var shell=ui.actor.arena.session_context.shell
	if shell.mounting or shell.mount_queued or shell.exiting or shell.writing:return
	if p.state.session.location!="base" or p.state.phase not in ["morning","dusk"]:return
	ui.close()
	shell.show_base_containers()

static func scroll(parent:Control)->VBoxContainer:
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus=true
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(scroller)
	var stack:=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",12)
	scroller.add_child(stack)
	return stack

static func draw(ui):
	var p=ui.presentation
	var s:Dictionary=p.state
	var archives:Dictionary=s.world.get("archives",{})
	var keys:=archives.keys()
	keys.sort_custom(func(a,b):return int(a)>int(b))
	if s.world.has("handover"):keys.push_front(CURRENT)
	if keys.is_empty():return
	if not keys.has(p.journal.archive):p.journal.archive=keys.front()
	var current:String=p.journal.archive
	var body:HBoxContainer=p.row(ui.rows,14)
	var nav:VBoxContainer=p.layout.plate(body,Vector2(276,454))
	var page:VBoxContainer=p.layout.plate(body,Vector2(830,454))
	p.line(nav,"交接与旧档",Screen.PAPER,21,true)
	var list:=scroll(nav)
	var chosen:Button
	for key in keys:
		var title:String="本任交接条" if key==CURRENT else "第 %s 任　·　%d 页"%[key,archives[key].size()]
		var pick:Button=p.button(list,title,choose.bind(ui,key,p.serial),"relics" if key==CURRENT else "receipt")
		pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if key==current:
			chosen=pick
			pick.add_theme_stylebox_override("normal",Screen.flat(Color("215057"),Screen.ICE,12))
	list.get_parent().ensure_control_visible.call_deferred(chosen)
	if current==CURRENT:
		p.line(page,"第 %d 任　/　接手那天"%int(s.run_number),Screen.ICE,22,true)
		p.copy(page,"这里记的是交接时的情况。现在还剩什么，以箱子里为准。")
		var entries:=scroll(page)
		for line in str(s.world.handover).split("\n",false):
			var pair:=line.split("　",true,1)
			if pair.size()==2:p.line(entries,pair[0],Screen.AMBER,18,true)
			p.copy(entries,pair[-1],Screen.PAPER,18)
		if p.permitted():
			p.button(page,"查看遗物与地面箱",open_storage.bind(ui,p.serial),"relics")
		else:p.copy(page,"回到基地后可以查看遗物箱。")
		return
	p.line(page,"第 %s 任　/　旧档"%current,Screen.ICE,22,true)
	p.copy(page,"旧档只能翻阅。旧信不用回，旧拓印不算本任的调查记录。")
	var stack:=scroll(page)
	for row in archives[current]:
		var bar:HBoxContainer=p.row(stack)
		Works.badge(bar,Works.icon(row[0]),32)
		p.line(bar,row[1],Screen.AMBER,18,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		p.copy(stack,row[2],Screen.PAPER,18)
