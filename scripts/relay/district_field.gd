extends "res://scripts/relay/field.gd"
## Hardstand and abandoned avenues. Keep all tall scenery on existing boundaries.
var urban:=false

func site():
	urban=geometry.content.id=="city"
	var lib=load("res://assets/runtime/relay/districts.glb").instantiate()
	for node in lib.get_children():
		if node is MeshInstance3D:parts[node.name]=node.mesh
	lib.free()
	super.site()

func ground(extent:Vector2):
	for x in range(-54,int(extent.x)+54,2):
		for z in range(-54,int(extent.y)+54,2):
			var p:=Vector2(x+1,z+1)
			var outside:=not Rect2(Vector2.ZERO,extent).grow(9.).has_point(p)
			if outside or belongs(p,plots,-.9) or belongs(p,roads,-.9):
				batch("Paving" if urban else "Mud",x,z)
			elif not urban and sin(x*.54)+cos(z*.44)>.9:
				batch("Mud",x,z)
			else:
				batch("Court"+str(seed_gen.randi_range(0,4)),p.x,p.y,1.,seed_gen.randi_range(0,3)*PI*.5)
	for i in 220:
		var p:=Vector2(rand(-5,extent.x+5),rand(-5,extent.y+5))
		if belongs(p,plots,.26):continue
		if belongs(p,roads):
			batch("Crack",p.x,p.y,rand(.33,1.),rand(0,TAU),.056)
			continue
		batch("Puddle" if i%5==0 else "Crack",p.x,p.y,rand(.39,1.31),rand(0.,TAU),.032)
		for j in 7:
			var at:=p+Vector2(rand(-1.,1.),rand(-.6,.6))
			if belongs(at,plots):continue
			var id:String=["Leaves","Straw","Rubble","Grass","Leaves","Dry","Grass"][j]
			batch(id,at.x,at.y,rand(.18,.67),rand(0.,TAU),.02)
	for r in plots:
		for side in [-1,1]:
			for i in range(1,int(r.size.y),2):
				var p:=Vector2(r.get_center().x+side*(r.size.x*.5+.78),r.position.y+i)
				if belongs(p,roads,.45):continue
				if i%4==1:batch("Drain",p.x,p.y,.87,PI*.5,.015)
				for j in 8:
					batch("Grass" if j%3 else "Rubble",p.x+rand(-.55,.56),p.y+rand(-1.,1.),rand(.21,.62))
		var door:=Vector2(r.get_center().x,r.end.y)
		for j in [0,1]:batch("Chevron",door.x,door.y+.51+j*.78,.74,PI*.5,.041)
		for i in range(1,int(r.size.x),2):
			if absf(i-r.size.x*.5)>1.45:batch("Hatch",r.position.x+i,r.end.y+.48,.86,0.,.016)
	for r in roads:
		var horizontal:=r.size.x>r.size.y
		var dir:=Vector2.RIGHT if horizontal else Vector2.DOWN
		var across:=Vector2.DOWN if horizontal else Vector2.RIGHT
		var n:=int(dir.dot(r.size))
		for k in range(1,n,2):
			var pos:=r.position+dir*k+across*across.dot(r.size)*.5
			if belongs(pos,plots,1.):continue
			var yaw:=0. if horizontal else -PI*.5
			if k%8 in [3,5]:batch("Track",pos.x,pos.y,1.,yaw,.038)
			if k%6==1:batch("Drain",pos.x+across.x,pos.y+across.y,.63,yaw,.036)

func obstruction(r:Rect2):
	var p:=r.get_center()
	if belongs(p,plots):
		var counter:=unique("Counter",p.x,p.y)
		counter.scale=Vector3(r.size.x*.5,1.,r.size.y/.43)
		return
	if not urban:
		super.obstruction(r)
		return
	var n:=ceili(r.size.x*.5)
	for i in n:
		var x:=r.position.x+(i+.5)*r.size.x/n
		var piece:=unique("Divider",x,p.y)
		piece.scale=Vector3(r.size.x/n*.49,1.,r.size.y*2.)
		batch("Rubble",x,p.y+.41,.54)

func edges(extent:Vector2):
	for dim in [0,1]:
		for side in [0,1]:
			var line:=.25 if side==0 else extent[1-dim]-.25
			var dir:=Vector2.RIGHT if dim==0 else Vector2.DOWN
			var across:=Vector2.DOWN if dim==0 else Vector2.RIGHT
			var yaw:=-PI*.5 if dim==1 else 0.
			for i in range(1,int(extent[dim]),2):
				var p:=dir*i+across*line
				var fence:=occluder("Divider" if urban else "DepotWall",p)
				fence.rotation.y=yaw
				if (i+1)%12==0:
					var obj:=occluder("Pole" if urban else "Flood",p)
					obj.rotation.y=yaw+PI*side
					lamp(Vector3(p.x,2.33,p.y),"ffbf81",1.75,4.76)
			var outward:=across*(1. if side else -1.)
			for i in range(-13,int(extent[dim])+13,2):
				var p:=dir*i+across*line+outward*2.67
				if urban:
					batch("Road",p.x-.99,p.y-.99,1.,0.,.024)
					batch("Dash",p.x,p.y,.87,yaw,.024)
				if i%12 in [3,9]:
					var obj:=occluder("Van" if urban else "Freight",p,rand(.91,1.11))
					obj.rotation.y=yaw+rand(-.3,.27)
				for j in 9:
					var bit:=p+outward*rand(-1.1,1.8)+dir*rand(-1.,1.)
					batch("Rubble" if j%2 else "Straw",bit.x,bit.y,rand(.25,.86),yaw,.044)
			for i in range(3,int(extent[dim])+1,9):
				var p:=dir*i+across*line
				if urban:
					# Keep the foreground low enough to read the entire edge street.
					p+=outward*(rand(16.,19.) if side else rand(7.5,10.))
					var building:=occluder("Tenement"+str(seed_gen.randi_range(0,1)),p,rand(.79,1.12))
					if side:building.scale.y*=.48
				else:
					p+=outward*rand(4.84,6.43)
					occluder("SentryBox",p)
					lamp(Vector3(p.x,2.25,p.y+1.),"ffab62",2.5,5.3)
					for j in 3:
						var at:=p+dir*3.+outward*j*1.47
						batch("Freight",at.x,at.y,1.,yaw)
	if not urban:
		for x in [4.,32.]:
			for j in 3:
				for z in [33.,36.]:
					batch("Hatch",x+2*j,z,1.,0.,.02)
		for x in [9.,25.,32.]:batch("Stencil",x,27.,1.,0.,.01)
