extends RefCounted
## Small original, non-colliding story details in field/yard cell units.
const Road = preload("res://scripts/game/session/road_story.gd")

static func block(parent:Node3D, at:Vector3, size:Vector3, color:Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = .92
	box.material = surface
	part.mesh = box
	part.position = at
	parent.add_child(part)
	return part

static func plate(parent:Node3D) -> Node3D:
	var sign := Node3D.new()
	parent.add_child(sign)
	sign.rotation.y = PI*.25
	sign.rotation.z = -.09
	block(sign, Vector3.ZERO, Vector3(.88,.56,.085),Color("432e26"))
	block(sign, Vector3(0,0,.052), Vector3(.81,.49,.035),Color("29494a"))
	# Chipped enamel number 17. The bent arrow points back down the road.
	var ink := Color("e0cd9b")
	for bar in [[-.19,.04,.05,.24],[-.23,.13,.08,.05],[-.19,-.075,.15,.05],
			[.06,.14,.21,.05],[.13,.063,.05,.12],[.08,-.018,.05,.09],[.03,-.09,.05,.09]]:
		block(sign,Vector3(bar[0],bar[1],.076),Vector3(bar[2],bar[3],.018),ink)
	block(sign,Vector3(.235,-.16,.076),Vector3(.18,.036,.018),ink)
	block(sign,Vector3(.154,-.16,.078),Vector3(.045,.1,.018),ink)
	return sign

# Bake the two states into static vertex-coloured meshes for the field cutaway shader.
static func bake(parts:Node3D) -> MeshInstance3D:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part:MeshInstance3D in parts.find_children("*","MeshInstance3D",true,false):
		var pose:=part.transform
		var node:=part.get_parent()
		while node!=parts:
			pose=node.transform*pose
			node=node.get_parent()
		var arrays:=part.mesh.surface_get_arrays(0)
		var color:Color=part.mesh.material.albedo_color.srgb_to_linear()
		for index in arrays[Mesh.ARRAY_INDEX]:
			surface.set_color(color)
			surface.set_normal((pose.basis*arrays[Mesh.ARRAY_NORMAL][index]).normalized())
			surface.add_vertex(pose*arrays[Mesh.ARRAY_VERTEX][index])
	parts.free()
	var model:=MeshInstance3D.new()
	model.mesh=surface.commit()
	return model

static func board_mesh(stage:Node3D,parts:Node3D,origin:Vector3) -> MeshInstance3D:
	var model:=bake(parts)
	model.position=origin
	model.rotation.y=.46
	model.scale=Vector3.ONE*.89
	stage.add_child(model)
	stage.hide_when_near(model)
	return model

static func roadside_board(stage:Node3D,origin:Vector3) -> Dictionary:
	var frame:=Node3D.new()
	for side in [-1,1]:
		block(frame,Vector3(.48*side,.51,-.11),Vector3(.11,1.02,.12),Color("45352b"))
		block(frame,Vector3(.48*side,.09,0),Vector3(.18,.16,.54),Color("47413a"))
	for i in 4:
		block(frame,Vector3(.012*(i%2),.32+i*.195,0),Vector3(1.24-.035*(i%3),.186,.093),
			Color("644a39") if i%2 else Color("594234"))
	for side in [-1,1]:
		for y in [.32,.905]:
			block(frame,Vector3(side*.48,y,.052),Vector3(.041,.041,.023),Color("929078"))
	var wood:=board_mesh(stage,frame,origin)
	wood.name="RoadsideBoard"
	var luggage:=Node3D.new()
	var sign:=keepsake(luggage,"plate")
	sign.position=Vector3(.06,.595,.103)
	sign.scale=Vector3.ONE*.99
	var roll:=block(luggage,Vector3(-.2,.14,.25),Vector3(.73,.25,.31),Color("727055"))
	block(roll,Vector3(0,.11,0),Vector3(.71,.07,.22),Color("83805f"))
	for side in [-1,1]:
		block(roll,Vector3(side*.22,.013,0),Vector3(.063,.285,.33),Color("413329"))
	var enamel:=board_mesh(stage,luggage,origin)
	enamel.name="RoadsidePlate"
	var drawing:=Node3D.new()
	var chalk:=Color("fff0c2")
	for side in [-1,1]:
		var slope:=block(drawing,Vector3(.196*side,.775,.064),Vector3(.515,.047,.016),chalk)
		slope.rotation.z=-side*.59
		block(drawing,Vector3(.287*side,.507,.064),Vector3(.044,.385,.016),chalk)
		block(drawing,Vector3(.074*side,.438,.064),Vector3(.04,.212,.016),chalk)
	block(drawing,Vector3(0,.334,.064),Vector3(.61,.044,.016),chalk)
	block(drawing,Vector3(0,.544,.064),Vector3(.188,.04,.016),chalk)
	block(drawing,Vector3(.233,.824,.064),Vector3(.058,.209,.016),chalk)
	var house:=board_mesh(stage,drawing,origin)
	house.name="ChalkHouse"
	return {"plate":enamel,"chalk":house,"wood":wood}

static func stop(parent:Node3D) -> Dictionary:
	var pole := Node3D.new()
	parent.add_child(pole)
	pole.position = Vector3(-.57,0,.54)
	block(pole,Vector3(0,.75,0),Vector3(.085,1.5,.085),Color("503d31"))
	block(pole,Vector3(0,.12,0),Vector3(.23,.24,.23),Color("574f44"))
	var pivot := Node3D.new()
	pole.add_child(pivot)
	pivot.position = Vector3(0,1.55,0)
	pivot.rotation.y = PI*.25
	var board := plate(pivot)
	board.rotation.y = 0.
	# Once a route has been chosen, the back of the enamel sign points east.
	block(board,Vector3(0,0,-.052),Vector3(.81,.49,.035),Color("6b4233"))
	var paint := Color("e1c591")
	block(board,Vector3(0,0,-.078),Vector3(.54,.065,.023),paint)
	for i in 3:
		for side in [-1,1]:
			block(board,Vector3(-.22+i*.065,side*(i+1)*.052,-.078),Vector3(.082,.056,.023),paint)
	block(pole,Vector3(0,1.87,0),Vector3(.26,.1,.25),Color("242e2d"))
	var lamp := block(pole,Vector3(0,1.97,0),Vector3(.15,.14,.15),Color("305244"))
	var mat:StandardMaterial3D = lamp.mesh.material
	mat.emission_enabled = true
	mat.emission = Color("9aeebb")
	return {"pivot":pivot,"lamp":mat,"initialized":false}

static func update_stop(sign:Dictionary, s:Dictionary, elapsed:float, dt:float) -> void:
	var target := PI*.25 + (PI if Road.locked(s) else 0.)
	var pivot:Node3D = sign.pivot
	pivot.rotation.y = rotate_toward(pivot.rotation.y,target,dt*6.) if sign.initialized else target
	sign.initialized = true
	sign.lamp.emission_energy_multiplier = signal_level(s,elapsed)

static func keepsakes(model:Node3D, mask:int) -> void:
	if mask==0: return
	var rail := Node3D.new()
	rail.name = "Keepsakes"
	model.add_child(rail)
	rail.position = Vector3(0,1.22,1.03)
	block(rail,Vector3.ZERO,Vector3(1.53,.048,.065),Color("3d3026"))
	for i in 3:
		if mask & (1<<i):
			var item := keepsake(rail,["ticket","plate","tag"][i])
			item.position = Vector3((i-1)*.51,-.15 if i==1 else -.18,.07)

# Same object in the station book and on the terminal rail.
static func keepsake(parent:Node3D,kind:String) -> Node3D:
	if kind=="ticket":
		var ticket := block(parent,Vector3.ZERO,Vector3(.3,.38,.044),Color("b89e71"))
		ticket.rotation.z = .13
		block(ticket,Vector3(0,.09,.028),Vector3(.3,.054,.025),Color("8f4631"))
		block(ticket,Vector3(-.03,.016,.028),Vector3(.19,.016,.014),Color("645240"))
		for n in 3:
			block(ticket,Vector3(-.09+.09*n,-.05,.028),Vector3(.048,.028,.025),Color("514b39"))
		for n in 6:
			block(ticket,Vector3(-.123+.049*n,-.122,.028),Vector3(.024,.012,.012),Color("735e45"))
		return ticket
	if kind=="plate":
		var sign := plate(parent)
		sign.rotation = Vector3(0,0,-.08)
		sign.scale = Vector3.ONE*.61
		return sign
	var tag := block(parent,Vector3.ZERO,Vector3(.24,.34,.05),Color("a8b09b"))
	tag.rotation.z = -.14
	block(tag,Vector3(0,.12,.032),Vector3(.046,.046,.024),Color("44382a"))
	block(tag,Vector3(0,.17,.049),Vector3(.022,.117,.019),Color("9a724e"))
	for n in 3:
		block(tag,Vector3(-.016,.04-.063*n,.031),Vector3(.146-n*.022,.022,.022),Color("495345"))
	return tag

static func emergency_strip(parent:Node3D,at:Vector3) -> void:
	var housing := block(parent,at,Vector3(.33,.09,.19),Color("293735"))
	var lamp := block(housing,Vector3(0,.052,0),Vector3(.24,.036,.13),Color("609782"))
	var mat:StandardMaterial3D = lamp.mesh.material
	mat.emission_enabled = true
	mat.emission = Color("63dab1")
	mat.emission_energy_multiplier = 1.45
	block(housing,Vector3(0,.075,0),Vector3(.025,.02,.15),Color("43534f"))

# The approach is independent of the room's roof.
static func clinic_entrance(stage:Node3D,threshold:Vector3,night:bool) -> void:
	var trail := Node3D.new()
	trail.name = "ClinicApproach"
	trail.position = threshold
	stage.add_child(trail)
	if night:
		for j in 4:
			emergency_strip(trail,Vector3(.48,.095,.14+j*.81))
		var light := OmniLight3D.new()
		light.position = Vector3(.48,.51,1.21)
		light.light_color = Color("65d9b6")
		light.omni_range = 2.2
		light.light_energy = .78
		trail.add_child(light)
	else:
		for j in 10:
			for side in [-1,1]:
				if j==8 and side==1:continue
				var x:float = .22*side-.25+clampf(j/3.,0.,1.)*.25
				var track := block(trail,Vector3(x,.077,-.38+j*.36),Vector3(.076,.016,.32 if j<7 else .2),
					Color("362f29" if (j+side)%3 else "574637"))
				if j<3:track.rotation.y = .23

static func clinic(parent:Node3D,night:bool) -> void:
	# Aligned to the record inside the clinic. The parent handles roof visibility.
	var marks := Node3D.new()
	marks.name = "Emergency" if night else "Tracks"
	parent.add_child(marks)
	if night:
		for i in 4:
			emergency_strip(marks,Vector3(-.54-i*.79,.095,1.+i*.62))
		var light := OmniLight3D.new()
		light.position = Vector3(.1,1.24,.38)
		light.light_color = Color("92d1bc")
		light.omni_range = 2.45
		light.light_energy = 1.85
		marks.add_child(light)
	else:
		for i in 9:
			for side in [-1,1]:
				var track := block(marks,Vector3(-.62-i*.355+side*.15,.065,.62+i*.36+side*.15),
					Vector3(.056,.017,.36),Color("493931" if i%3!=0 else "61564a"))
				track.rotation.y = -.77
		var trolley := Node3D.new()
		trolley.position = Vector3(-.92,0,.52)
		trolley.rotation.y = -.68
		marks.add_child(trolley)
		for side in [-1,1]:
			block(trolley,Vector3(side*.25,.36,-.36),Vector3(.038,.63,.044),Color("72645b"))
			block(trolley,Vector3(side*.25,.13,.26),Vector3(.08,.14,.14),Color("2d3538"))
		block(trolley,Vector3(0,.26,0),Vector3(.59,.08,.83),Color("696f6b"))
		block(trolley,Vector3(0,.665,-.36),Vector3(.53,.053,.053),Color("564845"))
	block(marks,Vector3(.32,.12,.45),Vector3(.38,.032,.56),Color("c4b68d"))

static func clock_model(parent:Node3D, at:Vector3) -> Node3D:
	var prop := Node3D.new()
	prop.name = "FreightClock"
	prop.position = at
	prop.rotation.y = PI*.25
	parent.add_child(prop)
	block(prop,Vector3(0,.11,0),Vector3(.94,.21,.72),Color("503d33"))
	block(prop,Vector3(0,.48,0),Vector3(.85,.71,.55),Color("405d5b"))
	for side in [-1,1]:
		block(prop,Vector3(.37*side,.48,.28),Vector3(.087,.7,.05),Color("986445"))
		block(prop,Vector3(.22*side,.88,0),Vector3(.065,.17,.09),Color("674535"))
	block(prop,Vector3(0,.97,0),Vector3(.51,.07,.1),Color("aa7950"))
	block(prop,Vector3(0,.53,.3),Vector3(.51,.49,.065),Color("cfb687"))
	block(prop,Vector3(0,.6,.343),Vector3(.045,.19,.024),Color("342f2b"))
	block(prop,Vector3(.078,.514,.343),Vector3(.185,.041,.024),Color("342f2b"))
	block(prop,Vector3(0,.14,.365),Vector3(.43,.11,.029),Color("b79563"))
	return prop

static func signal_level(s:Dictionary, elapsed:float) -> float:
	if Road.locked(s):
		return 1.7 if Road.bus(s).get("route")=="broadcast" else 0.
	var t := fmod(elapsed,2.65)
	return 3.4 if t<.2 or (t>.41 and t<.61) else .05
