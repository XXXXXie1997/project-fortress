extends RefCounted
## 仅在挥动时记录模型经过的位置。和场景一起做深度测试，不参与命中计算。
const Lifetime := .082
var ribbon := ImmediateMesh.new()
var surface := StandardMaterial3D.new()
var samples:Array[Dictionary] = []

func setup(stage:Node3D):
	surface.vertex_color_use_as_albedo = true
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node := MeshInstance3D.new()
	node.mesh = ribbon
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(node)

func tick(dt:float, prop:MeshInstance3D, phase:float):
	if phase>=.68 or phase<.05:
		if not samples.is_empty():
			samples.clear()
			ribbon.clear_surfaces()
		return
	for entry in samples: entry.age+=dt
	while not samples.is_empty() and samples.front().age>=Lifetime:
		samples.pop_front()
	ribbon.clear_surfaces()
	if phase<.47:
		var edge := prop.mesh.get_aabb().end.z
		var tip := prop.to_global(Vector3(0,0,edge))
		if not samples.is_empty() and tip.distance_to(samples.back().tip)>.85: samples.clear()
		samples.append({"age":0.,"tip":tip,"inner":prop.to_global(Vector3(0,0,edge*.59))})
	if samples.size()<2:return
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,surface)
	for entry in samples:
		var strength:float=1.-entry.age/Lifetime
		ribbon.surface_set_color(Color(.87,.95,.96,.54*strength))
		ribbon.surface_add_vertex(entry.tip)
		ribbon.surface_set_color(Color(.72,.84,.85,0.))
		ribbon.surface_add_vertex(entry.inner)
	ribbon.surface_end()
