extends "res://tests/test_relay_sample.gd"
const Runner = preload("res://tests/playtest/run.gd")

func send_key(code:Key, down:bool, repeat:=false):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	event.echo=repeat
	root.push_input(event,true)

func press_key(code:Key):
	send_key(code,true)
	send_key(code,false)

func run():
	shell=Runner.TrialSession.new()
	shell.tutorial_enabled=false
	root.add_child(shell)
	c=shell.coordinator
	assert(await Runner.launch(shell,"P03B"))
	await mounted()
	state=c.state
	inv=c.services.inventory
	a=shell.arena
	await inspect_sample("sample",false)
	await choose("整理背包")
	p=a.hud.inventory_panel
	var stack:Dictionary=inv.items_in(state,"bag").filter(func(i):return i.definition_id=="medical_needle" and i.quantity==5)[0]
	var at:=item(stack.id)
	await click_at(at)
	await frames(8)
	assert(p.tip.visible and p.tip_text.text.contains("0.10 kg × 5") and p.tip_text.text.contains("共 0.50 kg"))
	assert(p.detail_label.text.contains("共 0.50 kg"))
	await snapshot("weight")
	var before:=inv.quick_count(state,0)
	for delay in range(9):
		if delay>0:await key(KEY_TAB)
		assert(p.visible and not p.closing)
		send_key(KEY_1,true)
		press_key(KEY_ESCAPE if delay%2==0 else KEY_TAB)
		assert(p.closing)
		send_key(KEY_1,true,true)
		send_key(KEY_1,false)
		assert(inv.quick_count(state,0)==before)
		var slot:int=a.player.slot
		press_key(KEY_E)
		assert(a.player.slot==slot)
		await frames(delay)
		var closing:bool=p.closing
		send_key(KEY_1,true)
		send_key(KEY_1,true,true)
		await frames(10)
		send_key(KEY_1,true,true)
		send_key(KEY_1,false)
		before-=1
		assert(not p.visible and inv.quick_count(state,0)==before)
		print("DELAY ",delay," closing=",closing," left=",before)
	await key(KEY_TAB)
	press_key(KEY_ESCAPE)
	root.focus_exited.emit()
	press_key(KEY_1)
	root.focus_entered.emit()
	await frames(10)
	assert(inv.quick_count(state,0)==before)
	assert(Sample.entry(state).is_empty())
	print("QUICK_CLOSE_PASS ",root.size)
	shell.request_exit()
