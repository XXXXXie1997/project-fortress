extends "res://tests/test_relay_journal.gd"
const Letters=preload("res://scripts/game/session/letters.gd")
const Inbox=preload("res://scripts/relay/inbox.gd")

func open_mail():
	await mounted()
	state=c.state
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal
	await hotkey(KEY_J)
	await use("站务簿")
	if ledger.section!="mail":await use("来信")
	assert(ledger.section=="mail" and not panel.terminal)

func has_text(fragment:String)->bool:
	for label in panel.rows.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text.contains(fragment):return true
	return false

func run():
	await start()
	# The complete two-quest route is exercised by test_relay_ending.
	state.quests.ending="contact_restored"
	state.session.ending_seen=true
	Letters.receive(state)
	state.world.story.clinic={"day":1,"period":"day"}
	state.world.story.freight={"day":1,"choice":"rub"}
	await open_mail()
	assert(Inbox.pending(state)==3 and has_text("断联公路") and not has_text("候车室"))
	await screen("inbox")
	var first:=center(command("尚不清楚"))
	await use("尚不清楚")
	assert(not command("确认寄出").get_global_rect().has_point(first))
	assert(has_text("不能改") and has_text(Letters.UNKNOWN))
	await use("转运队")
	assert(has_text("候车室") and find_button(panel,"确认寄出")==null)
	var draft:=center(command("按记录回信"))
	await use("按记录回信")
	assert(not command("确认寄出").get_global_rect().has_point(draft))
	await screen("confirm")
	await use("暂缓")
	assert(Inbox.pending(state)==3)
	await use("按记录回信")
	assert(c.saver.flush().ok)
	c.saver.fail_next="write"
	await use("确认寄出")
	assert(Inbox.pending(state)==3 and c.saver.pending.is_empty() and has_text("没寄出") and not shell.save_notice.visible)
	await screen("retry")
	await use("按记录回信")
	await use("确认寄出")
	assert(Inbox.pending(state)==2 and has_text("已寄出") and find_button(panel,"确认寄出")==null)
	await screen("sent")
	await use("货运站")
	assert(has_text("拓印"))
	await use("按记录回信")
	await use("调查记录")
	await use("来信")
	assert(find_button(panel,"确认寄出")==null and Inbox.pending(state)==2)
	await use("调度室")
	await use("尚不清楚")
	await use("确认寄出")
	assert(Letters.inbox(state).bus.answer==Letters.UNKNOWN)
	await hotkey(KEY_ESCAPE)
	assert(c.shutdown().ok and c.restore().ok)
	await open_mail()
	assert(ledger.topic=="freight" and Inbox.pending(c.state)==1)
	await hotkey(KEY_ESCAPE)
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	for enemy in shell.arena.targets:enemy.set_physics_process(false)
	await open_mail()
	assert(find_button(panel,"按记录回信")==null and has_text("回到基地"))
	await screen("away")
	assert(not Letters.send(state,"freight",Letters.UNKNOWN).ok)
	await hotkey(KEY_ESCAPE)
	print("RELAY_INBOX_PASS ",root.size)
	shell.request_exit()
