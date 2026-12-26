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
