extends "res://tests/test_playtest.gd"
const People=preload("res://scripts/game/session/resident_memories.gd")

func run():
	for code in ["P04A","P04B"]:
		shell=Runner.TrialSession.new()
		shell.tutorial_enabled=false
		root.add_child(shell)
		c=shell.coordinator
		assert(await Runner.launch(shell,code))
		state=c.state
		inv=c.services.inventory
		panel=shell.arena.player.progression_panel
		await frames(15)
		var a=shell.arena
		var found:=false
		for unit in a.fixtures:
			if unit.kind!="quest":continue
			found=true
			a.player.position=unit.position+Vector2(0,-78)
			await frames(18)
			var stage=a.get_node("Compound").stage
			var rail=stage.models[unit.get_instance_id()].mesh.get_node("Keepsakes")
			assert(not rail.visible)
			await snapshot(code+"-behind")
			a.player.position=unit.position+Vector2(0,73)
			await frames(22)
			assert(rail.visible)
			await snapshot(code+"-rail")
			await hotkey(KEY_F)
			assert(panel.visible and panel.terminal)
			await snapshot(code+"-terminal")
			var ledger=panel.presentation.journal
			var selected_id:String=ledger.current
			var story:Dictionary=state.world.story.duplicate(true)
			var tasks:Dictionary=state.quests.duplicate(true)
			assert(People.display_name(state)=="旧门牌")
			await use("查看旧门牌")
			assert(ledger.reading and ledger.section=="people")
			assert(panel.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("迷路的幸存者") and l.text.contains("旧门牌")))
			assert(People.text(state,"plate").contains("城郊公路") and People.text(state,"plate").contains("17 号"))
			await screen(code+"-people")
			await use("返回任务")
			assert(not ledger.reading and ledger.current==selected_id)
			assert(state.world.story==story and state.quests==tasks)
			await hotkey(KEY_ESCAPE)
			await hotkey(KEY_J)
			assert(panel.visible and not panel.terminal and not find_button(panel.rows,"查看旧门牌"))
			await hotkey(KEY_ESCAPE)
			break
		assert(found)
		if code=="P04A":
			assert(c.shutdown().ok)
			shell.audio_manager.shutdown_audio()
			shell.queue_free()
			await frames(8)
	print("KEEPSAKES_PASS ",root.size)
	shell.request_exit()
