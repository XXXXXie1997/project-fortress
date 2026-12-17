extends "res://scripts/relay/yard_meters.gd"
## Gameplay continues to own all inventory, map discovery and interaction state.
var message:=""
var remaining:=0.
var prior_scrap:=-1
var supply_hint:=""
var supply_time:=0.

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
	var key:=[state.day,state.expedition.get("map_id","")]
	for id in active:
		var q:Dictionary=active[id]
		var def:Dictionary=arena.services.quests.config.definitions[q.definition]
		key.append([id,q.definition,q.progress,q.deadline,quantities.get(def.target,0)])
	if key==last_tasks:return
	last_tasks=key
	tasks.clear()
	var chart=hud.navigator
	chart.jobs=Guide.collect(state,arena.services.quests.config.definitions)
	for job in chart.jobs:
		var tag:String="主线" if job.main else "%d天"%job.days
		var hue:=Gold if job.main else (Red if job.days==1 else Ice)
		var progress:String="%d/%d"%[job.amount,job.count]
		if job.done:
			progress="回基地"
			hue=Ice
		elif not job.current:
			progress=Guide.Areas[job.area]
			hue=Dim
		elif job.objective=="reach":
			progress="调查"
		tasks.append({"tag":tag,"color":hue,"title":job.name.trim_prefix("找") if job.done or job.name.length()>6 else job.name,"progress":progress,
			"local":job.current and not job.done})

func _process(dt:float):
	resize_hud()
	visible=arena.ready_world and not arena.session_context.shell.interface_open() and not hud.menu.visible
	if arena.ready_world:
		read_bag()
		var scrap:int=quantities.get("scrap",0)
		if prior_scrap!=scrap:
			supply_hint=""
			if prior_scrap>=0 and scrap>prior_scrap:
				supply_hint=preload("res://scripts/relay/power_plan.gd").pickup(arena.state,arena.session_context.coordinator.services)
				supply_time=3.2
			prior_scrap=scrap
	refresh_tasks()
	if message!=arena.message:
		message=arena.message
		remaining=3.3
	remaining=maxf(0.,remaining-dt)
	if visible and remaining<=0. and not arena.session_context.shell.save_notice.visible:
		supply_time=maxf(0.,supply_time-dt)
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
	elif supply_time>0. and not supply_hint.is_empty() and not arena.session_context.shell.save_notice.visible:
		plate(350,29,580,42)
		caption(Vector2(358,57),supply_hint,Ice,17,true,564,HORIZONTAL_ALIGNMENT_CENTER)
	finish_strip()
