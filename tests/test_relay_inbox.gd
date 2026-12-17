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

func departure_letters():
	var guide=preload("res://scripts/relay/objective_guide.gd")
	assert(c.services.exploration.unlock_map(state,"city"))
	var baseline:=state.duplicate(true)
	var empty:=state.duplicate(true)
	empty.world.story.erase("letters")
	for region in ["suburbs","city","armory"]:
		assert(guide.letter_lead(empty,[],region).is_empty())
	var old:=state.duplicate(true)
	old.base.get_or_add("recruited_sources",[]).append("road:driver")
	assert(guide.letter_lead(old,[],"suburbs").is_empty())
	assert(Letters.send(old,"freight",Letters.UNKNOWN).ok and guide.letter_lead(old,[],"armory").is_empty())
	var known:=state.duplicate(true)
	known.world.story.freight={"day":1,"choice":"rub"}
	known.world.story.bus={"outcome":"depot"}
	assert(guide.letter_lead(known,[],"armory").is_empty() and guide.letter_lead(known,[],"suburbs").is_empty())
	old.world.story.clinic={"day":1,"period":"night"}
	assert(guide.letter_lead(old,[],"city").is_empty())
	await hotkey(KEY_F1)
	assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	for pair in [["城郊","听十七路电台"],["废弃城区","查诊所值班表"],["支线","看装卸区的报站钟"]]:
		var pick:Button=find_button(shell.rows,pair[0])
		assert(pick.text.contains(pair[1]) and pick.icon==Works.icon("receipt"))
		assert(pick.get_parent().get_parent().get_global_rect().has_point(center(pick)))
	await snapshot("departure")
	await hotkey(KEY_ESCAPE)
	state.quests.offers["daily:1:0"]="daily_clinic"
	assert(c.services.quests.accept(state,"daily:1:0",true).ok)
	await hotkey(KEY_F2)
	await frames(36)
	await hotkey(KEY_F3)
	var clinic:Button=find_button(shell.rows,"废弃城区")
	assert(clinic.text.contains("也能用来回信") and clinic.text.count("查值班表")==1)
	await snapshot("night-list")
	await press(clinic)
	await frames(12)
	assert(shell.rows.get_child(1).region=="city" and root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("也能用来回信")))
	await snapshot("night-city")
	await press(find_button(shell.rows,"取消"))
	await frames(8)
	assert(state.phase=="dusk" and not state.expedition.get("active",false) and state.world.story==baseline.world.story)
	assert(c.install_choice(baseline).ok)
	await mounted()
	bind()
	print("LETTER_DEPARTURE_PASS")

func run():
	await start()
	# The complete two-quest route is exercised by test_relay_ending.
	state.quests.ending="contact_restored"
	state.session.ending_seen=true
	Letters.receive(state)
	await departure_letters()
	state.world.story.clinic={"day":1,"period":"day"}
	state.world.story.freight={"day":1,"choice":"rub"}
	panel=shell.arena.player.progression_panel
	await kiosk()
	assert(has_text("待回信 3　有线索 2"))
	ledger=panel.presentation.journal
	await audit("terminal")
	await hotkey(KEY_ESCAPE)
	await open_mail()
	assert(Inbox.pending(state)==3 and ledger.topic=="clinic" and has_text("候车室"))
	assert(has_text("待回信 3　有线索 2") and Inbox.ready_topics(state)==["clinic","freight"])
	assert(command("转运队").text.contains("可按记录回信") and command("调度室").text.contains("暂无消息"))
	await screen("inbox")
	await use("调度室")
	assert(has_text("断联公路") and not has_text("候车室"))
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
	assert(ledger.topic=="clinic" and has_text("待回信 3　有线索 2"))
	await screen("retry")
	await use("按记录回信")
	await use("确认寄出")
	assert(Inbox.pending(state)==2 and has_text("已寄出") and find_button(panel,"确认寄出")==null)
	assert(has_text("待回信 2　有线索 1") and command("转运队").text.contains("已寄出"))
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
	assert(has_text("待回信 1　有线索 1"))
	var sent:=state.duplicate(true)
	assert(Letters.send(sent,"freight",Letters.answer(sent,"freight")).ok)
	assert(Inbox.pending(sent)==0 and Inbox.ready_topics(sent).is_empty())
	await hotkey(KEY_ESCAPE)
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	for enemy in shell.arena.targets:enemy.set_physics_process(false)
	await open_mail()
	assert(find_button(panel,"按记录回信")==null and has_text("回到基地"))
	assert(command("货运站").text.contains("回基地可回信"))
	await screen("away")
	assert(not Letters.send(state,"freight",Letters.UNKNOWN).ok)
	await hotkey(KEY_ESCAPE)
	print("RELAY_INBOX_PASS ",root.size)
	shell.request_exit()
