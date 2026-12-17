extends SceneTree
const Receiver = preload("res://scripts/base/night_receiver.gd")
const Report = preload("res://scripts/base/morning_report.gd")
const Legacy = preload("res://scripts/game/session/succession.gd")
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Letters = preload("res://scripts/game/session/letters.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
const Records = preload("res://scripts/game/session/field_records.gd")
const Sample = preload("res://scripts/game/session/freight_sample.gd")
var c := Session.new("user://letters_%d"%Time.get_ticks_usec())
var sv:Dictionary = c.services

func _init():
	for scope in ["zero","partial","all"]:
		assert(run(scope))
	print("LETTERS_PASS")
	quit()

func send(topic:String,text:String) -> Dictionary:
	return c.commit_story(func(s):return Letters.send(s,topic,text))

func collect(s:Dictionary,box:String) -> bool:
	assert(sv.exploration.open_search(s,box))
	sv.exploration.tick_search(s,12.)
	var items:Array=sv.exploration.take_all(s,box)
	sv.exploration.close_search(s)
	return not items.is_empty()

func examine(s:Dictionary,id:String) -> bool:
	for point in sv.exploration.maps[s.expedition.map_id].objectives:
		if point.id==id: return not Records.examine(s,sv.quests,point).is_empty()
	return false

func run(scope:String) -> bool:
	c.slot = scope
	assert(c.create_world(67).ok)
	var s:Dictionary = c.state
	assert(Letters.inbox(s).is_empty() and not send("clinic",Letters.UNKNOWN).ok)
	assert(sv.quests.accept(s,"main_1",true).ok)
	assert(c.depart("suburbs","south").ok)
	assert(collect(s,"starter_cache") and examine(s,"suburbs_contact"))
	if scope=="all":
		assert(collect(s,"station_parts") and collect(s,"road_parts") and examine(s,"survey_meter"))
		assert(c.commit_story(func(t):return Road.select(t,sv,"road")).ok)
		assert(sv.exploration.exit_map(s,"armory_road"))
		assert(sv.recruitment.accept(s,Road.DRIVER,sv.inventory).ok)
		assert(collect(s,"loading_crate") and examine(s,"survey_repair"))
		assert(c.commit_story(func(t):return Sample.decision(t,sv.inventory,"rub")).ok)
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	for item in sv.inventory.items_in(s,"bag"):
		if item.definition_id=="scrap": assert(sv.inventory.move(s,item.id,"warehouse").ok)
	assert(sv.quests.deliver(s,"main_1",true).ok)
	assert(sv.quests.accept(s,"main_2",true).ok)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	assert(c.depart("city","west").ok)
	assert(collect(s,"apartment_key"))
	if scope=="all": assert(collect(s,"market_stock"))
	assert(sv.exploration.unlock_door(s,"radio","city_key"))
	assert(examine(s,"city_contact"))
	if scope!="zero": assert(examine(s,"survey_clinic"))
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	if scope=="all":
		for item in sv.inventory.items_in(s,"bag"):
			if item.definition_id=="scrap": assert(sv.inventory.move(s,item.id,"warehouse").ok)
	assert(sv.quests.deliver(s,"main_2",true).ok)
	assert(Letters.inbox(s).size()==3)
	assert(Letters.answer(s,"clinic").is_empty()==(scope=="zero"))
	assert(Letters.answer(s,"freight").is_empty()==(scope!="all"))
	assert(Letters.answer(s,"bus").is_empty()==(scope!="all"))
	assert(not send("bus","forged").ok)
	if scope=="zero":
		# A prior save genuinely needs retry. Never cancel it as a failed reply.
		assert(c.saver.flush().ok and c.saver.request(c.slot,s).ok)
		c.saver.fail_next="write"
		assert(not send("clinic",Letters.UNKNOWN).ok)
		assert(not c.saver.poll().ok and c.saver.pending.has(c.slot+"/latest"))
		assert(not Letters.inbox(s).clinic.has("answer") and c.saver.flush().ok)
		assert(c.begin_night("explore",true,"city","west").ok)
		assert(examine(s,"survey_clinic") and not send("clinic",Letters.UNKNOWN).ok)
		assert(c.finish_exploration(false,[0,0],"escape").ok)
	if scope=="all":
		var absent:Dictionary = s.duplicate(true)
		var old := Letters.answer(absent,"bus")
		assert(ResidentService.new(sv.inventory).dismiss(absent,absent.base.residents[0].id))
		assert(Letters.answer(absent,"bus").contains("离开") and not Letters.send(absent,"bus",old).ok)
		absent=s.duplicate(true)
		absent.base.residents[0].hp=0
		assert(Letters.answer(absent,"bus").contains("阵亡"))
		absent.world.story.freight.choice="take"
		assert(Letters.answer(absent,"freight").contains("遗失"))
	var before:Dictionary = s.items.duplicate(true)
	for key in Letters.Questions:
		var text := Letters.answer(s,key)
		if text.is_empty(): text=Letters.UNKNOWN
		assert(send(key,text).ok and not send(key,text).ok)
	assert(s.items==before and not s.run_failed)
	assert(c.shutdown().ok and c.restore().ok)
	for letter in Letters.inbox(c.state).values(): assert(letter.has("answer"))
	assert(c.state.quests.ending=="contact_restored")
	print(scope," day=",c.state.day," replies=3")
	if scope=="all": assert(after_contact())
	return true

# One continuous save, using the actual cache contents to fund the defenses.
func after_contact() -> bool:
	var s:Dictionary = c.state
	assert(Report.current(s).mode=="manual")
	for cell in [[3,7],[5,7],[7,7],[9,7]]:
		assert(not sv.building.build(s,"turret",cell,Rect2i(0,0,24,18)).is_empty())
	var order := Receiver.offer(s)
	assert(order.enabled and c.begin_night("explore",true,"armory","entrance",order).ok)
	assert(c.shutdown().ok and c.restore().ok)
	s=c.state
	assert(examine(s,"survey_freight"))
	assert(c.finish_exploration(false,[0,0],"escape").held)
	assert(Report.current(s).mode=="explore" and Report.current(s).bulletin.code==order.code)
	assert(c.to_dusk().ok)
	var next := Receiver.offer(s)
	assert(next.enabled and next.code!=order.code)
	assert(c.begin_night("rest",true,"","",next).ok and c.finish_night().held)
	assert(Report.current(s).mode=="rest" and s.world.story.bulletins.size()==2)
	assert(c.shutdown().ok and c.restore(true).ok)
	s=c.state
	assert(Report.current(s).mode=="rest" and s.day==4 and Letters.inbox(s).size()==3)
	assert(c.to_dusk().ok and c.begin_night("manual").ok)
	for b in s.base.buildings.values(): b.durability=0
	assert(not c.finish_night({"enemy_power":0},true).held)
	assert(c.shutdown().ok and c.failure_choice("plus").ok and c.restore(true).ok)
	s=c.state
	assert(s.day==1 and s.run_number==2 and s.player.growth.xp==0)
	assert(s.quests.ending.is_empty() and not s.world.has("story") and not s.world.has("clock_taken"))
	assert(Report.current(s).is_empty() and Legacy.pages(s).size()==4)
	assert(s.world.handover.contains("林秋") and Letters.answer(s,"bus").contains("林秋"))
	assert(Letters.inbox(s).is_empty() and not send("bus",Letters.UNKNOWN).ok)
	assert(Road.locked(s) and s.threat.events.is_empty())
	print("full path: 2 main quests, 3 modes, 2 orders, restore, failure, successor with 4 archive pages")
	return true
