extends RefCounted
const Sample = preload("res://scripts/game/session/freight_sample.gd")
const Dialog = preload("res://scripts/game/session/road_dialog.gd")
const Works = preload("res://scripts/relay/works.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Space = preload("res://scripts/relay/sample_space.gd")

static func show_sample(shell) -> void:
	var s:Dictionary = shell.coordinator.state
	shell.overlay_mode = "stage"
	shell.clear("装卸区　/　回家的最后四格")
	if not Sample.entry(s).is_empty():
		Dialog.line(shell,Sample.note(s),Screen.ICE)
		Dialog.line(shell,"离开后按 J，选「站务簿」就能重读铭文。")
		Works.decorate(shell.button("离开",shell.cancel_overlay),"return")
		return
	var already:bool = s.world.get("clock_taken",false) or s.unique_items.has(Sample.ITEM)
	if already:
		Dialog.line(shell,"箱里只剩一块铭牌。"+Sample.location(s))
	else:
		var space:=Space.new()
		var ready:=space.setup(shell)
		Dialog.line(shell,"存进仓库就能展出。倒下时会掉进遗物袋。")
		var button:Button = shell.button("带走样机",commit.bind(shell,"take",shell.arena,s.expedition.id))
		button.disabled = not ready
		Works.decorate(button,"pick")
		if not ready:
			Works.decorate(shell.button("整理背包",repack.bind(shell,shell.arena,s.expedition.id)),"move")
	Dialog.line(shell,"拓印不占背包，也能读铭文。选了就不能再拿走钟。" if not already else "可以把铭文拓下来，不占背包。")
	Works.decorate(shell.button("只拓印铭牌",commit.bind(shell,"rub",shell.arena,s.expedition.id)),"receipt")
	Works.decorate(shell.button("暂时离开",shell.cancel_overlay),"return")
	shell.message_line()

static func valid(shell,world:Node,trip:int) -> bool:
	if not is_instance_valid(world) or shell.arena!=world or shell.mounting or shell.mount_queued: return false
	var c = shell.coordinator
	if not shell.panel.visible or shell.overlay_mode!="stage" or c.state.expedition.get("id",-1)!=trip: return false
	if world.nearby().get("id")!=Sample.POINT:
		shell.status.text = "请靠近样品再试。"
		return false
	return true

static func repack(shell,world:Node,trip:int) -> void:
	if not valid(shell,world,trip) or not Sample.entry(shell.coordinator.state).is_empty():return
	shell.cancel_overlay()
	world.hud.open_inventory()
	var view=world.hud.inventory_panel.presentation
	if view!=null:view.show_packing_goal(Space.assess)

static func commit(shell,route:String,world:Node,trip:int) -> void:
	if not valid(shell,world,trip):return
	var c=shell.coordinator
	var result:Dictionary = c.commit_story(func(t): return Sample.decision(t,c.services.inventory,route))
	if result.ok or result.get("reason","") in ["weight","space","taken","resolved"]:
		show_sample(shell)
	else: shell.status.text = "没能保存，选择还没生效。请重试。"
