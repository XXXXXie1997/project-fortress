extends RefCounted
const Props=preload("res://scripts/relay/story_props.gd")
var cutaway:=ShaderMaterial.new()
var panel:Node3D
var cartridge:Node3D
var frame:Node3D
var extent:=Rect2()
var lift:=0.

func setup(stage,slot:Rect2):
	extent=slot
	stage.mask.set_shader_parameter("side_door",Vector4(slot.position.x-.19,slot.position.y,slot.end.x+.19,slot.end.y))
	frame=Node3D.new()
	cutaway.shader=stage.mask.shader
	cutaway.set_shader_parameter("clean_edge",true)
	var half:=slot.size.y*.5
	panel=Node3D.new()
	for side in [-1,1]:
		var z:float=half*side
		Props.block(frame,Vector3(0,1.16,z),Vector3(.65,2.32,.14),Color("303836"))
		for i in 8:
			Props.block(frame,Vector3(0,.23+i*.263,z),Vector3(.685,.132,.17),Color("b08239"))
		for i in 6:
			var line:=Props.block(frame,Vector3(side*.72,.075,-half+.28+.48*i),Vector3(.5,.036,.22),Color("c78d40"))
			line.rotation.y=.35
	Props.block(frame,Vector3(0,2.48,0),Vector3(.72,.37,slot.size.y+.55),Color("484e4c"))
	Props.block(frame,Vector3(0,2.51,0),Vector3(.77,.106,slot.size.y-.13),Color("9a582a"))
	for i in 12:
		Props.block(panel,Vector3(0,.092+i*.19,0),Vector3(.19,.19,slot.size.y),Color("813e32") if i%3 else Color("70362d"))
		Props.block(panel,Vector3(0,.17+i*.19,0),Vector3(.213,.028,slot.size.y),Color("252f30"))
		if i in [2,3,4,5]:
			for side in [-1,1]:
				Props.block(panel,Vector3(.108,.094+i*.19,side*(.09+.18*(5-i))),Vector3(.014,.145,.32),Color("d4bb8e"))
	Props.block(frame,Vector3(.39,2.52,0),Vector3(.12,.19,.77),Color("202829"))
	Props.block(frame,Vector3(.46,2.52,0),Vector3(.05,.116,.63),Color("ffda89"))
	Props.block(panel,Vector3(0,.08,0),Vector3(.25,.14,slot.size.y),Color("ad7333"))
	cartridge=Node3D.new()
	Props.block(cartridge,Vector3.ZERO,Vector3(.95,.53,.46),Color("202d30"))
	Props.block(cartridge,Vector3.ZERO,Vector3(1.02,.34,.35),Color("95532e"))
	for offset in [-.08,.08]:
		Props.block(cartridge,Vector3(0,offset,0),Vector3(1.055,.078,.313),Color("84ddc9"))
	# Roll-up slats, posts and motor share the actor cutaway, never the wall aperture.
	frame=Props.bake(frame)
	frame.position=Vector3(slot.get_center().x,0.,slot.get_center().y)
	stage.add_child(frame)
	stage.lamp(frame.position+Vector3(.92,2.32,0),"ffaf5e",1.78,3.45)
	panel=Props.bake(panel)
	cartridge=Props.bake(cartridge)
	frame.add_child(panel)
	frame.add_child(cartridge)
	cartridge.position=Vector3(0,.97,-half)
	for part in [panel,frame,cartridge]:part.material_override=cutaway
	var runtime:Dictionary=stage.arena.state.expedition.maps.armory
	lift=1. if runtime.get("shutter","")=="raised" else 0.
	update(stage,0.)

func update(stage,dt:float):
	var status:String=stage.arena.state.expedition.maps.armory.get("shutter","")
	cartridge.visible=status!="removed"
	lift=move_toward(lift,1. if status=="raised" else 0.,dt*6.)
	panel.scale.y=maxf(.025,1.-lift)
	panel.position.y=2.28*lift
	cutaway.set_shader_parameter("actors",stage.cutouts)
	cutaway.set_shader_parameter("actor_count",stage.mask.get_shader_parameter("actor_count") if dt>0. else 0)
