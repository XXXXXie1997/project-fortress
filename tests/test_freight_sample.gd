extends SceneTree
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Sample = preload("res://scripts/game/session/freight_sample.gd")
const Book = preload("res://scripts/relay/station_book.gd")
const Props = preload("res://scripts/relay/story_props.gd")
var c := Session.new("user://sample_%s"%Time.get_ticks_usec())
var inv:InventoryService = c.services.inventory

func select(action:String) -> Dictionary:
	return c.commit_story(func(t): return Sample.decision(t,inv,action))

func _init():
	assert(preload("res://scripts/content/catalog.gd").validate_references().is_empty())
	assert(preload("res://scripts/relay/supplies.gd").icon(Sample.ITEM).get_size()==Vector2(40,40))
	var root_node := Node3D.new()
	var prop := Props.clock_model(root_node,Vector3.ZERO)
	assert(prop.get_child_count()>0 and prop.find_children("*","CollisionObject3D",true,false).is_empty())
	root_node.free()
	assert(rubbing())
	assert(carry())
	assert(lost())
	assert(buyback())
	assert(c.shutdown().ok)
	print("FREIGHT_PASS")
	quit()

func start(key:String) -> bool:
	c.slot = key
	assert(c.create_world(75).ok)
	assert(not select("take").ok)
	assert(c.depart("armory","entrance").ok)
	return true

func rubbing() -> bool:
	assert(start("rub"))
	var s:Dictionary = c.state
	var stock:Dictionary = s.items.duplicate(true)
	var snapshot := WorldState.encode(s)
	assert(not select("cancel").ok and snapshot==WorldState.encode(s))
	s.containers.bag.maximum_weight = inv.weight(s,"bag")+4.4
	snapshot = WorldState.encode(s)
	assert(select("take").reason=="weight" and snapshot==WorldState.encode(s))
	s.containers.bag.maximum_weight = 100
	while not inv.spawn(s,"battery_basic","bag").is_empty(): pass
	snapshot = WorldState.encode(s)
	assert(select("take").reason=="space" and snapshot==WorldState.encode(s))
	stock = s.items.duplicate(true)
	assert(select("rub").ok and s.items==stock)
	assert(not select("take").ok and Sample.specimen(s).is_empty())
	assert(c.shutdown().ok and c.restore().ok)
	assert(Book.notes(c.state)[0][2].contains("拓印"))
	return true

func carry() -> bool:
	assert(start("carry"))
	var s:Dictionary = c.state
	var before := inv.weight(s,"bag")
	assert(c.saver.flush().ok)
	c.saver.fail_next="write"
	var backup := WorldState.encode(s)
	assert(select("take").reason=="save" and WorldState.encode(s)==backup)
	assert(select("take").ok)
	var id:String = Sample.specimen(s).id
	assert(inv.dimensions(s.items[id])==Vector2i(2,2) and inv.weight(s,"bag")==before+4.5)
	assert(not select("take").ok and not select("rub").ok)
	assert(inv.spawn(s,Sample.ITEM,"warehouse").is_empty())
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	assert(not Sample.displayed(s) and inv.move(s,id,"warehouse").ok)
	assert(Sample.displayed(s) and Sample.entry(s).item_id==id)
	assert(c.shutdown().ok and c.restore().ok)
	s = c.state
	assert(Sample.displayed(s) and Sample.specimen(s).id==id and inv.count(s,Sample.ITEM,"warehouse")==1)
	assert(inv.move(s,id,"bag").ok and not Sample.displayed(s))
	assert(c.begin_night("explore",true,"armory","entrance").ok)
	assert(not select("take").ok)
	return true

func lost() -> bool:
	assert(start("lost"))
	assert(select("take").ok)
	var s:Dictionary = c.state
	var id:String = Sample.specimen(s).id
	assert(c.finish_exploration(true,[50,50]).ok)
	var bag:String = s.items[id].container_id
	assert(bag.begins_with("death_"))
	var exp:ExplorationService = c.services.exploration
	var expired:Dictionary = s.duplicate(true)
	exp.expire(expired,4)
	assert(not expired.items.has(id) and Sample.specimen(expired).is_empty())
	assert(Sample.note(expired).contains("遗失") and expired.world.clock_taken)
	assert(c.begin_night("explore",true,"armory","entrance").ok)
	assert(exp.open_search(s,bag) and exp.pickup(s,bag,id))
	assert(s.items[id].container_id=="bag" and Sample.specimen(s).id==id)
	assert(c.shutdown().ok and c.restore().ok and Sample.specimen(c.state).id==id)
	assert(not select("rub").ok)
	return true

func buyback() -> bool:
	assert(start("trade") and select("take").ok)
	var s:Dictionary = c.state
	var id:String = Sample.specimen(s).id
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	var energy:float = s.base.energy_store.energy
	var market:TradeService = c.services.trade
	assert(market.transact(s,[id],[],"bag").ok)
	assert(Sample.location(s).contains("回购") and not Sample.displayed(s))
	assert(c.shutdown().ok and c.restore().ok)
	s=c.state
	assert(market.transact(s,[],[id],"warehouse").ok)
	assert(Sample.specimen(s).id==id and Sample.displayed(s) and s.base.energy_store.energy==energy)
	assert(market.transact(s,[id],[],"bag").ok)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	assert(not s.items.has(id) and Sample.specimen(s).is_empty() and s.world.clock_taken)
	assert(c.depart("armory","entrance").ok and not select("take").ok)
	print("clock id and energy retained on buyback, no reissue on expiry")
	return true
