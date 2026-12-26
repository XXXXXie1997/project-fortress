extends RefCounted
## 40 px, same silhouettes at half scale in the quick slots.
const Parts:=["focus_ring","quick_sight","light_stick","glue_flask"]
const Ink:=Color("09121b")
const Shade:=Color("1b2934")
const Iron:=Color("435666")
const Steel:=Color("819394")
const Edge:=Color("ced4bf")
const Rust:=Color("9c4d24")
const Copper:=Color("dc7d31")
const Amber:=Color("ffcd73")
const Teal:=Color("217579")
const Ice:=Color("65f4d0")
const White:=Color("efffdf")
static var cache:={}
var img:=Image.create(40,40,false,Image.FORMAT_RGBA8)

static func icon(id:String)->Texture2D:
	if not cache.has(id):
		var sprite:=new()
		match id:
			"focus_ring":sprite.ring()
			"quick_sight":sprite.sight()
			"light_stick":sprite.stick()
			"glue_flask":sprite.flask()
		cache[id]=ImageTexture.create_from_image(sprite.img)
	return cache[id]

func bar(x:int,y:int,w:int,h:int,c:Color):
	img.fill_rect(Rect2i(x,y,w,h),c)

func oval(x:int,y:int,rx:int,ry:int,c:Color):
	for row in range(-ry,ry+1):
		var half:=roundi(rx*sqrt(1.-pow(float(row)/(ry+.25),2)))
		bar(x-half,y+row,2*half+1,1,c)

func ring():
	oval(16,20,14,15,Ink)
	bar(16,5,9,31,Ink)
	oval(24,20,13,15,Ink)
	oval(15,19,11,12,Iron)
	bar(11,7,12,22,Iron)
	bar(7,12,12,4,Steel)
	bar(11,8,14,2,Edge)
	bar(6,22,12,7,Shade)
	for i in [6,10,14]:
		bar(i,17,2,8,Ink)
		bar(i,16,2,2,Edge)
	oval(23,20,12,13,Steel)
	oval(24,21,12,12,Shade)
	oval(24,20,11,11,Rust)
	oval(24,19,10,10,Copper)
	oval(24,20,8,9,Ink)
	oval(24,20,6,7,Teal)
	oval(25,19,5,6,Ink)
	bar(21,25,6,2,Ice)
	bar(17,11,6,2,Amber)
	for v in [Vector2i(20,5),Vector2i(20,30),Vector2i(32,17)]:
		bar(v.x,v.y,6,6,Ink)
		bar(v.x+1,v.y+1,4,4,Iron)
		bar(v.x+1,v.y+1,3,1,Edge)
		bar(v.x+2,v.y+3,2,1,Ink)

func sight():
	bar(3,13,30,18,Ink)
	bar(5,9,26,19,Ink)
	bar(8,6,20,4,Ink)
	bar(6,12,9,15,Iron)
	bar(8,8,20,4,Steel)
	bar(10,8,14,2,Edge)
	bar(7,14,7,11,Shade)
	bar(8,17,5,2,Amber)
	bar(8,21,5,2,Copper)
	bar(14,10,21,20,Ink)
	bar(16,8,15,3,Ink)
	bar(16,12,17,16,Steel)
	bar(18,10,11,2,Edge)
	bar(18,13,13,14,Ink)
	bar(19,14,11,11,Color("215764"))
	bar(19,14,7,3,Teal)
	bar(20,14,3,2,Ice)
	bar(24,17,2,6,Ice)
	bar(22,19,6,2,Ice)
	bar(24,19,2,2,White)
	bar(2,27,35,7,Ink)
	bar(5,32,9,4,Ink)
	bar(24,32,10,4,Ink)
	bar(4,28,31,4,Iron)
	bar(5,28,26,1,Edge)
	for x in [7,15,27]:
		bar(x,29,4,3,Shade)
		bar(x,29,2,1,Steel)

func stick():
	# Stepped diagonal shell and a phosphor core.
	oval(29,7,6,5,Ink)
	oval(29,7,4,3,Steel)
	oval(29,7,2,2,Ink)
	for i in 30:
		var x:=24-int(i*.58)
		var y:=6+i
		bar(x-1,y-1,13,4,Ink)
	for i in 30:
		var x:=24-int(i*.58)
		var y:=6+i
		bar(x,y,10,1,Iron)
		bar(x+1,y,3,1,Steel)
		if i in [2,24,27]:bar(x+1,y,8,1,Edge)
		if i==4 or i==23:bar(x,y,10,1,Ink)
		if i<5 or i>22:continue
		bar(x,y,10,1,Teal)
		bar(x+1,y,7,1,Ice)
		bar(x+2,y,3,1,White)
	for v in [Vector2i(12,12),Vector2i(31,25),Vector2i(9,20)]:
		bar(v.x-2,v.y,5,1,Ice)
		bar(v.x,v.y-2,1,5,White)

func flask():
	bar(13,3,15,11,Ink)
	bar(11,5,19,6,Ink)
	bar(15,5,10,4,Rust)
	bar(13,6,14,2,Copper)
	bar(14,6,5,1,Amber)
	bar(15,11,11,4,Steel)
	bar(13,13,15,23,Ink)
	bar(9,15,23,22,Ink)
	bar(6,18,29,16,Ink)
	bar(11,17,19,18,Iron)
	bar(14,15,13,4,Steel)
	bar(8,19,25,14,Steel)
	bar(10,20,21,13,Shade)
	bar(11,21,19,12,Rust)
	bar(11,22,17,9,Copper)
	bar(12,21,16,2,Amber)
	bar(11,24,3,6,Amber)
	bar(10,19,3,5,Edge)
	bar(13,17,5,2,White)
	bar(18,27,4,3,Rust)
	bar(25,24,2,2,Amber)
	bar(16,32,14,2,Shade)
	bar(27,14,3,12,Amber)
	bar(26,24,5,4,Amber)
	bar(27,24,2,2,White)
