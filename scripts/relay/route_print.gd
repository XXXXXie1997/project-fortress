extends Control
## 与展开的折图使用同一张地区编号表。小景仅用来识别地区，不透露敌人或物资。
const Paper=preload("res://scripts/relay/route_paper.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Charcoal=Color("202724")
const Slate=Color("485653")
const Water=Color("99866b")
const Rust=Color("aa5335")
const Light=Color("ffe1a2")
var area:String
var number:int
var compact:bool
var jobs:bool
var has_drop:=false
var lit:=false
var ink:Color
var sky:Color
var sun:Color
var mid:Color

func attach(target:Control,code:String,index:int,multiple:bool,marked:bool):
	name="DistrictPrint"
	area=code
	number=index
	compact=multiple
	jobs=marked
	mouse_filter=MOUSE_FILTER_IGNORE
	target.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func select(active:bool):
	lit=active
	queue_redraw()

func chip(x:int,y:int,w:int,h:int,c:Color):
	draw_rect(Rect2(x,y,w,h),c)

func wire(a:Vector2i,b:Vector2i,dip:float,c:Color):
	for x in range(a.x,b.x+1):
		var t:=float(x-a.x)/float(b.x-a.x)
		var y:=roundi(lerpf(a.y,b.y,t)+4.*t*(1.-t)*dip)
		chip(x,y,1,1,c)

func pylon(x:int,y:int):
	chip(x,y,1,24-y,ink)
	chip(x-4,y+2,9,1,ink)
	for i in [-3,-1,2,4]:chip(x+i,y,1,3,ink)
	chip(x+1,y+5,2,5,ink)
	chip(x+1,y+5,1,1,Light)

func highway():
	# 断联公路，双排电杆在远处逐渐消失。桥下是路肩和中央隔离线。
	for i in 5:
		chip(3+i*3,17-i,18,2,Slate)
	chip(3,18,28,6,Slate)
	chip(29,13,3,11,mid)
	chip(28,12,5,2,mid)
	wire(Vector2i(0,4),Vector2i(17,5),2.,Slate)
	wire(Vector2i(17,5),Vector2i(31,12),1.5,ink)
	wire(Vector2i(31,12),Vector2i(40,17),1.,ink)
	pylon(17,3)
	chip(40,16,1,6,ink)
	chip(38,17,5,1,ink)
	chip(51,16,1,8,ink)
	chip(65,11,2,13,ink)
	chip(49,10,19,6,ink)
	chip(50,11,17,4,Slate)
	chip(54,12,6,1,Light)
	chip(62,12,2,2,Light)
	chip(0,21,80,11,ink)
	for y in 11:
		var x:=45-y*2
		chip(x-y,21+y,5+y*5,1,mid)
		chip(x-y,21+y,1+y/5,1,sky)
		if y in [0,2,4,5,8,9,10]:chip(47-y/3,21+y,1+y/4,1,Light)
	for j in 5:
		chip(53+j*5,21+j*2,6,2,ink)
		chip(54+j*5,21+j*2,3,1,Rust)
	for i in 4:chip(7+i*6,23,2,6,Slate)
	chip(0,24,32,1,sky)
	chip(0,25,29,2,Slate)

func hangar():
	# 工坊卷门、斜纹路障和哨塔。
	chip(0,17,80,15,ink)
	for i in 3:
		chip(54+i*3,10+i,2,13,ink)
	chip(54,5,1,9,ink)
	chip(49,9,17,2,ink)
	chip(51,11,13,6,ink)
	chip(52,12,11,2,sun)
	chip(57,12,1,2,ink)
	chip(50,16,16,2,Slate)
	chip(64,18,2,6,Slate)
	chip(73,10,1,12,ink)
	wire(Vector2i(65,10),Vector2i(79,9),3.,ink)
	chip(3,14,43,12,Slate)
	for i in 6:chip(4+i*3,14-i,42-i*5,1,ink)
	chip(16,14,25,12,ink)
	chip(18,15,21,11,Rust)
	for j in 4:chip(18,16+2*j,21,1,Color("653728"))
	chip(25,12,7,1,Light)
	for x in [13,42]:
		for j in 4:
			chip(x,15+3*j,2,2,ink)
			chip(x,16+3*j,2,1,Light)
	chip(0,26,80,1,mid)
	chip(9,27,49,1,Slate)
	for i in 7:
		chip(49+i*4,23,3,4,Water)
		chip(50+i*4,23,2,2,Light)
		chip(49+i*4,25,2,2,Light)
	chip(1,24,9,8,ink)
	chip(6,28,14,4,ink)
	chip(27,29,6,1,Water)
	chip(39,31,9,1,Water)

func ruins():
	# 破损的高楼、信号天线和近处断桥。
	for a in [[0,13,8],[8,10,6],[14,15,5],[19,9,8],[29,17,4],[42,13,5],[49,8,5],[55,16,8],[70,12,10]]:
		chip(a[0],a[1],a[2],24-a[1],mid)
	for a in [[8,17,6],[16,12,9],[28,6,12],[42,16,8],[56,11,9],[66,16,7]]:
		var x:int=a[0]
		var y:int=a[1]
		chip(x,y,a[2],26-y,ink)
		chip(x,y,2,21-y,Slate)
		for k in range(y+2,23,3):
			for j in range(x+3,x+a[2]-1,3):
				if (k*j+x)%7<4:chip(j,k,2,1,sun if (j+k)%6<2 else mid)
	chip(34,2,1,5,ink)
	chip(31,4,8,1,ink)
	chip(36,5,1,6,ink)
	chip(28,6,4,1,sky)
	chip(28,7,2,2,sky)
	chip(60,5,1,7,ink)
	chip(62,8,1,5,ink)
	chip(66,10,1,3,ink)
	chip(0,22,80,10,ink)
	chip(0,23,80,3,Slate)
	chip(30,22,19,5,ink)
	for i in 5:
		chip(19+i*2,24+i,10,1,Slate)
		chip(43+i*2,27-i,9,1,Slate)
	for i in 4:chip(3+i*18,26,3,6,Slate)
	chip(4,28,9,1,Water)
	chip(40,30,16,1,Water)

func _draw():
	var w:=112 if compact else 160
	var y:=roundi((size.y-64.)*.5)
	ink=Color("202b2c")
	sky=Color("e3c494") if lit else Color("abae98")
	mid=Color("827665") if lit else Color("677671")
	sun=Color("f09656") if lit else Color("cea467")
	draw_rect(Rect2(7,y-2,w+4,68),ink)
	draw_set_transform(Vector2(9,y),0,Vector2(w/80.,2))
	chip(0,0,80,32,sky)
	var sx:=44 if area=="suburbs" else (45 if area=="armory" else 51)
	for j in 12:
		var r:=roundi(sqrt(36.-pow(j-5.5,2)))
		chip(sx-r,3+j,2*r,1,sun)
	chip(3,10,24,1,Color("fff4cc59"))
	chip(35,11,41,1,Color("fff4cc59"))
	for i in 20:
		var h:=3+int((i*7+number*5)%9)
		chip(4*i,23-h,4,h,mid)
	match area:
		"suburbs":highway()
		"armory":hangar()
		"city":ruins()
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	# The stamp shares its number with the paper map even when missions reorder the list.
	draw_rect(Rect2(9,y,36,23),Paper.Stamp if lit else Charcoal)
	draw_string(Screen.headline(),Vector2(15,y+18),"%02d"%number,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Light)
	if has_drop:
		Paper.pin(self,Vector2(w+6,y+9),"death",true,1.2)
	if jobs:
		Paper.pin(self,Vector2(w+7,y+56),"objective",true,1.25)
	if compact:return
	var seam:=size.x-56.
	for n in range(7,int(size.y)-5,8):draw_rect(Rect2(seam,n,2,4),Color("1a211d66"))
	for dy in [0.,size.y]:draw_circle(Vector2(seam,dy),5,Color("161c1b"))
	var p:=Vector2(size.x-28,roundf(size.y*.5))
	var color:=Paper.Stamp if lit else Charcoal
	draw_line(p-Vector2(10,0),p+Vector2(8,0),color,3.)
	draw_polyline(PackedVector2Array([p+Vector2(1,-8),p+Vector2(9,0),p+Vector2(1,8)]),color,3.)
