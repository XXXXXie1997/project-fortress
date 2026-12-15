extends "res://scripts/relay/yard_meters.gd"
## Gameplay continues to own all inventory, map discovery and interaction state.
var message:=""
var remaining:=0.

func _ready():
	connect_overlay()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	regular=Kit.pixel_font()
	strong=Screen.headline()
	hud=arena.hud
	if hud.has_meta("field_meters"):message=arena.message
	hud.set_meta("field_meters",get_instance_id())
	_process(0.)

func _exit_tree():
	if not is_instance_valid(hud) or hud.get_meta("field_meters",0)!=get_instance_id():return
	hud.remove_meta("field_meters")

func refresh_tasks():
	var state:Dictionary=arena.state
	var active:Dictionary=state.quests.active
	var key:=[state.day]
	for id in active:key.append([id,active[id].progress,active[id].deadline])
	if key==last_tasks:return
	last_tasks=key
	tasks.clear()
	for id in active:
		var q:Dictionary=arena.services.quests.status(state,id)
		var d:Dictionary=q.definition_data
		var main:bool=d.kind=="main"
		var tag:="主线" if main else "%d天"%q.days_remaining
		var progress:="%d/%d"%[mini(int(q.progress),int(d.count)),d.count]
		if d.objective=="deliver":progress="返站"
		tasks.append({"main":main,"tag":tag,"color":Gold if main else (Red if q.near_deadline else Dim),
			"title":Quests.title(q.definition),"progress":progress,"order":int(q.instance)})
	tasks.sort_custom(func(a,b):return a.main if a.main!=b.main else a.order<b.order)

func _process(dt:float):
	resize_hud()
	visible=arena.ready_world and not arena.session_context.shell.interface_open() and not hud.menu.visible
	if visible:read_bag()
	refresh_tasks()
	if message!=arena.message:
		message=arena.message
		remaining=3.3
	remaining=maxf(0.,remaining-dt)
	queue_redraw()

func _draw():
	if not is_instance_valid(arena) or not arena.ready_world or arena.session_context.shell.interface_open() or hud.menu.visible:return
	start_strip()
	vitals(true)
	equipment()
	strip(true)
	tracker()
	if remaining>0. and not message.is_empty() and not arena.session_context.shell.save_notice.visible:
		plate(350,29,580,42)
		var notice:=message
		if message.begins_with("异常广播已触发"):
			notice="电台里传来急促的呼救，远处有动静。"
		caption(Vector2(358,57),notice,Gold,17,true,564,HORIZONTAL_ALIGNMENT_CENTER)
	finish_strip()
