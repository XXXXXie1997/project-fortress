extends RefCounted
## 瞬时碰撞痕迹。只消费已经结算的碰撞，不参与射线、随机数或 AI 听觉。
const FLOOR:=Vector2(0,36)
const MAX_CONTACTS:=48
const MAX_CHIPS:=256
const SHADES:={
	"steel":[Color("ffcb75"),Color("fcf0c1")],
	"concrete":[Color("857e73"),Color("d0c7ac")],
	"wood":[Color("916143"),Color("daaa6c")],
	"plate":[Color("6291a9"),Color("c5eff6")],
	"soft":[Color("621e21"),Color("bc5140")]
}
var contacts:Array[Dictionary]=[]
var pending:Array[Dictionary]=[]
var impulses:Dictionary={}
var reduced:=false
var dim:=false
var drawn:=0

func clear():
	contacts.clear()
	pending.clear()
	impulses.clear()
	drawn=0

func tick(dt:float,arena):
	for e in pending:
		var sound:String=e.material
		if e.victim:
			if e.broken:sound="break_plate"
			elif e.material=="plate":sound="hit_mixed" if e.hp>e.armor else "hit_plate"
			elif e.dead:sound="hit_final"
			else:sound="melee_hit" if e.melee else "hit_enemy"
			if e.segment>0 and sound=="hit_enemy":sound="arc_contact" if e.pattern=="arc" else "pierce_"+str(e.segment)
		else:sound="wall_"+sound
		arena.emit_sfx(sound,e.foot,true,e.source)
		if e.rear:arena.emit_sfx("blade_rear",e.foot,true,e.source)
	pending.clear()
	for i in range(contacts.size()-1,-1,-1):
		var e:=contacts[i]
		if e.fresh:
			e.fresh=false
			continue
		e.age+=dt
		if e.age>=.17 and impulses.get(e.victim,{}).get("stamp",-1)==e.stamp:
			impulses.erase(e.victim)
		if e.age>=.22:contacts.remove_at(i)

var serial:=0
func contact(packet:Dictionary,body:Node2D,point:Vector2,axis:Vector2,material:String,enemy:bool)->Dictionary:
	var volley:int=packet.get("volley",0)
	var key:=body.get_instance_id()
	if volley:
		for i in range(contacts.size()-1,-1,-1):
			var prior:=contacts[i]
			if prior.volley==volley and prior.key==key:
				if prior.tips.size()<6:prior.tips.append(point)
				return prior
	serial+=1
	var e:={"stamp":serial,"age":0.,"fresh":true,"key":key,"victim":key if enemy else 0,
		"source":body.enemy_id if enemy else str(key),"volley":volley,"tips":[point],
		"point":point,"foot":body.global_position if enemy else point+FLOOR+axis*3.,
		"axis":axis,"material":material,"hp":0.,"armor":0.,"dead":false,"broken":false,
		"segment":int(packet.get("segment",0)),"melee":bool(packet.get("sfx_melee",false)),
		"rear":bool(packet.get("rear",false)),"pattern":packet.get("pattern",""),
		"beam":int(packet.get("beam",0)),"series":int(packet.get("series",volley))}
	if contacts.size()>=MAX_CONTACTS:
		var old:Dictionary=contacts.pop_front()
		if impulses.get(old.victim,{}).get("stamp",-1)==old.stamp:impulses.erase(old.victim)
	contacts.append(e)
	if enemy:impulses[key]=e
	if pending.size()<MAX_CONTACTS:pending.append(e)
	return e

func wall(arena,ray:Dictionary,direction:Vector2,packet:Dictionary):
	var axis:Vector2=ray.normal
	if axis.is_zero_approx():axis=-direction
	var foot:Vector2=ray.position+FLOOR+axis*3.
	if arena.perceived_brightness(foot)<=.12 or not arena.clear_line(arena.player.global_position,foot,1):return
	if arena.get("geometry")!=null and not arena.geometry.scenery.visible_at(foot):return
	contact(packet,ray.collider,ray.position,axis,ray.collider.get_meta("impact_surface","concrete"),false)

func draw(surface:Control,canvas:Transform2D,factor:float,stage):
	drawn=0
	var arena=stage.arena
	var budget:=32 if reduced else MAX_CHIPS
	# 破甲甲片先分配，再画普通碎屑。每次散射只保留一个主反应。
	for priority in [true,false]:
		for e in contacts:
			if e.broken!=priority:continue
			var life:=.22 if e.broken else (.11 if e.dead else .10)
			if e.age>=life:continue
			var pos:Vector2=canvas*e.point/factor
			if not Rect2(-40,-40,1360,800).has_point(pos):continue
			if not arena.clear_line(arena.player.global_position,e.foot,1) or arena.perceived_brightness(e.foot)<=.12:continue
			if "geometry" in stage and not stage.geometry.scenery.visible_at(e.foot):continue
			var t:float=e.age/life
			var opacity:float=(1.-smoothstep(.47,1.,t))*(.68 if dim else 1.)
			var colors:Array=SHADES[e.material]
			var axis:Vector2=e.axis
			if e.material=="plate":axis=-axis
			var metal:bool=e.material in ["plate","steel"]
			if e.hp>0 and t<.62:
				surface.draw_line(pos-2.*axis,pos+axis*6.,Color("641d1f",opacity),5.)
			if e.rear:
				# 只在实际命中的近侧留下短弧，无屏幕闪光。
				var sweep:=axis.orthogonal()
				var reach:=8.+smoothstep(0.,.6,t)*12.
				var arc:=PackedVector2Array([pos-sweep*reach+axis*5.,pos-sweep*reach*.42+axis,
					pos,pos+sweep*reach*.57+axis*2.,pos+sweep*reach*.86+axis*6.])
				surface.draw_polyline(arc,Color("1f6568",opacity),4.)
				surface.draw_polyline(arc,Color("bcfff2",opacity),1.8)
			if e.broken:
				var center:=pos+axis*(4.+t*19.)+Vector2.DOWN*(36.*t*t-14.*t)
				var edge:=Vector2.from_angle(3.9*t)*5.
				surface.draw_line(center-edge,center+edge,Color("273940",opacity),8.)
				surface.draw_line(center-edge,center+edge,Color("9fb5b8",opacity),4.)
			var count:=2 if reduced else (10 if e.broken else (7 if metal else 5))
			for i in mini(count,budget-drawn):
				var u:=fmod(.618034*i+.17*float(e.stamp%5),1.)
				var vector:=axis.rotated((u-.5)*(2.96 if metal else 2.28))
				var tip:Vector2=canvas*e.tips[i%e.tips.size()]/factor
				var end:=tip+vector*(2.+(2.*t-t*t)*(10.+float(i*7%11))*(1.45 if metal else .93))
				end.y+=(18. if e.broken else 7.)*t*t-6.*t
				var shade:=Color(colors[i%2],opacity)
				if metal or e.material=="wood":
					surface.draw_line(end-vector*(2.+6.*(1.-t)),end,shade,1.7 if metal else 2.6)
				else:
					var side:=2.+float(i%3)+(3.*t if e.material=="concrete" else 0.)
					surface.draw_rect(Rect2(end.round()-Vector2.ONE*side*.5,Vector2.ONE*side),shade)
				drawn+=1
