extends RefCounted
## 40 像素物品图，边缘颜色与已有物资格一致。
const DARK:="0c141c"
static func make(id:String)->Texture2D:
	var img:=Image.create(40,40,false,Image.FORMAT_RGBA8)
	var rects:Array
	match id:
		"shutter":
			rects=[[2,5,36,33,DARK],[4,7,32,27,"445053"],[4,7,32,3,"acb9a9"],[8,12,24,24,DARK]]
			for x in [4,32]:
				for y in [12,20,28]:rects.append([x,y,4,4,"e7a850"])
			for i in 4:rects.append([10,12+i*4,20,3,"91a39b" if i<3 else "d48039"])
			for i in 5:rects.append([14+i,20-i,12-i*2,2,"fdf3cf"])
			rects.append([18,19,4,6,"fdf3cf"])
		"drive":
			rects=[[1,10,38,20,DARK],[4,8,30,24,DARK],[3,12,33,16,"455567"],
				[5,10,27,20,"26323b"],[7,10,18,2,"8b989b"],[6,13,21,2,"713518"],
				[6,15,21,11,"b9602e"],[7,15,19,2,"fcab51"],[8,18,16,5,"50291f"],
				[9,19,14,2,"ffd687"],[28,11,4,17,"526471"],[27,12,2,16,"acb6a7"],
				[32,14,5,13,DARK],[32,15,5,3,"5abba9"],[32,21,5,3,"5abba9"],
				[33,15,4,1,"d4fff6"],[33,21,4,1,"d4fff6"]]
			for x in [5,24]:
				rects.append_array([[x,10,3,20,"354352"],[x,10,1,17,"8a979c"],[x+1,11,1,2,"e7f0f2"],[x+1,26,1,2,"aab6bf"]])
		"rattle":
			rects=[[12,7,17,30,DARK],[10,10,21,24,DARK],[15,3,10,7,DARK],[16,4,8,4,"808f96"],
				[20,5,2,3,DARK],[13,9,15,26,"4b575b"],[12,11,17,21,"854629"],
				[13,11,12,20,"ba693e"],[14,11,3,20,"f39a51"],[12,12,17,2,"bfc7b7"],
				[12,29,17,2,"788892"],[11,17,19,9,"252e36"],[13,18,15,6,"455663"]]
			for x in [14,18,22]:rects.append([x,19,2,4,DARK])
			for x in [5,33]:rects.append_array([[x,13,2,10,"d5c995"],[x+(2 if x<20 else -2),11,2,2,"f7e7b1"]])
		"lance_plan","arc_plan","pulse_plan":
			rects=[[5,4,28,33,DARK],[7,3,22,3,DARK],[7,6,24,28,"31566b"],[7,5,22,2,"97c5c3"],
				[28,6,3,4,"518792"],[7,30,24,4,"829497"],[6,30,24,2,"d8d5ac"],[9,9,1,19,"719aa4"],[11,26,18,1,"719aa4"]]
			if id=="arc_plan":
				for i in 8:
					rects.append([12+i,17,1,2,"adfff2"])
					rects.append([19+i,17-i,2,2,"adfff2"])
					rects.append([19+i,17+i,2,2,"adfff2"])
				for y in [10,23]:rects.append([25,y,4,2,"ffe7a1"])
			elif id=="pulse_plan":
				for x in [12,18,24]:
					rects.append_array([[x,13,3,9,"f4a14a"],[x,13,3,3,"ffe7a1"]])
			else:
				for i in 17:rects.append([11+i,21-int(i*.52),1,3,"c4e7db"])
				for x in [19,22,25]:rects.append([x,19-int((x-11)*.52),1,6,"f0b565"])
				rects.append([15,22,2,3,"c4e7db"])
	for r in rects:img.fill_rect(Rect2i(r[0],r[1],r[2],r[3]),Color(r[4]))
	return ImageTexture.create_from_image(img)
