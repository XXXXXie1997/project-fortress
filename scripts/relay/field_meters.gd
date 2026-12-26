extends "res://scripts/relay/yard_meters.gd"
## Gameplay continues to own all inventory, map discovery and interaction state.
var message:=""
var remaining:=0.
var prior_scrap:=-1
var supply_hint:=""
var supply_time:=0.

func _ready():
	rig.lens=OS.is_debug_build() and "hud-b" in OS.get_cmdline_user_args()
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

# 任务说明已给出公寓和通信站。只引导到楼内公共区域，不标出藏钥匙的容器。
func communication_step(job:Dictionary,has_key:bool):
	var box:Dictionary=arena.exploration.box(arena.state,"apartment_key")
	var search:bool=not has_key and not box.is_empty() and arena.inventory.count(arena.state,"city_key",box.container_id)>0
	for room in arena.logical_catalog.city.rooms:
		if search and room.id=="apartments":
			job.step_point=arena.projection.logical_to_world(arena.geometry.rect(room.rect).get_center())
			job.step_title="去公寓找钥匙"
		elif not search and room.id=="radio":
			var door:Rect2=arena.geometry.rect(room.door)
			# 门有碰撞，目标放在门外、允许按 F 的位置。
			job.step_point=arena.projection.logical_to_world(door.get_center()+Vector2(0,36))
			job.step_title="去通信站开门" if has_key else "带钥匙去开门"

func refresh_tasks():
	var state:Dictionary=arena.state
	var active:Dictionary=state.quests.active
	var key:=[state.day,state.expedition.get("map_id","")]
	for id in active:
		var q:Dictionary=active[id]
		var def:Dictionary=arena.services.quests.config.definitions[q.definition]
		key.append([id,q.instance,q.definition,q.progress,q.deadline,quantities.get(def.target,0)])
		for material in def.materials:key.append(quantities.get(material,0))
	var locked:bool=state.expedition.get("map_id","")=="city" and arena.ready_world and arena.geometry.doors.has("radio")
	var has_key:bool=quantities.get("city_key",0)>0
	key.append([locked,has_key])
	if key==last_tasks:return
	last_tasks=key
	tasks.clear()
	var chart=hud.navigator
	chart.jobs=Guide.collect(state,arena.services.quests.config.definitions)
	for job in chart.jobs:
		if locked and job.current and not job.done and job.target=="map_2_transmitter":
			communication_step(job,has_key)
		var tag:String="主线" if job.main else "%d天"%job.days
		var hue:=Gold if job.main else (Red if job.days==1 else Ice)
		var progress:String="%d/%d"%[job.amount,job.count]
		var title:String=job.get("step_title",job.name.trim_prefix("找") if job.done or job.name.length()>6 else job.name)
		if job.done and job.stock.get("missing",0)>0:
			title="找"+Catalog.item_name(job.stock.material)
			progress="缺%d"%job.stock.missing
		elif job.done:
			if job.deposit>0:title=Catalog.item_name(job.stock.material)
			progress="带回去" if job.deposit>0 else "回基地"
			hue=Ice
		elif not job.current:
			progress=Guide.Areas[job.area]
			hue=Dim
		elif job.objective=="reach":
			progress="调查"
		tasks.append({"tag":tag,"color":hue,"title":title,"progress":progress,
			"local":job.current and not job.done})

func _process(dt:float):
	resize_hud()
	visible=arena.ready_world and not arena.session_context.shell.interface_open() and not hud.menu.visible
	if arena.ready_world:
		rig.tick(dt,arena.player.item())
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
	rig.vitals(self)
	rig.equipment(self)
	rig.belt(self)
	rig.mission(self)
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
