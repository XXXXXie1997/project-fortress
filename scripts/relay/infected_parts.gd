extends RefCounted

const Blocks=preload("res://scripts/relay/armory_models.gd")
static var sac:Mesh
static var glob:Mesh

static func drop()->Mesh:
	if not glob:
		glob=Blocks.voxel_mesh([[0.,0.,0.,.119,.098,.153,"99632d"],[.014,.034,.01,.118,.087,.119,"e4b740"],
			[-.02,.079,.017,.048,.022,.052,"ffec95"]])
	return glob

# The dark folds remain visible around the swollen amber lobes. Model space +Z is the face.
static func throat()->Mesh:
	if sac:return sac
	var blocks:=[
		[0.,-.022,-.067,.42,.21,.25,"473b31"],
		[0.,.021,.099,.24,.184,.161,"6a5426"],
		[-.024,.04,.136,.176,.112,.14,"bc902a"],
		[-.012,.097,.131,.092,.022,.046,"f2d87b"]]
	for side in [-1.,1.]:
		blocks.append_array([
			[side*.179,.012,-.016,.153,.173,.251,"775b22"],
			[side*.19,.038,-.016,.122,.19,.176,"ac8228"],
			[side*.193,.068,-.016,.128,.122,.137,"c8ae4f"],
			[side*.182,.128,-.038,.059,.025,.062,"efe09e"],
			[side*.235,.011,.048,.054,.07,.055,"553d29"],
			[side*.154,-.094,.057,.073,.076,.076,"816325"],
			[side*.104,.014,.168,.043,.05,.029,"473421"]])
	sac=Blocks.voxel_mesh(blocks)
	return sac

static func inflate(v:Dictionary,pitch:float,lift:float,release:float):
	var growth:=lift*(1.-release)
	v.sac.position=v.fig.head.position+Vector3(0.,-.163-.04*growth,.033+.075*growth)
	v.sac.rotation.x=pitch*.45
	v.sac.scale=Vector3(.93+.64*growth,.88+.73*growth,1.+.62*growth)*(1.-.52*v.dead)

static var tools:Mesh
static func pack()->Mesh:
	if tools:return tools
	var b:=[
		[0.,-.02,0.,.63,.49,.31,"40362e"],
		[0.,-.035,-.06,.59,.418,.28,"855037"],
		[0.,.119,-.047,.64,.178,.34,"b56a34"],
		[0.,.189,-.046,.62,.061,.335,"cb8745"],
		[0.,-.02,-.22,.29,.035,.024,"4d392a"],
		[0.,.03,-.24,.071,.09,.035,"d7b375"],
		[0.,-.107,-.22,.24,.10,.046,"6d4434"],
		[-.245,.284,-.009,.071,.23,.08,"596367"],
		[-.245,.388,-.009,.14,.066,.08,"99a4a6"],
		[-.287,.435,-.009,.048,.073,.08,"b3bbac"],
		[-.198,.435,-.009,.048,.073,.08,"b3bbac"],
		[.236,.267,-.056,.048,.167,.053,"566063"],
		[.236,.362,-.056,.104,.159,.098,"c08631"],
		[.236,.424,-.056,.11,.041,.103,"e9c167"]]
	b.append_array([[0.,-.01,.16,.602,.431,.037,"825034"],
		[0.,.127,.185,.601,.135,.032,"bd783d"],
		[0.,-.09,.19,.232,.148,.043,"9b5c36"],
		[0.,.03,.222,.087,.148,.044,"debc78"],
		[0.,.012,.247,.06,.037,.017,"493631"]])
	for sign_x in [-1.,1.]:
		b.append_array([[sign_x*.195,.004,.21,.063,.46,.042,"d2b575"],
			[sign_x*.195,-.034,.236,.093,.097,.025,"403f32"],
			[sign_x*.195,-.024,.253,.068,.033,.024,"979886"]])
		b.append_array([[sign_x*.195,.0,-.044,.069,.51,.39,"2b2c27"],
			[sign_x*.195,.024,-.059,.05,.495,.383,"e1c181"],
			[sign_x*.195,-.076,-.25,.082,.069,.054,"514733"],
			[sign_x*.195,-.07,-.28,.067,.025,.017,"b1ae86"]])
	# Side pouch and hanging socket bar remain readable as the carrier runs towards the camera.
	b.append_array([
		[.347,-.039,.019,.169,.326,.267,"62452f"],
		[.362,-.072,.115,.154,.217,.116,"b87735"],
		[.364,.015,.136,.178,.067,.099,"e1a854"],
		[.365,-.03,.191,.05,.088,.026,"463522"],
		[.352,.113,.022,.095,.33,.104,"5a5c53"],
		[.367,.219,.022,.155,.095,.127,"a2aea8"],
		[.367,.252,.022,.123,.067,.098,"d4d2b3"],
		[.43,-.018,-.09,.054,.536,.058,"899593"],
		[.43,-.28,-.09,.119,.098,.085,"b0b6a6"],
		[.43,.224,-.09,.093,.157,.087,"dd9539"],
		[.43,.305,-.09,.093,.042,.087,"ebc678"]])
	tools=Blocks.voxel_mesh(b)
	return tools

static func swing_pack(v:Dictionary,data:Dictionary,pitch:float,stride:float):
	v.pack.visible=v.dead==0.
	if not v.pack.visible:return
	var f:Dictionary=data.get("flight",{})
	var phase:float=f.get("stride",0.)*TAU/stride
	var bob:=sin(phase)
	v.pack.position=Vector3(.395+bob*.068,.817+absf(bob)*.091,-.155+sin(pitch)*.12)
	v.pack.rotation=Vector3(pitch*.65-.14+.12*cos(phase),-.88+bob*.21,-.21+.18*bob)

static var opening:Mesh
static func drain()->Mesh:
	if opening:return opening
	var b:=[
		[0.,0.,0.,1.49,.026,1.43,"4b483b"],
		[0.,.022,0.,1.23,.022,1.19,"181e1c"],
		[0.,.038,0.,1.10,.021,1.05,"090c0d"],
		[.619,.076,0.,.123,.113,1.35,"74634a"],
		[-.619,.04,0.,.085,.052,1.34,"766b59"]]
	for side in [-1.,1.]:
		b.append([0.,.056,side*.62,1.245,.075,.073,"957959"])
		b.append([.928,.267,side*.563,.068,.435,.056,"403c32"])
	for i in 7:
		b.append([.878,.24,i*.169-.507,.065,.39,.058,"6b5540" if i%2 else "4e4a3d"])
	for y in [.132,.416]:
		b.append([.88,y,0.,.107,.053,1.187,"99805e"])
	opening=Blocks.voxel_mesh(b)
	return opening
