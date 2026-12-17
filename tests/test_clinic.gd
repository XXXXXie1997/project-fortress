extends SceneTree
const Records = preload("res://scripts/game/session/field_records.gd")
const Props = preload("res://scripts/relay/story_props.gd")
const Book = preload("res://scripts/relay/station_book.gd")
const Session = preload("res://scripts/game/session/session_coordinator.gd")
var c := Session.new("user://clinic_%s"%Time.get_ticks_usec())

func _init():
	for period in ["day","night"]:
		assert(run(period))
	print("CLINIC_PASS")
	quit()

func run(period:String) -> bool:
	c.slot = period
	assert(c.create_world(900).ok)
	var s:Dictionary = c.state
	var sv:Dictionary = c.services
	var night := period=="night"
	assert(sv.exploration.unlock_map(s,"city"))
	if night:
		assert(c.to_dusk().ok and c.begin_night("explore",true,"city","west").ok)
	else: assert(c.depart("city","west").ok)
	var entry:Dictionary = {}
	for point in sv.exploration.maps.city.objectives:
		if point.id==Records.Clinic: entry=point
	assert(not entry.is_empty())
	var supply:Dictionary = sv.exploration.box(s,"clinic_supplies")
	var quantity:int = sv.inventory.count(s,"medical_needle",supply.container_id)
	assert(quantity>0 and not Book.available(s))
	var before:Dictionary = s.quests.duplicate(true)
	assert(Records.examine(s,sv.quests,entry).contains("站务簿"))
	assert(s.quests==before and not s.world.exploration.doors.has("city:radio"))
	assert(sv.inventory.count(s,"medical_needle",supply.container_id)==quantity)
	var notes:Array = Book.notes(s)
	assert(notes.size()==1 and notes[0][2].contains("应急灯" if night else "轮印"))
	assert(sv.exploration.exit_map(s,"road"))
	assert(Records.examine(s,sv.quests,entry).is_empty())
	assert(sv.exploration.exit_map(s,"city_road"))
	assert(c.shutdown().ok and c.restore().ok)
	s = c.state
	assert(Records.examine(s,sv.quests,entry).contains("已抄录"))
	assert(Book.notes(s)==notes)
	assert(c.finish_exploration(true,entry.position).ok)
	assert(Book.notes(s)==notes)
	assert(c.shutdown().ok)
	var prop := Node3D.new()
	Props.clinic(prop,night)
	assert(prop.has_node("Emergency" if night else "Tracks"))
	assert(prop.find_children("*","OmniLight3D",true,false).size()==int(night))
	Props.clinic_entrance(prop,Vector3(12,0,16),night)
	var trail := prop.get_node("ClinicApproach")
	assert(trail.position==Vector3(12,0,16))
	assert(trail.find_children("*","MeshInstance3D",true,false).size()>=4)
	assert(trail.find_children("*","OmniLight3D",true,false).size()==int(night))
	assert(prop.find_children("*","CollisionObject3D",true,false).is_empty())
	prop.free()
	return true
