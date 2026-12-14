extends SceneTree
## Check the exported pivots in the actual actor library, independently of pathfinding.
const Figure=preload("res://scripts/relay/hiker.gd")
const Crew=preload("res://scripts/relay/people.gd")
const Blocks=preload("res://assets/runtime/relay/blocks.glb")

func _initialize():
	call_deferred("run")

func run():
	var parts:={}
	for source in [Blocks,Crew.Library]:
		var scene=source.instantiate()
		for part in scene.get_children():
			if part is MeshInstance3D:parts[part.name]=part.mesh
		scene.free()
	var crew=Crew.new()
	var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/content/items.json"))
	var count:=0
	for key in book.items:
		if book.items[key].category in ["melee","ranged"]:
			assert(Crew.Gear.has(key))
			assert(parts.has("Carry"+str(Crew.Gear[key])))
			count+=1
	var poses:=0
	for role in ["Hiker","Warden","Visitor"]+Crew.Roles.values():
		var actor=Figure.new()
		root.add_child(actor)
		actor.build(parts,role)
		var human:bool=role in ["Hiker","Warden","Visitor"]
		assert((actor.boots.size()==2)==human)
		var prop=actor.piece(parts.Carry0,Vector3.ZERO)
		for i in 16:
			var face:=Vector2.from_angle(i*PI/8.)
			for travel in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:
				for pace in [0.,1.,1.46]:
					actor.aim(face,pace,.041,travel)
					assert(actor.position.is_zero_approx())
					if human:
						crew.pose_gear(actor,prop,false)
						verify_feet(actor)
						for k in 2:
							var grip:=Vector3(.016,-.066,-.013) if k else Vector3(-.056,-.059,.094)
							var hand:Vector3=actor.sleeves[k].transform*Figure.PALM
							assert(hand.distance_to(prop.transform*grip)<.001)
						actor.aim(face,pace,0.,travel,.22)
						verify_feet(actor)
						crew.pose_gear(actor,prop,true,.72,1.)
					for piece in actor.get_children():assert(piece.transform.is_finite())
					poses+=1
		actor.free()
	print("RELAY_RIG_CONTACT_PASS poses=",poses," equipment=",count)
	quit()

func verify_feet(actor):
	var planted:=false
	for i in 2:
		var sole:float=actor.boots[i].position.y+actor.boots[i].mesh.get_aabb().position.y
		assert(sole>-.001)
		if absf(sole)<.001:planted=true
		var knee:Vector3=actor.legs[i].transform*Vector3(0,-.3,0)
		var ankle:Vector3=actor.shins[i].transform*Vector3(0,-.2,0)
		assert(knee.distance_to(actor.shins[i].position)<.001)
		assert(ankle.distance_to(actor.boots[i].position)<.001)
	assert(planted and actor.boots[0].position.x+.14<actor.boots[1].position.x)
