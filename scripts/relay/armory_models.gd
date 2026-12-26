extends RefCounted
## 枪身、插架与护板共用褪色防锈漆。三道绝缘箍是贯穿枪在物品格与场景中的识别点。
static var meshes:Dictionary={}
const Iron:="252f33"
const Edge:="5e7376"
const Rust:="813922"
const Enamel:="d68c42"
const Cell:="8edcc9"

static func beam():
	var blocks:=[
		[-.002,.017,-.173,.063,.062,.252,Iron],[0.,-.008,-.286,.078,.134,.053,Edge],
		[0.,.031,-.19,.075,.057,.178,"495354"],[0.,-.061,-.017,.055,.145,.062,Iron],
		[0.,0.,.071,.098,.117,.29,Iron],[0.,.035,.078,.102,.054,.247,Edge],
		[0.,-.066,.088,.072,.101,.068,"454844"],[0.,.085,.006,.06,.055,.11,Iron],
		[0.,.085,-.055,.052,.034,.019,Cell],[0.,.013,.395,.043,.038,.433,Iron],
		[0.,.013,.573,.091,.115,.082,Iron],[0.,.013,.612,.062,.06,.009,Cell]]
	for side in [-1,1]:
		blocks.append([.038*side,.013,.37,.033,.078,.357,Edge])
		blocks.append([.057*side,.017,.37,.009,.019,.342,Cell])
	for z in [.213,.301,.389]:
		blocks.append([0.,.01,z,.132,.128,.036,Rust])
		blocks.append([0.,.042,z,.134,.067,.031,Enamel])
	return blocks

# 共用肩托、两处握点和机匣。短脉冲看三道散热窗，跳弧看外伸电极。
static func repeater(arc:bool):
	var blocks:Array=beam().slice(0,9)
	blocks.append_array([[0.,.012,.236,.124,.118,.194,Iron],[0.,-.044,.167,.089,.041,.118,"48504d"]])
	if arc:
		blocks.append_array([[0.,.016,.249,.145,.093,.121,"436772"],[0.,.01,.322,.13,.143,.045,Enamel]])
		for side in [-1.,1.]:
			blocks.append([side*.059,.015,.403,.034,.052,.151,Iron])
			blocks.append([side*.059,.015,.465,.041,.063,.036,"a5f5ed"])
			blocks.append([side*.074,.016,.245,.007,.038,.099,Cell])
			blocks.append([side*.062,.044,.364,.041,.019,.073,Edge])
	else:
		blocks.append_array([[0.,.035,.232,.135,.084,.185,"93452a"],[0.,.013,.355,.064,.065,.124,Iron],
			[0.,.013,.405,.095,.089,.032,Edge],[0.,.013,.424,.034,.035,.009,"ffe9a9"]])
		for z in [.176,.232,.288]:
			blocks.append([0.,.036,z,.138,.092,.031,Iron])
			blocks.append([0.,.045,z,.141,.061,.016,"ffb055"])
	return blocks

static func shield():
	var blocks:=[[0.,0.,0.,.755,.862,.11,"333c3b"],[-.012,.062,.05,.704,.682,.045,"556061"],
		[0.,-.391,.051,.75,.095,.06,Rust],[0.,.42,.01,.69,.069,.114,Edge],
		[0.,.155,.076,.42,.095,.025,Iron],[0.,.158,.092,.306,.024,.01,"141714"],
		[-.18,-.169,.081,.235,.056,.018,Enamel],[-.18,-.245,.081,.235,.031,.018,Enamel]]
	for side in [-1.,1.]:
		blocks.append([side*.337,-.018,.065,.068,.884,.078,Iron])
		blocks.append([side*.337,-.446,.066,.067,.115,.071,Edge])
		for y in [-.19,-.088]:blocks.append([side*.373,y,.054,.036,.048,.156,Enamel])
		for y in [-.31,.27]:blocks.append([side*.337,y,.117,.046,.052,.024,"ac9d7c"])
	return blocks

static func stand():
	var blocks:=[[0.,.29,0.,1.66,.58,.71,Iron],[0.,.64,0.,1.77,.1,.85,Edge],
		[0.,.952,-.274,1.63,.631,.091,"414544"],[0.,1.283,-.276,1.7,.08,.12,Rust]]
	for x in [-.714,.714]:
		blocks.append([x,.31,.363,.132,.56,.038,Rust])
		blocks.append([x,.519,.385,.105,.115,.016,Enamel])
		blocks.append([x,1.,-.211,.09,.535,.083,Iron])
	for x in [-.39,.36]:blocks.append([x,.828,0.,.088,.282,.128,Iron])
	for i in 3:blocks.append([-.114+.114*i,.41,.372,.065,.152,.041,Enamel])
	return blocks

static func mesh(id:String)->Mesh:
	if meshes.has(id):return meshes[id]
	var blocks:Array
	match id:
		"lance":blocks=beam()
		"arc","pulse":blocks=repeater(id=="arc")
		"pavise":blocks=shield()
		"stand":blocks=stand()
	meshes[id]=voxel_mesh(blocks)
	return meshes[id]

static func voxel_mesh(blocks:Array)->Mesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit:=BoxMesh.new().surface_get_arrays(0)
	for b in blocks:
		var tint:=Color(b[6]).srgb_to_linear()
		for i in unit[Mesh.ARRAY_INDEX]:
			tool.set_color(tint)
			tool.set_normal(unit[Mesh.ARRAY_NORMAL][i])
			tool.add_vertex(Vector3(b[0],b[1],b[2])+Vector3(b[3],b[4],b[5])*unit[Mesh.ARRAY_VERTEX][i])
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.84
	tool.set_material(mat)
	return tool.commit()

static func display_rack(stand_node:MeshInstance3D)->MeshInstance3D:
	stand_node.mesh=mesh("stand")
	stand_node.rotation.y=.47
	var gun:=MeshInstance3D.new()
	stand_node.add_child(gun)
	gun.mesh=mesh("lance")
	gun.position=Vector3(-.235,1.01,.02)
	gun.rotation.y=PI*.5
	gun.scale=Vector3.ONE*1.51
	return gun

static func icon(id:String="lance")->Texture2D:
	# 40 像素斜视物品图。先绘制局部坐标，再逐像素压实轮廓以免斜线出现孔洞。
	var rects:=[
		[0,-2,10,3,"35414c"],[0,-2,9,-2,"81949c"],[1,1,3,2,"596a70"],[0,-3,1,4,"485567"],
		[10,2,12,7,"32444d"],[10,4,10,7,"758489"],[16,3,18,6,"5c686d"],
		[9,-3,23,3,"313e50"],[10,-3,23,-2,"6b818b"],[11,-3,19,-3,"b3c9ce"],
		[11,0,18,1,"192d3e"],[12,0,15,0,"82e8d8"],[15,-5,20,-4,"4b5c6b"],
		[14,-5,15,-4,"a8ece7"]]
	if id=="arc":
		rects.append_array([[20,-4,28,4,"41717d"],[21,-4,28,-3,"b4dfd6"],[21,-1,27,1,"184151"],
			[22,0,26,0,"7ff6ee"],[28,-4,30,4,"b96732"],[28,-4,29,2,"ffbe61"]])
		for y in [-3,2]:
			rects.append_array([[31,y,37,y+1,"536a77"],[31,y,36,y,"aac7cb"],[36,y,38,y+1,"99fff3"]])
	elif id=="pulse":
		rects.append_array([[19,-4,30,3,"813e2b"],[20,-4,30,-4,"ffa657"],[31,-1,35,1,"4c5e66"],
			[31,-1,34,-1,"a1b5b7"],[34,-2,36,2,"84979f"],[36,-1,36,1,"ffe9a9"]])
		for x in [20,24,28]:
			rects.append_array([[x,-3,x+2,3,"24303c"],[x,-2,x+1,1,"ff9b42"],[x,-2,x,0,"ffe49d"]])
	else:
		rects.append_array([[22,-2,37,2,"334757"],[22,-2,36,-2,"adc0c7"],
		[22,0,36,0,"64bdbf"],[35,-3,38,3,"475565"],[35,-3,37,-3,"b3c9cc"],
		[38,-1,38,1,"ccfff3"]])
		for x in [21,25,29]:
			rects.append([x,-3,x+1,3,"ad532e"])
			rects.append([x,-3,x+1,0,"ed9947"])
			rects.append([x,-3,x,-2,"ffe3a1"])
	var img:=Image.create(40,40,false,Image.FORMAT_RGBA8)
	for y in 40:
		for x in 40:
			var v:=(Vector2(x,y)-Vector2(3,30)).rotated(.604).round()
			for r in rects:
				if v.x>=r[0] and v.y>=r[1] and v.x<=r[2] and v.y<=r[3]:img.set_pixel(x,y,Color(r[4]))
	for y in range(1,39):
		for x in range(1,39):
			if img.get_pixel(x,y).a==0.:continue
			if img.get_pixel(x,y)==Color("0b111b"):continue
			for dx in [-1,0,1]:
				for dy in [-1,0,1]:
					if img.get_pixel(x+dx,y+dy).a==0.:img.set_pixel(x+dx,y+dy,Color("0b111b"))
	return ImageTexture.create_from_image(img)
