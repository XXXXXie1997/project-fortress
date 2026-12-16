extends RefCounted
const Sample = preload("res://scripts/game/session/freight_sample.gd")
const Dialog = preload("res://scripts/game/session/road_dialog.gd")
const Works = preload("res://scripts/relay/works.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Icons = preload("res://scripts/relay/supplies.gd")

static func show_sample(shell) -> void:
	var s:Dictionary = shell.coordinator.state
	var inv:InventoryService = shell.coordinator.services.inventory
	shell.overlay_mode = "stage"
	shell.clear("装卸区　/　回家的最后四格")
	if not Sample.entry(s).is_empty():
		Dialog.line(shell,Sample.note(s),Screen.ICE)
		Works.decorate(shell.button("离开",shell.cancel_overlay),"return")
		return
	var already:bool = s.world.get("clock_taken",false) or s.unique_items.has(Sample.ITEM)
	if already:
		Dialog.line(shell,"箱里只剩一块铭牌。"+Sample.location(s))
	else:
		Works.badge(shell.rows,Icons.icon(Sample.ITEM),68)
		var d:Dictionary = inv.definitions[Sample.ITEM]
		Dialog.line(shell,"报站钟样机　/　%d × %d 格　·　%.1f kg" % [d.size[0],d.size[1],d.weight],Screen.ICE)
		Dialog.line(shell,"带走后入库陈列。倒下时会掉进遗物袋。")
		var quote := Sample.decision(s.duplicate(true),inv,"take")
		var button:Button = shell.button("带走样机",commit.bind(shell,"take",shell.arena,s.expedition.id))
		button.disabled = not quote.ok
		Works.decorate(button,"pick")
		if not quote.ok:
			Dialog.line(shell,"背包负重不足" if quote.reason=="weight" else "背包需要连续四格（2 × 2）",Screen.AMBER)
	Dialog.line(shell,"只拓印也能读到铭文。选定后不再取走原件。")
	Works.decorate(shell.button("只拓印铭牌",commit.bind(shell,"rub",shell.arena,s.expedition.id)),"receipt")
	Works.decorate(shell.button("暂时离开",shell.cancel_overlay),"return")
	shell.message_line()

static func commit(shell,route:String,world:Node,trip:int) -> void:
	if not is_instance_valid(world) or shell.arena!=world or shell.mounting or shell.mount_queued: return
	var c = shell.coordinator
	if not shell.panel.visible or shell.overlay_mode!="stage" or c.state.expedition.get("id",-1)!=trip: return
	if world.nearby().get("id")!=Sample.POINT:
		shell.status.text = "请靠近样品再试。"
		return
	var result:Dictionary = c.commit_story(func(t): return Sample.decision(t,c.services.inventory,route))
	if result.ok: show_sample(shell)
	else: shell.status.text = "未能保存选择。请核对背包和存档后重试。"
