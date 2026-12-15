extends RefCounted
## Render the existing short-lived marks inside the 3D pass, behind feet and pickups.
const Blood=preload("res://scripts/art/blood_effects.gd")
const Pool=[
	Vector3(0.,0.,.34),Vector3(-.16,.06,.21),Vector3(.15,-.07,.16),
	Vector3(-.21,-.09,.077),Vector3(.21,.13,.094),Vector3(.31,.08,.047),
	Vector3(-.34,.21,.052),Vector3(.11,-.24,.043)]
const Drops=[
	Vector3(.43,1.25,-.64),Vector3(-.76,.82,.35),Vector3(-.3,.2,1.12),
	Vector3(.79,.55,.37),Vector3(.22,-.86,.66),Vector3(-.62,-.5,-.38)]
const Reds=[Color("6c3028"),Color("5b2421"),Color("7e3228"),Color("8e3b2d")]
var pools:MultiMesh
var mist:MultiMesh
var slots:Dictionary={}

# Allocate the colored geometry during world setup. Creating a new material
# variant on the first hit can block the renderer for a complete frame.
func setup(stage):
	pools=batch(stage,Blood.MAX_STAINS*Pool.size())
	mist=batch(stage,Blood.MAX_BURSTS*Drops.size())

func batch(stage,amount:int)->MultiMesh:
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.85
	var box:=BoxMesh.new()
	box.material=material
	var parts:=MultiMesh.new()
	parts.transform_format=MultiMesh.TRANSFORM_3D
	parts.use_colors=true
	parts.mesh=box
	parts.instance_count=amount
	parts.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	node.multimesh=parts
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(node)
	return parts

func sync(stage):
	var blood=stage.arena.blood_visual
	if not is_instance_valid(blood) or (blood.stains.is_empty() and blood.bursts.is_empty()):
		if pools!=null and pools.visible_instance_count:
			pools.visible_instance_count=0
			slots.clear()
		if mist!=null and mist.visible_instance_count:mist.visible_instance_count=0
		return
	var ground:=0
	var airborne:=0
	var field:bool="geometry" in stage
	for source in blood.stains.values():
		source.visibility_layer=0
		if not source.visible or (field and not stage.geometry.scenery.visible_at(source.position)):continue
		var key:int=source.get_instance_id()
		if slots.get(ground,0)!=key:
			slots[ground]=key
			var center:Vector3=stage.flat(source.position+Vector2.DOWN)
			var sign_x:=1. if source.frame==2 else -1.
			for i in Pool.size():
				var piece:Vector3=Pool[i]
				var base:=Basis.from_scale(Vector3(piece.z,.009,piece.z*.79))
				var at:=center+Vector3(piece.x*sign_x,.066+i*.0008,piece.y)
				pools.set_instance_transform(ground+i,Transform3D(base,at))
				pools.set_instance_color(ground+i,Reds[i%Reds.size()])
		ground+=Pool.size()
	for burst in blood.bursts:
		var source:Sprite2D=burst.node
		source.visibility_layer=0
		var pos:=source.position+Vector2.DOWN*24.
		if not source.visible or (field and not stage.geometry.scenery.visible_at(pos)):continue
		var t:float=burst.age
		var center:Vector3=stage.flat(pos)+Vector3.UP*(.71-9.81*t*t)
		for i in Drops.size():
			var size:=maxf(.008,(.084-.006*i)*(1.-t*3.4))
			var base:=Basis.from_scale(Vector3.ONE*size).rotated(Vector3.UP,t*6.+i)
			mist.set_instance_transform(airborne,Transform3D(base,center+Drops[i]*t*1.65))
			mist.set_instance_color(airborne,Color("c54b35") if i%2 else Color("912a24"))
			airborne+=1
	if pools!=null:pools.visible_instance_count=ground
	if mist!=null:mist.visible_instance_count=airborne
