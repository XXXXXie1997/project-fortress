extends HBoxContainer
## 出发页只切换角色原有的充电状态。手动转移和仓库无线补电仍由角色物理帧结算。
const LoadView=preload("res://scripts/relay/departure_load.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Works=preload("res://scripts/relay/works.gd")
const Art=preload("res://scripts/relay/supplies.gd")
var shell
var weapon_id:String
var battery_ids:Array[String]=[]
var title:String
var gauge:Label
var cells:Label
var action:Button
var locate:Button
var warning:Label
var alternatives:Dictionary={}

static func populate(parent:VBoxContainer,host):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var gear:=new()
	parent.add_child(gear)
	gear.setup(host)

func setup(host):
	shell=host
	var actor=shell.arena.player
	var weapon:Dictionary=actor.item()
	weapon_id=weapon.get("id","")
	# 打开背包会离开此页。仅缓存实例 ID，读取时以事务提交后的物品为准。
	for cell in shell.arena.inventory.items_in(shell.coordinator.state,"bag"):
		if cell.get("is_battery",false):battery_ids.append(cell.id)
	title=preload("res://scripts/content/catalog.gd").item_name(weapon.definition_id) if not weapon.is_empty() else "空槽位"
	add_theme_constant_override("separation",10)
	if not weapon.is_empty():Works.badge(self,Art.icon(weapon.definition_id),40)
	gauge=Screen.line(self,title,Screen.PAPER,18)
	gauge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Works.badge(self,Art.icon("battery_basic"),32)
	cells=Screen.line(self,"",Screen.ICE,18)
	cells.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cells.mouse_filter=Control.MOUSE_FILTER_STOP
	cells.tooltip_text="背包里所有电池的剩余电量"
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_child(spacer)
	if weapon.get("capacity",0)>0 and weapon.durability>0:
		action=shell.button("R  充电",toggle)
		action.name="ChargeWeapon"
		action.reparent(self,false)
		Screen.style_button(action,false,true)
		preload("res://scripts/relay/field_desk.gd").button(action)
		action.custom_minimum_size.x=104
		action.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		locate=shell.button("定位仓库",show_station)
		locate.reparent(self,false)
		Screen.style_button(locate,false,true)
		preload("res://scripts/relay/field_desk.gd").button(locate)
		locate.custom_minimum_size=action.custom_minimum_size
		locate.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		locate.tooltip_text="在基地地图上标出仓库能源站"
	LoadView.bag_row(self,shell.arena)
	var advice:=LoadView.preparation(shell.arena,battery_energy())
	if advice.has("location"):
		var open:Button=shell.button(advice.tip,open_gear.bind(advice))
		open.reparent(get_parent(),false)
		Works.decorate(open,"relics" if advice.location.begins_with("relics_") else "loot")
	else:
		var bar:=HBoxContainer.new()
		get_parent().add_child(bar)
		var spec:Dictionary=shell.arena.weapons.get(weapon.get("definition_id",""),{})
		if advice.has("tip") or (action!=null and spec.get("kind")=="ranged" and spec.energy_cost>0):
			warning=Screen.line(bar,advice.get("tip",""),Screen.AMBER,17)
			warning.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		else:
			Screen.line(bar,"切换武器",Screen.PAPER,17).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var gap:=Control.new()
		gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.add_child(gap)
		for offset in [-1,1]:add_alternative(bar,offset)
		bar.visible=warning!=null or not alternatives.is_empty()
	refresh()

func open_gear(advice:Dictionary):
	if not active() or shell.writing:return
	var current:=LoadView.preparation(shell.arena,battery_energy())
	if current!=advice:
		populate(get_parent(),shell)
		return
	shell.prepare_gear(advice.location,advice.weapon)

func alternate(offset:int)->Dictionary:
	var state:Dictionary=shell.coordinator.state
	var slot:=posmod(int(shell.arena.player.slot)-1+offset,3)+1
	return state.items.get(state.player.equipment["weapon_%d"%slot],{})

func add_alternative(bar:HBoxContainer,offset:int):
	var item:=alternate(offset)
	if item.get("durability",0)<=0:return
	var key:=OS.get_keycode_string(InputBindings.KEYS.weapon_next if offset==1 else InputBindings.KEYS.weapon_previous)
	var label:=preload("res://scripts/content/catalog.gd").item_name(item.definition_id)
	var pick:Button=shell.button(key+"  "+label,swap.bind(offset))
	pick.reparent(bar,false)
	pick.name="Swap"+key
	Screen.style_button(pick,false,true)
	preload("res://scripts/relay/field_desk.gd").button(pick)
	pick.icon=Art.icon(item.definition_id)
	pick.add_theme_constant_override("icon_max_width",28)
	pick.set_meta("weapon",item.id)
	alternatives[offset]=pick

func swap(offset:int):
	if not active() or shell.writing or not alternatives.has(offset):return
	var item:=alternate(offset)
	var actor=shell.arena.player
	if item.get("durability",0)<=0 or item.id!=alternatives[offset].get_meta("weapon"):return
	if not actor.selected_charge_target.is_empty():return
	actor.cycle_weapon(offset)
	populate(get_parent(),shell)

func battery_energy()->float:
	var energy:=0.
	for id in battery_ids:
		var item:Dictionary=shell.coordinator.state.items.get(id,{})
		if item.get("container_id")=="bag":energy+=item.energy
	return energy

func active()->bool:
	return is_visible_in_tree() and not shell.exiting and not shell.mounting and not shell.mount_queued and not get_tree().paused and shell.coordinator.state.session.location=="base" and shell.arena.player.item().get("id","")==weapon_id

func _process(_delta:float):
	if active():refresh()

func refresh():
	var actor=shell.arena.player
	var weapon:Dictionary=actor.item()
	var energy:=battery_energy()
	cells.text=LoadView.amount(energy)
	if weapon.get("capacity",0)>0:
		gauge.text="%s  %s / %s"%[title,LoadView.amount(weapon.energy),LoadView.amount(weapon.capacity)]
	var manual:bool=not actor.selected_charge_target.is_empty()
	for offset in alternatives:
		var pick:Button=alternatives[offset]
		var spare:=alternate(offset)
		pick.disabled=manual or spare.get("durability",0)<=0 or spare.id!=pick.get_meta("weapon")
		var low:=not pick.disabled and LoadView.deficit(shell.arena,spare)>0
		pick.tooltip_text="背包指定充电中" if manual else ("换上后需要充电" if low else "换到这把武器")
		var color:=Screen.AMBER if low else Screen.PAPER
		if pick.get_theme_color("font_color")!=color:pick.add_theme_color_override("font_color",color)
	if action==null:return
	var busy:bool=shell.coordinator.state.player.combat.charging
	var full:bool=weapon.energy>=weapon.capacity
	locate.visible=not busy and not manual and energy<=0 and LoadView.needs_station(shell.arena,energy)
	action.visible=not locate.visible
	action.disabled=manual or (not busy and (full or energy<=0 or weapon.durability<=0))
	if manual:action.text="背包充电中"
	elif busy:action.text="R  停止"
	elif full:action.text="已充满"
	elif energy<=0:action.text="电池没电"
	else:action.text="R  充电"
	action.tooltip_text="正在按背包设置充电" if manual else ("停止充电" if busy else "用背包电池给当前武器充电")
	if warning!=null:
		var ready:=LoadView.deficit(shell.arena,weapon)<=0
		if ready:
			var cost:float=shell.arena.weapons[weapon.definition_id].energy_cost
			warning.text=("充电中　·　" if busy and not manual else "")+"当前电量够开 %d 枪"%floori(weapon.energy/cost)
		elif manual:warning.text="正在按背包设置充电"
		elif busy:warning.text="正在充电…"
		else:warning.text=LoadView.preparation(shell.arena,energy).get("tip","")
		var tint:=Screen.ICE if ready else Screen.AMBER
		if warning.get_theme_color("font_color")!=tint:warning.add_theme_color_override("font_color",tint)

func show_station():
	if not active() or shell.writing:return
	refresh()
	if not locate.visible or not is_instance_valid(shell.arena.hud.navigator):return
	shell.cancel_overlay()
	shell.arena.hud.navigator.locate_station()

func toggle():
	if not active() or shell.writing:return
	refresh()
	if action.disabled:return
	shell.arena.player.toggle_weapon_charge()
	refresh()

func _input(event:InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo or not active():return
	if action!=null and event.is_action_pressed("charge"):
		get_viewport().set_input_as_handled()
		toggle()
	elif event.is_action_pressed("weapon_next") or event.is_action_pressed("weapon_previous"):
		get_viewport().set_input_as_handled()
		swap(1 if event.is_action_pressed("weapon_next") else -1)
