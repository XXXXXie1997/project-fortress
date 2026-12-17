extends "res://tests/test_relay_sample.gd"
const Runner=preload("res://tests/playtest/run.gd")

func run():
	for take in [false,true]:
		shell=Runner.TrialSession.new()
		shell.tutorial_enabled=false
		root.add_child(shell)
		c=shell.coordinator
		assert(await Runner.launch(shell,"P03B"))
		await mounted()
		state=c.state
		a=shell.arena
		inv=c.services.inventory
		var stock:Dictionary=state.items.duplicate(true)
		var before:=await inspect_sample("before",false)
		assert(before.has_area() and text_has("0.10 kg"))
		await choose("整理背包")
		p=a.hud.inventory_panel
		assert(p.visible and p.presentation.packing.area==before)
		assert(p.presentation.packing.shortage.contains("0.10 kg"))
		assert(state.items==stock and Sample.entry(state).is_empty())
		await snapshot("pack")
		await key(KEY_ESCAPE)
		assert(not p.visible and p.presentation.packing.is_empty())
		await key(KEY_TAB)
		assert(p.visible and p.presentation.packing.is_empty())
		await snapshot("normal")
		await key(KEY_ESCAPE)
		assert(state.items==stock)
		if not take:
			await inspect_sample("rub",false)
			await choose("只拓印铭牌")
			assert(Sample.entry(state).choice=="rub" and state.items==stock and Sample.specimen(state).is_empty())
			assert(c.shutdown().ok)
			shell.audio_manager.shutdown_audio()
			shell.queue_free()
			await frames(8)
			continue
		assert(state.player.quick[0]=="medical_needle")
		print("REPACK_INPUT focus_lost=",a.player.handling.focus_lost," inventory=",p.visible," menu=",a.hud.opened)
		await key(KEY_1)
		print("REPACK_WEIGHT ",inv.weight(state,"bag"))
		assert(is_equal_approx(state.containers.bag.maximum_weight-inv.weight(state,"bag"),4.5))
		var place:=await inspect_sample("after",true)
		await choose("带走样机")
		var clock:=Sample.specimen(state)
		assert(clock.container_id=="bag" and place.position==Vector2i(clock.cell[0],clock.cell[1]))
		assert(inv.count(state,Sample.ITEM,"bag")==1 and is_equal_approx(inv.weight(state,"bag"),30.))
	print("SAMPLE_REPACK_PASS ",root.size)
	shell.request_exit()
