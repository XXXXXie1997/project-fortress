extends RefCounted
const Road = preload("res://scripts/game/session/road_story.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")

static func line(shell, text:String, tint:Color=Screen.PAPER) -> void:
	var label := Screen.line(shell.rows,text,tint,18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 442

static func show_radio(shell, confirm:=false) -> void:
	var s:Dictionary = shell.coordinator.state
	shell.overlay_mode = "stage"
	shell.clear("十七路　/　终点站")
	if Road.locked(s):
		line(shell,Road.description(s),Screen.ICE)
		Works.decorate(shell.button("离开",shell.cancel_overlay),"return")
		return
	if confirm:
		line(shell,"广播会把回程的路告诉林秋。明早她会来找你，届时满员就只回信。")
		line(shell,"扩音会引来危险。明天还有一整天可以准备。",Screen.AMBER)
		Works.decorate(shell.button("发出广播",commit.bind(shell,"broadcast",shell.arena,s.expedition.id)),"wave")
		Works.decorate(shell.button("返回收听",show_radio.bind(shell,false)),"return")
	else:
		line(shell,"「十七路报到。末班车到了，车上就剩我了。站里还有人吗？把灯亮两下。」")
		line(shell,"只收听不会惊动远处。她在武器库东侧维修坪。",Screen.ICE)
		if Road.full(s): line(shell,"基地满员。可以记下位置，腾出床位后再去见她。",Screen.AMBER)
		var send:Button = shell.button("打开公路广播　·　有风险",show_radio.bind(shell,true))
		send.disabled = Road.full(s)
		Works.decorate(send,"station")
		Works.decorate(shell.button("记下位置　·　自行前往",commit.bind(shell,"road",shell.arena,s.expedition.id)),"depart")
		Works.decorate(shell.button("暂时离开",shell.cancel_overlay),"return")
	shell.message_line()

static func commit(shell,route:String,world:Node,trip:int) -> void:
	if not is_instance_valid(world) or shell.arena!=world or shell.mount_queued or shell.mounting: return
	var c = shell.coordinator
	if not shell.panel.visible or shell.overlay_mode!="stage" or c.state.expedition.get("id",-1)!=trip: return
	if world.nearby().get("id")!=Road.STOP:
		shell.status.text = "请靠近电台再试。"
		return
	var result:Dictionary = c.commit_story(func(t): return Road.select(t,c.services,route))
	if not result.ok:
		shell.status.text = "基地已满员。" if result.get("reason")=="full" else "未能记录选择，请稍后重试。"
		return
	show_radio(shell)
	if route=="broadcast" and is_instance_valid(shell.audio_manager):
		# The button makes the first click. Echo it locally without publishing AI noise.
		var echo:Tween = world.create_tween()
		echo.tween_interval(.32)
		echo.tween_callback(func():
			if shell.arena==world and not shell.mount_queued: shell.audio_manager.click())
