extends RefCounted
## A pilot in a quilted orange hood, weatherproof jacket and a small field pack.
## The soles are always at y = 31. The silhouette stays still when direction changes.
const PALETTE = {
	"k":"15222f", "d":"293448", "t":"395467", "s":"507c86", "a":"89b5ac",
	"r":"803d32", "m":"bf522b", "o":"ef792d", "y":"ffb840", "w":"ffebaa",
	"p":"f1ac71", "h":"a9634d", "b":"75433b", "e":"402833", "i":"9bfdfa",
	"c":"4199a7", "l":"e6ffff", "f":"bcd4ca", "g":"816052", "u":"c59760"
}
const HOOD = [
	"       kkkkkkk      ",
	"     kkywwyyyykk    ",
	"    kywyoooooyyok   ",
	"   kyyoooooooommok  ",
	"  kyyommmmmmmoomok  ",
	"  kyooddddddddmmmk  ",
	" kookkttttttttkkmrk ",
	" komkaaiifssiiitkrk ",
	"komrkllictscicctkkk ",
	"komrktccctdtccdtkmk ",
	"krorkkkkkkkkkkkkrkk ",
	"krokheebhppppbhekmk ",
	" krkebppkppppkppkrk ",
	"  kkheppkppppkphkk  ",
	"  krkhpppphpppphkk  ",
	"   krkhhppppphhkrk  ",
	"    kmmkkkkkkkkmk   ",
	"   kkrooyyyyoomrkk  ",
	"     kkmrooomrkk    "
]
const PROFILE = [
	"       kkkkkkk      ",
	"      kywyyyyykk    ",
	"    kkyyyoooooyok   ",
	"   kyooooommmmmyok  ",
	"   kyooommmmmmmook  ",
	"  kyooommmdddddmmk  ",
	"  koyoddttttkkttokk ",
	"  komddttttkaiicckk ",
	" komkkkddddkliictkk ",
	" komkttkmmmkcctttkk ",
	" kormtdkrbkkkkkkkkk ",
	" kromddkreeebhpppk  ",
	"  kroomrbeebpppkpk  ",
	"  kroomrbeehpppkppk ",
	"   kroorbeehpppppk  ",
	"    kroorhehppppk   ",
	"     kmmrkkkkkkk    ",
	"    kkrooyyyoomkk   ",
	"     kkmrooomrkk    "
]
const BACK = [
	"       kkkkkkk      ",
	"     kkywwyyyykk    ",
	"    kywyoooooyyok   ",
	"   kyyooooooomomok  ",
	"  kyyooooomoooomok  ",
	"  kyoooooomoooommk  ",
	" koyooooooooooommmk ",
	" koooooooommoooomrk ",
	"kyomddddddddddddkrk ",
	"komkktttkkkttttkkmk ",
	"kmorkkkkkkkkkkkkrkk ",
	"krommmmooommmmmmrmk ",
	" krmmooooommmmmmrkk ",
	"  krmmoommmmmmmrrk  ",
	"  krrmmmmmmmmrrrkk  ",
	"   krrmmrrrrrrrkk   ",
	"    kkkkkkkkkkkk    ",
	"   kkrooyyyyoomrkk  ",
	"     kkmrooomrkk    "
]
const COAT = [
	"     kssssssstk     ",
	"    ksstwwwtsssk    ",
	"    katstotttstk    ",
	"    kstttotttdtk    ",
	"    kdtstottidtk    ",
	"    kttttotttddk    ",
	"    kddgguggdddk    ",
	"    ktttkdktttdk    ",
	"     kkkkdkkkkk     ",
]
const PACK = [
	"    ksssssssssk     ",
	"    kkggggggggkk    ",
	"    kkuuuuuuuugk    ",
	"    kugguggggugk    ",
	"    kgggdddggggk    ",
	"    kgugiiiugggk    ",
	"    kgggdddggggk    ",
	"    kggggggggbgk    ",
	"     kkkkkkkkkk     "
]

static func stamp(image:Image, lines:Array, origin:Vector2i, flip:bool=false):
	for y in lines.size():
		for x in lines[y].length():
			var key=lines[y][x]
			if key==" ":continue
			var col=Color(PALETTE[key])
			var offset=lines[y].length()-x-1 if flip else x
			image.set_pixel(origin.x+offset,origin.y+y,col)

static func atlas() -> Texture2D:
	var sheet=Image.create(24*4,32*4,false,Image.FORMAT_RGBA8)
	for direction in 4:
		for frame in 4:
			var pos=Vector2i(24*frame+2,32*direction)
			var lift=1 if frame%2==1 else 0
			var stride=[0,1,0,-1][frame]
			var side=direction==1 or direction==2
			var back=direction==3
			for leg in 2:
				var swing=stride*(leg*2-1)
				var step=swing if side else 0
				stamp(sheet,["kttdk","kdddk","kggbk","kbbbk","kkkkk"],pos+Vector2i(5+leg*5+step,26-maxi(0,swing)))
			stamp(sheet,PACK if back else COAT,pos+Vector2i(0,18-lift))
			for arm in 2:
				var swing=stride*(arm*2-1)
				var dx=3+arm*11
				if side and arm==int(direction==2):dx+=2 if arm==0 else -2
				stamp(sheet,["kkkk","kask","kstk","kttk","kook","kddk","kkkk"],pos+Vector2i(dx-swing,19-lift+mini(swing,0)))
			stamp(sheet,PROFILE if side else (BACK if back else HOOD),pos+Vector2i(0,1-lift),direction==1)
			if side:
				var dx=14 if direction==1 else 0
				stamp(sheet,[" kkk ","kgggk","kuguk","kgggk","kgdgk","kgigk","kgggk"," kkk "],pos+Vector2i(dx,17-lift))
				stamp(sheet,[" kk  ","kttk ","ksdk ","kddk "," kk  "],pos+Vector2i(dx+1,9-lift))
	return ImageTexture.create_from_image(sheet)
