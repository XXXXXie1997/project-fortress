extends RefCounted
## Field map and departure plan share the same projection and printed marks.
const Ink=Color("302f28")
const Faint=Color("817b62")
const Paper=Color("d7c99f")
const Rim=Color("594d36")
const Stamp=Color("8d3923")
const Gold=Color("ffd067")
const Mint=Color("92f1cc")
const Shadow=Color("131915d8")

static func quadrilateral(h,p:Vector2,s:Vector2,tilt:int,c:Color):
	var d:=Vector2(tilt,0)
	h.draw_colored_polygon(PackedVector2Array([p+d,p+Vector2(s.x,0)+d,p+s,p+Vector2(0,s.y)]),c)

static func sheet(h,r:Rect2,compact:=false):
	var x:=r.position.x
	var y:=r.position.y
	var w:=r.size.x
	var b:=r.end.y
	var a:=r.end.x
	var fold:=floorf(w/3.)
	var points:=PackedVector2Array([Vector2(x,y+5),Vector2(x+fold,y),Vector2(a-fold,y+4),Vector2(a,y+1),
		Vector2(a,b-16),Vector2(a-16,b),Vector2(a-fold,b-2),Vector2(x+fold,b-5),Vector2(x+5,b),Vector2(x,b-5)])
	var shade:=PackedVector2Array()
	for p in points:shade.append(p+Vector2(2,5))
	h.draw_colored_polygon(shade,Shadow)
	h.draw_colored_polygon(points,Paper)
	points.append(points[0])
	h.draw_polyline(points,Rim,1.)
	h.draw_colored_polygon(PackedVector2Array([Vector2(a-16,b-16),Vector2(a,b-16),Vector2(a-16,b)]),Color("a19676"))
	h.draw_colored_polygon(PackedVector2Array([Vector2(x+fold,y),Vector2(a-fold,y+4),Vector2(a-fold,b-2),Vector2(x+fold,b-5)]),Color("564c311d"))
	var step:=13 if compact else 22
	for u in range(8,int(w)-7,step):h.draw_line(Vector2(x+u,y+7),Vector2(x+u,b-10),Color("4035231c"))
	for v in range(9,int(r.size.y)-12,step):h.draw_line(Vector2(x+6,y+v),Vector2(a-10,y+v),Color("4035231c"))
	for u in [x+fold,a-fold]:
		h.draw_line(Vector2(u,y+3),Vector2(u,b-5),Color("50351944"))
		h.draw_line(Vector2(u+1,y+3),Vector2(u+1,b-5),Color("fff9da72"))
	quadrilateral(h,Vector2(x+11,y-2),Vector2(35 if compact else 61,11 if compact else 18),4,Color("ac955add"))
	quadrilateral(h,Vector2(a-53,y-2),Vector2(34,11 if compact else 18),-3,Color("95845cdc"))

static func shape(h,box:Array,project:Callable,face:Color,border:Color):
	var p:=Vector2(box[0],box[1])
	var x:=Vector2(box[2],0)
	var y:=Vector2(0,box[3])
	var ps:=PackedVector2Array()
	for corner in [p,p+x,p+x+y,p+y]:ps.append(project.call(corner))
	h.draw_colored_polygon(ps,face)
	ps.append(ps[0])
	h.draw_polyline(ps,border,1.)

static func terrain(h,region:Dictionary,project:Callable,compact:=false):
	shape(h,[0,0,region.size[0],region.size[1]],project,Color("75674426"),Faint)
	for road in region.roads:
		shape(h,road,project,Color("e9d7aa"),Color("847b60"))
		var r:=Rect2(road[0],road[1],road[2],road[3])
		var delta:=r.size*(Vector2.RIGHT if r.size.x>r.size.y else Vector2.DOWN)*.5
		h.draw_dashed_line(project.call(r.get_center()-delta),project.call(r.get_center()+delta),Faint,1.,2. if compact else 5.)
	for room in region.rooms:
		shape(h,room.rect,project,Color("776c50"),Ink)
		if not compact:
			var box:Array=room.rect
			shape(h,[box[0]+36,box[1]+36,box[2]-72,box[3]-72],project,Color("a59a76"),Color("534634"))
			shape(h,room.door,project,Paper,Paper)
	for barrier in region.barriers:shape(h,barrier,project,Faint,Ink)
	for tree in region.trees:h.draw_circle(project.call(Vector2(tree[0],tree[1])),1.5 if compact else 2.3,Color("68704c"))

static func pin(h,p:Vector2,kind:String,lit:bool,scale_factor:=1.):
	var ink:=Color("171b18")
	var tone:Color={"death":Color("f78d75"),"extraction":Mint,"objective":Gold,"spawn":Paper,"travel":Color("9ae9ea"),"exit":Paper}.get(kind,Faint)
	var r:=scale_factor*(8. if lit else 6.)
	if kind=="extraction":r=7.*scale_factor
	if kind in ["objective","death"]:
		var ring:=PackedVector2Array()
		for axis in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:ring.append(p+axis*(r+2.))
		h.draw_colored_polygon(ring,ink)
		ring.append(ring[0])
		if lit:h.draw_polyline(ring,Gold,1.5*scale_factor)
		if kind=="death":
			for axis in [Vector2.RIGHT,Vector2.DOWN]:h.draw_line(p-axis*.55*r,p+axis*.55*r,tone,2.*scale_factor)
		else:h.draw_circle(p,r*.53,tone if lit else Faint)
	elif kind=="extraction":
		h.draw_rect(Rect2(p-Vector2.ONE*(r+1),Vector2.ONE*(2*r+2)),ink)
		h.draw_rect(Rect2(p-Vector2.ONE*(r-2),Vector2.ONE*(2*r-4)),tone,false,2.*scale_factor)
		h.draw_line(p,p+Vector2.RIGHT*(r+1),tone,2.*scale_factor)
	elif kind=="spawn":
		h.draw_colored_polygon(PackedVector2Array([p+Vector2(-r,r*.68),p+Vector2(0,-r),p+Vector2(r,r*.68)]),ink)
		h.draw_circle(p+Vector2.DOWN,1.5*scale_factor,tone)
	else:
		h.draw_circle(p,r,ink)
		if kind=="travel":h.draw_circle(p,r*.6,tone)
		elif kind=="locked":h.draw_line(p-Vector2.ONE*r*.5,p+Vector2.ONE*r*.5,tone,2.)
		else:h.draw_polyline(PackedVector2Array([p+Vector2(-.3,-.6)*r,p+Vector2(.42,0)*r,p+Vector2(-.3,.6)*r]),Gold if lit else tone,2.)
