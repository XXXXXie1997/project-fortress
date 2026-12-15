extends "res://scripts/relay/yard_meters.gd"
## Gameplay continues to own all inventory, map discovery and interaction state.
var replaced:=[]
var message:=""
var remaining:=0.

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	regular=Kit.pixel_font()
	strong=Screen.headline()
	hud=arena.hud
	replaced=[hud.label,hud.card,hud.quick,hud.quest_list,hud.weapon_icon,hud.tactical_icon,hud.hint]
	for node in arena.session_context.shell.overlay.get_children():
		if node.get_script()==preload("res://scripts/ui/action_shortcuts.gd"):replaced.append(node)
	for node in replaced:node.modulate.a=0.
	hud.quest_list.set_meta("minimal_hud",true)
	if hud.has_meta("field_meters"):message=arena.message
	hud.set_meta("field_meters",get_instance_id())
	_process(0.)

func _exit_tree():
	if not is_instance_valid(hud) or hud.get_meta("field_meters",0)!=get_instance_id():return
	hud.remove_meta("field_meters")
	if is_instance_valid(hud.quest_list):hud.quest_list.remove_meta("minimal_hud")
	for node in replaced:
		if is_instance_valid(node):node.modulate.a=1.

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
	factor=preload("res://scripts/ui/pixel_layout.gd").ui_scale(get_viewport_rect().size)
	scale=Vector2.ONE*factor
	size=get_viewport_rect().size/factor
	refresh_tasks()
	if message!=arena.message:
		message=arena.message
		remaining=3.3
	remaining=maxf(0.,remaining-dt)
	queue_redraw()

func _draw():
	if not is_instance_valid(arena) or not arena.ready_world or arena.session_context.shell.interface_open() or hud.menu.visible:return
	var hp:Dictionary=arena.state.player.vitals
	var armor:Dictionary=arena.state.items.get(arena.state.player.equipment.armor,{})
	plate(24,24,258,126 if not armor.is_empty() else 94)
	icon("heart",Vector2(36,32))
	caption(Vector2(68,53),"生命",Paper,16,true)
	caption(Vector2(106,53),"%d / %d"%[ceili(hp.hp),hp.max_hp],Paper,20,true,160.,HORIZONTAL_ALIGNMENT_RIGHT)
	bar(41,64,224,hp.hp/hp.max_hp,Red)
	var night:bool=arena.state.expedition.period=="night"
	caption(Vector2(41,99),"第 %d 天    /    %s"%[arena.state.day,"夜探" if night else "白天探索"],Ice if night else Gold,17,true)
	if not armor.is_empty():
		caption(Vector2(41,132),"护甲耐久",Dim)
		caption(Vector2(148,132),str(ceili(armor.durability)),Red if armor.durability<=0 else Paper,16,true,118.,HORIZONTAL_ALIGNMENT_RIGHT)
	if not arena.player.heals.is_empty() or arena.state.player.combat.exhausted:
		plate(24,162,258,38)
		caption(Vector2(40,188),"正在治疗" if not arena.player.heals.is_empty() else "力竭    等待体力恢复",Gold,16,true)
	equipment()
	strip(true)
	tracker()
	if remaining>0. and not message.is_empty():
		plate(350,29,580,42)
		var notice:=message
		if message.begins_with("异常广播已触发"):
			notice="电台里传来急促的呼救，远处有动静。"
		caption(Vector2(358,57),notice,Gold,17,true,564,HORIZONTAL_ALIGNMENT_CENTER)
