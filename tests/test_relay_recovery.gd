extends "res://tests/test_relay_growth.gd"
## Exercise the actual paused recovery screen and all four save choices.
const Recovery=preload("res://scripts/relay/recovery.gd")
var gun:String
var keepsake:String
var epoch:String
var base_state:Dictionary
var page_view:Recovery

func overview(key:String):
	await frames(10)
	assert(paused and shell.panel.visible and shell.overlay_mode=="failure")
	page_view=shell.rows.get_child(1)
	assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()),key)
	for node in page_view.find_children("*","Control",true,false):
		assert(shell.panel.get_global_rect().grow(1).encloses(node.get_global_rect()),key)
	for id in page_view.buttons: assert(page_view.buttons[id].icon==Works.icon(id))
	await snapshot(key)

func pick_loss(key:String):
	var before:=WorldState.encode(state)
	await press(page_view.buttons[key])
	assert(page_view.choice==key and not page_view.commit.disabled and page_view.commit.text.contains(Recovery.Names[key]))
	assert(WorldState.encode(state)==before)
	await overview(key)

func lose(check_pending:=false):
	assert(c.create_world(232).ok)
	await mounted()
	bind()
	if check_pending:
		c.saver.debounce_seconds=3600.
	epoch=state.recovery_epoch
	gun=state.player.equipment.weapon_1
	state.items[gun].energy=19
	state.items[gun].durability=45
	assert(inv.spawn(state,"scrap","warehouse",37).size()>0)
	assert(c.services.quests.accept(state,"main_1",true).ok)
	c.services.quests.record(state,"reach","map_1_relay","at-relay")
	assert(c.services.quests.deliver(state,"main_1",true).ok)
	assert(c.services.quests.accept(state,"main_2",true).ok)
	assert(c.services.technology.unlock(state,"storage",true).ok)
	assert(c.services.cycle.threat.schedule(state,"warning",true,false))
	c.services.exploration.unlock_map(state,"city")
	state.world.exploration.travel["suburbs:road"]=true
	for i in 3:assert(ResidentService.new(inv).recruit(state,"guard-%s"%i).ok)
	var last:Dictionary=state.base.residents[-1]
	last.hp=0
	assert(inv.move(state,last.weapon_instance,"ground").ok)
	keepsake=last.weapon_instance
	assert(ResidentService.new(inv).recruit(state,"guard-4").ok)
	for b in state.base.buildings.values():
		if b.type!="warehouse":b.durability=0
	await hotkey(KEY_F2)
	assert(state.phase=="dusk")
	await hotkey(KEY_F2)
	await press(find_button(shell.rows,"确认行动"))
	await frames(18)
	assert(state.run_failed and state.cycle.results.size()==1 and state.cycle.failed)
	if check_pending:
		await overview("pending")
		assert(c.saver.pending.has(c.slot+"/latest"))
		c.saver.fail_next="write"
		await press(page_view.buttons.new)
		assert(page_view.commit.disabled and page_view.choice.is_empty())
		print("QUEUED_WRITE_FAIL ",shell.status.text," notice=",shell.save_notice.visible)
		assert(shell.save_notice.visible and shell.status.text.contains("没能保存") and shell.status.text.contains("再试"))
		assert(c.saver.is_failure_locked(c.slot) and c.saver.pending.has(c.slot+"/latest"))
		await pick_loss("plus")
		assert(c.saver.worker==null and c.saver.pending.is_empty())
		assert(not shell.save_notice.visible and page_view.version==shell.slot_version(c.slot))
		# Simulate a genuine new revision after the player has read the preview.
		var other:=SaveService.new(c.saver.root)
		var changed:Dictionary=other.load_snapshot(c.slot).state
		changed.session.revision+=1
		assert(other.request(c.slot,changed).ok and other.flush().ok)
		await press(page_view.commit)
		assert(shell.status.text.contains("已变化") and page_view.commit.disabled)
		assert(c.state.run_failed and c.saver.is_failure_locked(c.slot))
		await hotkey(KEY_ESCAPE)
		c.saver.debounce_seconds=1.
		print("RECOVERY_PENDING_PASS retry=true stale_blocked=true")
	assert(c.shutdown().ok and c.saver.is_failure_locked(c.slot))
	assert(c.saver.load_snapshot(c.slot,"failure").state.run_failed)
	var latest:Dictionary=c.saver.load_snapshot(c.slot).state
	assert(not latest.run_failed and latest.phase=="night" and latest.cycle.night.mode=="rest")
	assert(state.player.growth.xp==100)
	base_state=state.duplicate(true)
	await overview("failure")
	assert(page_view.commit.disabled and page_view.choice.is_empty())

func load_last():
	await pick_loss("latest")
	assert(page_view.text_panel.get_child(-1).text.contains("再次失守"))
	await press(page_view.commit)
	await frames(44)
	state=c.state
	assert(state.cycle.failed and state.cycle.results.size()==1)
	await overview("again")
	assert(page_view.choice.is_empty() and page_view.commit.disabled)
	assert(state.recovery_epoch==epoch)

func cancellation():
	var before:=WorldState.encode(state)
	var version:Array=shell.slot_version(c.slot)
	await pick_loss("new")
	await hotkey(KEY_ESCAPE)
	assert(paused and page_view.choice.is_empty() and page_view.commit.disabled)
	await pick_loss("plus")
	await press(find_button(shell.rows,"取消选择"))
	assert(WorldState.encode(state)==before and shell.slot_version(c.slot)==version)
	assert(page_view.choice.is_empty() and page_view.commit.disabled)
	await pick_loss("new")
	c.saver.fail_next="write"
	await press(page_view.commit)
	await frames(9)
	assert(state.run_failed and c.saver.is_failure_locked(c.slot))
	print("Injected ",shell.status.text," same=",shell.slot_version(c.slot)==version," pending=",c.saver.pending.size()," alert=",shell.save_notice.visible)
	assert(shell.status.text.contains("恢复未完成") and shell.slot_version(c.slot)==version)
	assert(WorldState.encode(c.state)==before and not page_view.commit.disabled and not shell.save_notice.visible)
	await overview("write-error")
	await hotkey(KEY_ESCAPE)

func check_success(key:String):
	assert(state.day==1 and state.phase=="morning" and not state.run_failed and not state.cycle.failed)
	assert(state.threat.events.is_empty() and state.threat.stage==1 and state.quests.active.is_empty())
	assert(state.player.growth.xp==0 and state.quests.completed.is_empty() and state.cycle.results.is_empty())
	assert((state.recovery_epoch==epoch)==(key=="morning"))
	if key=="plus":
		assert(state.run_number==2 and state.items[gun].container_id=="relics_1")
		assert(state.items[gun].energy==19 and state.items[gun].durability==45 and state.player.equipment.weapon_1=="")
		assert(state.items[keepsake].container_id=="ground")
		assert(state.base.residents.size()==3 and state.base.technology.has("storage"))
		assert(state.world.exploration.unlocked.has("city") and state.world.exploration.travel==base_state.world.exploration.travel)
		assert(state.base.energy_store==base_state.base.energy_store and scrap()==35)
		assert(state.cycle.pending_loot.has("legacy:1:night:1"))
		for b in state.base.buildings.values():
			if b.type!="warehouse":assert(b.durability==0)
	else:
		assert(state.run_number==1 and state.base.residents.is_empty() and not state.base.get("technology",{}).has("storage"))
		assert(not state.world.exploration.unlocked.has("city") and state.world.exploration.travel.is_empty())
		assert(not state.player.equipment.weapon_1.is_empty() and scrap()==0)
		for b in state.base.buildings.values():assert(b.durability==b.maximum)

func restore_choice(key:String):
	await pick_loss(key)
	await press(page_view.commit)
	await mounted()
	bind()
	assert(not paused and not shell.panel.visible)
	check_success(key)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	check_success(key)
	await snapshot(key+"-loaded")
	if key=="plus":
		await hotkey(KEY_F3)
		var take:Button=find_button(shell.rows,"前代幸存者遗物")
		assert(take!=null and take.icon==Works.icon("relics"))
		await press(take)
		assert(p.visible and p.remote_location()=="relics_1")
		await snapshot("inheritance")
		await hotkey(KEY_ESCAPE)

func drop_bag(night:bool):
	assert(c.create_world(321).ok)
	await mounted()
	bind()
	if night:
		await hotkey(KEY_F2)
		await hotkey(KEY_F3)
	else: await hotkey(KEY_F1)
	await press(find_button(shell.rows,"城郊"))
	if night:await press(find_button(shell.rows,"确认行动"))
	await mounted()
	var items:=inv.items_in(state,"bag")
	var bag_id:="death_%s"%state.expedition.id
	var origin:Vector2=shell.arena.player.position
	shell.arena.player.receive_damage(10000,Vector2.ZERO)
	await frames(9)
	await mounted()
	bind()
	assert(state.phase==("morning" if night else "dusk") and state.day==(2 if night else 1))
	var bag:Dictionary=state.world.exploration.death_bags[bag_id]
	assert(bag.map_id=="suburbs" and bag.expires_day==4 and Vector2(bag.position[0],bag.position[1]).distance_to(origin)<4.)
	for item in items:assert(state.items[item.id].container_id==bag_id)
	assert(inv.items_in(state,"bag").is_empty() and state.cycle.results.size()==int(night))
	var tip:String=shell.arena.get_node("Compound").get_child(-1).lost_bag
	assert(tip.contains("城郊") and tip.contains("第 4 天清晨") and tip.contains("按 M"),tip)
	await snapshot("lost-night" if night else "lost-day")
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	print("Recovery ",state.expedition.get("id",""),state.world.exploration.death_bags.keys()," ",shell.arena.get_node("Compound").get_child(-1).lost_bag)
	assert(shell.arena.get_node("Compound").get_child(-1).lost_bag==tip)
	var copy:=state.duplicate(true)
	c.services.exploration.expire(copy,3)
	assert(copy.world.exploration.death_bags.has(bag_id))
	c.services.exploration.expire(copy,4)
	assert(not copy.world.exploration.death_bags.has(bag_id))

func run():
	await start()
	await lose(true)
	await cancellation()
	await load_last()
	await restore_choice("morning")
	await lose()
	await restore_choice("plus")
	await lose()
	await restore_choice("new")
	await drop_bag(false)
	await drop_bag(true)
	print("RELAY_RECOVERY_PASS choices=4 canceled=true injection=true day_bag=4 night_bag=4 ",root.size)
	shell.request_exit()
