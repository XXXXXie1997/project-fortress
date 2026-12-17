extends HBoxContainer
## Choosing a row only shows its effects. The separate action uses the existing save service.
const Screen=preload("res://scripts/relay/screen.gd")
const Layout=preload("res://scripts/relay/blueprints.gd")
const Works=preload("res://scripts/relay/works.gd")
const Danger=Color("ff9b7d")
const Dim=Color("b9c8c3")
const Names={"latest":"回到最后有效存档","morning":"回到当天早晨","plus":"重新开始＋","new":"重新开始"}
const Phases={"morning":"清晨","day":"白天","dusk":"黄昏","night":"夜晚"}
var layout:=Layout.new()
var shell
var buttons:={}
var choice:=""
var text_panel:VBoxContainer
var commit:Button
var revision:=""
var version:Array=[]
var writing:=false

func setup(session):
	shell=session
	add_theme_constant_override("separation",16)
	var left:=layout.plate(self,Vector2(330,450))
	var right:=layout.plate(self,Vector2(592,450))
	var s:Dictionary=shell.coordinator.state
	var ruins:=0
	var living:=0
	for b in s.base.buildings.values():
		if b.durability<=0:ruins+=1
	for resident in s.base.get("residents",[]):
		if resident.hp>0:living+=1
	layout.line(left,"第 %d 夜    /    失守记录"%s.day,Screen.PAPER,21,true)
	layout.line(left,"存活居民 %d    ·    设施废墟 %d"%[living,ruins],Dim,17)
	gap(left)
	var group:=ButtonGroup.new()
	for key in Names:
		var pick:Button=shell.button(Names[key],select.bind(key))
		pick.reparent(left,false)
		pick.toggle_mode=true
		pick.button_group=group
		pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
		pick.custom_minimum_size.y=60
		pick.add_theme_stylebox_override("pressed",Screen.flat(Screen.ICE,Screen.PAPER,14))
		pick.add_theme_stylebox_override("hover_pressed",Screen.flat(Screen.PAPER,Screen.ICE,14))
		pick.add_theme_color_override("font_hover_pressed_color",Screen.INK)
		Works.decorate(pick,key)
		buttons[key]=pick
	text_panel=VBoxContainer.new()
	text_panel.add_theme_constant_override("separation",12)
	right.add_child(text_panel)
	gap(right)
	commit=shell.button("请先选择恢复方式",apply_choice,true)
	commit.reparent(right,false)
	commit.custom_minimum_size.y=50
	Works.decorate(commit,"approve")
	var cancel:Button=shell.button("取消选择    /    Esc",reset)
	cancel.reparent(right,false)
	Works.decorate(cancel,"return")
	reset()

func gap(host:Control):
	var space:=Control.new()
	space.size_flags_vertical=Control.SIZE_EXPAND_FILL
	host.add_child(space)

func caption(message:String,ink:=Dim):
	var label:=Screen.line(text_panel,message,ink,18)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func begin(key:String,heading:String):
	for child in text_panel.get_children():
		text_panel.remove_child(child)
		child.queue_free()
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",14)
	text_panel.add_child(bar)
	Works.badge(bar,Works.icon(key),64)
	layout.line(bar,heading,Screen.PAPER,24,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	commit.disabled=true
	commit.mouse_default_cursor_shape=Control.CURSOR_ARROW
	choice=""
	revision=""

func reset():
	if writing:return
	for b in buttons.values(): b.set_pressed_no_signal(false)
	begin("damage","基地已失守")
	caption("本次守夜结束。最后有效存档和清晨记录仍可尝试读取。",Screen.PAPER)
	caption("想挽回这一天，可以回到早晨。想接手这座基地，选择重新开始＋。")
	caption("先选左侧选项查看影响。确认后才会更改当前存档。",Screen.AMBER)
	commit.text="请先选择恢复方式"
	if is_instance_valid(shell.status): shell.status.text=""

func checkpoint(key:String) -> Dictionary:
	var c=shell.coordinator
	return c.services.restart.restore(c.saver,c.slot,key=="morning")

static func relic_preview(s:Dictionary)->String:
	var count:=0
	var equipped:Array=s.player.equipment.values()
	for item in s.items.values():
		if item.container_id in ["bag","equipment"] or item.id in equipped:count+=1
	if count==0:return "你将空手接任。这一任没留下随身物品。"
	return "你将空手接任。第 %d 任遗物箱有 %d 组物品，清晨按 F3 取回。"%[int(s.run_number),count]

func select(key:String):
	if writing:return
	# A just-finished night can still have its last playable snapshot queued.
	# Restore previews already flush in checkpoint(). Settle the same writes
	# before pinning a version for a replacement, never after confirmation.
	if key in ["plus","new"] and not shell.coordinator.saver.flush().ok:
		reset()
		shell.status.text="失守记录尚未写入，当前残局已保留。请重新选择。"
		return
	begin(key,Names[key])
	shell.status.text=""
	commit.text="确认"+Names[key]
	var s:Dictionary=shell.coordinator.state
	match key:
		"latest","morning":
			var point:=checkpoint(key)
			if not point.ok:
				caption("未能读取这份记录。当前残局仍保留，可以重试或选择其他方式。",Danger)
				commit.text="此记录暂时不可用"
				return
			var target:Dictionary=point.state
			revision=WorldState.encode(target).sha256_text()
			var place:="基地"
			if target.expedition.get("active",false):
				place=shell.coordinator.services.exploration.maps.get(target.expedition.map_id,{}).get("title","野外")
			caption("第 %d 天    /    %s    /    %s"%[target.day,Phases.get(target.phase,""),place],Screen.ICE)
			if point.get("recovered",false):caption("主记录损坏，当前读取的是备份。",Screen.AMBER)
			if key=="morning":
				caption("整个世界一起回到这份清晨记录。此后的探索收获、交易、建设、任务和损失都会撤销。",Screen.PAPER)
			else:
				caption("返回失守前的最后记录，保留当时的物资、损伤与战况。记录之后的变化会撤销。",Screen.PAPER)
				if target.cycle.night.get("mode","")=="rest":
					caption("这份记录正在自动守夜。读入后会立即结算，可能再次失守。",Danger)
				else:
					caption("危险可能仍在，读入后请留意周围。",Screen.AMBER)
		"plus":
			caption("新幸存者接手残局。仓储、科技、幸存居民、已解锁区域和旅行点保留，废墟不会自动修复。",Screen.PAPER)
			caption(relic_preview(s),Screen.ICE)
			caption("收到的信和拓印可在旧档查看。角色成长、任务、天数和威胁重置，未发生的危机清除。")
			caption("野外遗物袋会消失。确认后覆盖当前进度。",Danger)
		"new":
			caption("从第 1 天清晨开始。新角色拿到初始装备和物资，基地恢复初始布局。",Screen.PAPER)
			caption("旧基地、居民、库存、个人成长、任务、交通点和遗物均不继承。")
			caption("将覆盖存档 0%s，无法从这里找回旧进度。"%shell.coordinator.slot.trim_prefix("slot_"),Danger)
	shell.save_notice.hide()
	version=shell.slot_version(shell.coordinator.slot)
	choice=key
	commit.disabled=false
	commit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var fill:=Danger if key in ["new","plus"] else Screen.AMBER
	commit.add_theme_stylebox_override("normal",Screen.flat(fill,Screen.PAPER,14))
	commit.add_theme_stylebox_override("hover",Screen.flat(fill.lightened(.2),Screen.PAPER,14))
	if key=="plus" and s.world.exploration.death_bags.size()>0:
		shell.status.text="本轮仍有 %d 个野外遗物袋。"%s.world.exploration.death_bags.size()

func apply_choice():
	if writing or choice.is_empty() or shell.mounting or shell.mount_queued or not is_visible_in_tree(): return
	var c=shell.coordinator
	if not c.state.cycle.failed or shell.overlay_mode!="failure": return
	if version!=shell.slot_version(c.slot):
		reset()
		shell.status.text="当前存档已变化。请重新选择。"
		return
	if not revision.is_empty():
		var current:=checkpoint(choice)
		if not current.ok or WorldState.encode(current.state).sha256_text()!=revision:
			reset()
			shell.status.text="存档已变化或暂时不可读。请重新选择。"
			return
	writing=true
	commit.disabled=true
	var result:Dictionary=c.failure_choice(choice,int(Time.get_unix_time_from_system()))
	if result.ok:
		shell.save_notice.hide()
		return
	writing=false
	commit.disabled=false
	shell.status.text="恢复未完成，当前残局仍保留。请检查存档目录后重试。"
