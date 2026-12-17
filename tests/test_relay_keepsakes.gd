extends "res://tests/test_playtest.gd"
const People=preload("res://scripts/game/session/resident_memories.gd")

func hold_across_update(b:Button,cancel:=false):
	var point:=center(b)
	var before:int=panel.presentation.serial
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		if cancel and not down:
			var outside:=InputEventMouseMotion.new()
			outside.position=Vector2(1,1)
			outside.button_mask=MOUSE_BUTTON_MASK_LEFT
			root.push_input(outside,true)
			await frames(2)
		var event:=InputEventMouseButton.new()
		event.position=point if down or not cancel else Vector2(1,1)
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
		if down:
			assert(b.is_pressed())
			state.base.energy_store.energy-=1
			await frames(9)
			print("Held through energy update ",before," -> ",panel.presentation.serial," alive=",is_instance_valid(b))
		else:await frames(10)
	assert(panel.presentation.stamp==panel.presentation.signature())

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
			await hold_across_update(command("查看旧门牌"),true)
			assert(not ledger.reading)
			await hold_across_update(command("查看旧门牌"))
			assert(ledger.reading and ledger.section=="people")
			assert(panel.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("迷路的幸存者") and l.text.contains("旧门牌")))
			assert(People.text(state,"plate").contains("城郊公路") and People.text(state,"plate").contains("17 号"))
			await screen(code+"-people")
			await use("返回任务")
			assert(not ledger.reading and ledger.current==selected_id)
			assert(state.world.story==story and state.quests==tasks)
			await hold_across_update(command("站务簿"))
			assert(ledger.reading)
			await use("返回任务")
			for id in ledger.cards:
				if id==selected_id:continue
				var card:Button=ledger.cards[id]
				ledger.list.ensure_control_visible(card)
				await frames(5)
				await hold_across_update(card)
				assert(ledger.current==id)
				if ledger.selected.action=="accept":break
			assert(ledger.selected.action=="accept")
			await hold_across_update(command("接取任务"))
			assert(state.quests==tasks)
			await use("接取任务")
			assert(state.quests!=tasks)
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
