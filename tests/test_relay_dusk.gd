extends "res://tests/test_relay_growth.gd"
## Use one seed and one dusk snapshot for all three choices.
const Dusk = preload("res://scripts/relay/dusk.gd")
var baseline:Dictionary
var cycle:DayCycle

func branch(source:Dictionary):
	assert(c.install_choice(source).ok)
	await mounted()
	bind()
	assert(state.phase=="dusk" and shell.phases.visible)

func phase_buttons():
	var controls=shell.phase_row.get_children()
	assert(controls.size()==shell.phase_actions.size() and controls.size()>=4)
	for b in controls:
		assert(b is Button and b.text.is_empty() and not b.accessibility_name.is_empty())
		assert(b.icon==Works.icon(shell.PhaseArt[b.accessibility_name]))
		assert(b.tooltip_text.contains(b.accessibility_name))
		assert(root.get_visible_rect().encloses(b.get_global_rect()),b.accessibility_name)

func inspect_dusk(key:String):
	await frames(10)
	assert(shell.panel.visible and shell.rows.get_child(1) is Dusk)
	assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()),key+str(shell.panel.get_global_rect()))
	for child in shell.rows.find_children("*","Control",true,false):
		assert(shell.panel.get_global_rect().grow(1).encloses(child.get_global_rect()),key+str(child))
	assert(shell.rows.get_child(1).plan == Dusk.assess(state,cycle))
	await snapshot(key)

func controls():
	await hotkey(KEY_F2)
	await frames(34)
	assert(state.phase=="dusk")
	phase_buttons()
	var before := WorldState.encode(state)
	var plan := Dusk.assess(state,cycle)
	assert(WorldState.encode(state)==before and plan.rating=="weak")
	assert(plan.power==0 and plan.usable>0 and plan.enemy==10 and plan.shield==0)
	var copy := state.duplicate(true)
	copy.player.equipment.clear()
	assert(Dusk.assess(copy,cycle)==plan)
	assert(cycle.begin_night(copy,"rest").confirmation_required)
	assert(cycle.begin_night(copy,"explore").confirmation_required)
	await snapshot("dusk")
	baseline=state.duplicate(true)
	await hotkey(KEY_F2)
	await inspect_dusk("rest")
	await press(find_button(shell.rows,"取消"))
	await frames(12)
	assert(not shell.panel.visible and state.phase=="dusk" and state.cycle.night.is_empty())
	assert(Dusk.assess(state,cycle)==plan)
	await hotkey(KEY_F2)
	state.base.energy_store.energy-=1
	await press(find_button(shell.rows,"确认行动"))
	assert(state.phase=="dusk" and shell.status.text.contains("重新核对"))
	await inspect_dusk("changed")
	await hotkey(KEY_ESCAPE)
	assert(not shell.panel.visible)
	await hotkey(KEY_F5)
	assert(state.base.shield.energy==state.base.shield.capacity)
	await hotkey(KEY_F2)
	assert(shell.rows.get_child(1).plan.power==0)
	await inspect_dusk("shield")
	await hotkey(KEY_ESCAPE)

func ratings():
	var copy:=baseline.duplicate(true)
	var id:String=c.services.building.build(copy,"turret",[13,7],Rect2i(0,0,24,18))
	assert(not id.is_empty())
	var sample:=copy.duplicate(true)
	sample.base.energy_store.energy=4
	assert(Dusk.assess(sample,cycle).rating=="critical")
	sample.base.energy_store.energy=3.99
	assert(Dusk.assess(sample,cycle).rating=="weak")
	sample.base.energy_store.energy=6
	assert(Dusk.assess(sample,cycle).rating=="advantage")
	for b in sample.base.buildings.values():
		if b.type=="warehouse": b.durability=0
	var dead:=Dusk.assess(sample,cycle)
	assert(dead.usable==0 and dead.store==6 and dead.power==0 and not dead.station)
	await branch(copy)
	await hotkey(KEY_F2)
	await inspect_dusk("advantage")
	assert(shell.rows.get_child(1).plan.power==15 and find_button(shell.rows,"确认行动").text=="确认行动")
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	assert(state.day==2 and state.cycle.results["night:1"].held and state.cycle.results["night:1"].energy_spent==5)

func dates():
	var copy:=baseline.duplicate(true)
	var quests:QuestService=c.services.quests
	assert(quests.accept(copy,"main_1",true).ok)
	quests.record(copy,"reach","map_1_relay","visit")
	assert(quests.deliver(copy,"main_1",true).ok)
	assert(cycle.threat.schedule(copy,"major",true,true))
	assert(cycle.threat.schedule(copy,"minor",false,true))
	var first:=Dusk.assess(copy,cycle)
	assert(first.stage==1 and first.tomorrow==2 and first.enemy==10 and not first.disturbance)
	assert(cycle.begin_night(copy,"rest",true).ok and cycle.finish_night(copy).held)
	var next:=Dusk.assess(copy,cycle)
	assert(next.stage==2 and next.disturbance and next.enemy==25 and not next.surge)
	assert(copy.threat.events.major.day==3 and copy.threat.events.major.strength==5)
	copy.day=3
	assert(Dusk.assess(copy,cycle).enemy==29)
	copy.day=5
	assert(not Dusk.assess(copy,cycle).surge)
	copy=baseline.duplicate(true)
	copy.day=5
	assert(cycle.threat.schedule(copy,"merge",false,false,2.))
	var combined:=Dusk.assess(copy,cycle)
	assert(combined.surge and combined.disturbance and combined.enemy==36)
	await branch(copy)
	await frames(33)
	await snapshot("signals")
	await hotkey(KEY_F2)
	await inspect_dusk("surge")
	await hotkey(KEY_ESCAPE)

func compare_paths():
	await branch(baseline)
	await hotkey(KEY_F1)
	await mounted()
	assert(state.phase=="night" and state.cycle.night.mode=="manual")
	var frozen:Dictionary=state.cycle.night.snapshot
	assert(frozen.enemy_power==10 and frozen.base.energy_store.energy==baseline.base.energy_store.energy)
	await snapshot("manual")
	await branch(baseline)
	await hotkey(KEY_F2)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	assert(state.phase=="morning" and state.day==2 and state.cycle.results.size()==1)
	var automatic:Dictionary=state.cycle.results["night:1"]
	assert(automatic.energy_spent==0 and automatic.held)
	await snapshot("morning")
	await branch(baseline)
	await hotkey(KEY_F3)
	await press(find_button(shell.rows,"城郊"))
	await inspect_dusk("explore")
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	assert(state.phase=="night" and state.expedition.active and state.cycle.night.mode=="explore")
	var snapshot_before:Dictionary=state.cycle.night.snapshot.duplicate(true)
	assert(snapshot_before.base==frozen.base and snapshot_before.enemy_power==frozen.enemy_power)
	var event:Dictionary=shell.arena.catalog[state.expedition.map_id].events[0]
	shell.arena.player.position=Vector2(event.position[0],event.position[1])
	await frames(3)
	assert(shell.arena.nearby().id==event.id)
	await hotkey(KEY_F)
	assert(shell.panel.visible and not state.threat.events.has(event.id))
	await press(find_button(shell.rows,"暂时离开"))
	await frames(12)
	assert(not state.threat.events.has(event.id))
	await hotkey(KEY_F)
	await press(find_button(shell.rows,"打开公路广播"))
	assert(not state.threat.events.has(event.id))
	await snapshot("radio-confirm")
	await press(find_button(shell.rows,"发出广播"))
	assert(state.threat.events[event.id].day==3 and state.cycle.night.snapshot==snapshot_before)
	await snapshot("radio")
	await press(find_button(shell.rows,"离开"))
	await frames(12)
	var position:Vector2=shell.arena.player.position
	assert(c.finish_exploration(true,[position.x,position.y]).ok)
	shell.queue_mount()
	await mounted()
	assert(state.day==2 and state.phase=="morning" and not Dusk.assess(state,cycle).disturbance)
	assert(state.cycle.results.size()==1 and state.cycle.results["night:1"].energy_spent==automatic.energy_spent)
	assert(not c.finish_night().ok)

func run():
	await start()
	cycle=c.services.cycle
	verify_icons()
	phase_buttons()
	await snapshot("start")
	await controls()
	await ratings()
	await dates()
	await compare_paths()
	print("RELAY_DUSK_PASS paths=3 icons=40 ratings=3 periodic=36 stage=1->2 event=3 ",root.size)
	shell.request_exit()
