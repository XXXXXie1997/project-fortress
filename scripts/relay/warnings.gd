extends RefCounted
## The view reads the existing enemy timers. No target prediction or AI changes.
const Alerts=preload("res://assets/runtime/relay/alerts.png")
const Ink=Color("09141af4")
const Ice=Color("80e0dd")
const Gold=Color("ffbd61")
const Coral=Color("ff7053")
enum Cue {NONE=-1, RAKE, SPORE, CALL, IMPACT, RESIN}
const Screen=Rect2(6,8,1268,704)
var panels:Dictionary={}
var occupied=preload("res://scripts/relay/coverage.gd").new()
var crowded:=false
var player:Rect2

func begin_frame(bodies:Array[Rect2]):
	crowded=bodies.size()>24
	panels.clear()
	if crowded:
		occupied.clear()
		player=bodies[0].grow(4.)
		occupied.reserve(player)

func compact(desired:Vector2,extent:Vector2,taken:Array[Rect2])->Rect2:
	var base:Vector2=(desired.clamp(Vector2(8,12),Screen.end-extent)/Vector2(8,12)).round()*Vector2(8,12)
	var stride:=ceilf(extent.x/8.)*8.
	var row:=ceilf(extent.y/12.)*12.
	var box:=Rect2(base,extent)
	# Reserve narrow strips immediately above the corresponding head first.
	for k in 9:
		for col in [0,-1,1]:
			box.position=base+Vector2(stride*col,-k*row)
			if Screen.encloses(box) and not occupied.overlaps(box):
				occupied.reserve(box)
				taken.append(box)
				return box
	# At a screen edge, make room on the inside of the group.
	for k in range(2,10):
		for sign_x in [-1,1]:
			for j in [0,-1,1]:
				box.position=base+Vector2(stride*k*sign_x,j*row)
				if Screen.encloses(box) and not occupied.overlaps(box):
					occupied.reserve(box)
					taken.append(box)
					return box
	# Extremely dense formations can fill all nearby lanes. Find a free
	# row inward before falling back to the nearest unprotected label.
	for k in range(1,60):
		var y:=base.y+k*row if base.y<360. else base.y-k*row
		if y<Screen.position.y or y+extent.y>Screen.end.y:break
		for col in [0,-1,1,-2,2]:
			box.position=Vector2(base.x+stride*col,y)
			if Screen.encloses(box) and not occupied.overlaps(box):
				occupied.reserve(box)
				taken.append(box)
				return box
	box.position=base.clamp(Screen.position,Screen.end-extent)
	if box.intersects(player):box.position.y=player.position.y-extent.y-2.
	occupied.reserve(box)
	taken.append(box)
	return box

static func cue(actor,record:Dictionary)->int:
	if record.call_left>0.:return Cue.CALL
	if record.attack_left<=0.:return Cue.NONE
	if actor.kind=="spitter":return Cue.RESIN
	if actor.kind=="ranged":return Cue.SPORE
	if actor.kind in ["boss","armored","pavise"]:return Cue.IMPACT
	return Cue.RAKE

static func facing(actor,record:Dictionary)->Vector2:
	return preload("res://scripts/combat/front_guard.gd").heading(actor,record)

# A few pixels over another label can conceal a timer completely. Exhaust the
# nearby free positions before allowing any overlap, even around a doorway.
func place(desired:Vector2,extent:Vector2,bodies:Array[Rect2],taken:Array[Rect2])->Rect2:
	if crowded:return compact(desired,extent,taken)
	var best:=Rect2()
	var low:=INF
	var step:=extent.y+4.
	var side:=extent.x+5.
	var offsets:=[Vector2.ZERO,Vector2(0,-step),Vector2(0,-2*step),Vector2(-side,0),Vector2(side,0),
		Vector2(-side,-step),Vector2(side,-step),Vector2(0,-3*step),Vector2(-side,-2*step),
		Vector2(side,-2*step),Vector2(0,-4*step),Vector2(-side,-3*step),Vector2(side,-3*step)]
	for tier in 2:
		if tier==1:
			if low<10000.:break
			offsets.clear()
			for row in range(6):
				for column in [-2,2,-1,1,0]:
					offsets.append(Vector2(column*side,-(row+3)*step))
		for offset in offsets:
			var origin:Vector2=(desired+offset).clamp(Screen.position,Screen.end-extent).round()
			var area:=Rect2(origin,extent)
			var score:=origin.distance_to(desired)
			if score>=low:continue
			for other in taken:
				if area.intersects(other):
					score+=100000.+area.intersection(other).get_area()
					if score>=low:break
			if score>=low:continue
			if not bodies.is_empty() and area.intersects(bodies[0]):score+=10000.
			for other in bodies:
				if area.intersects(other):
					score+=area.intersection(other).get_area()
					if score>=low:break
			if score<low:
				best=area
				low=score
			if score==0.:break
	taken.append(best.grow(2.))
	return best

func draw(canvas:Control,actor,record:Dictionary,at:Vector2,zoom:float,bodies:Array[Rect2],taken:Array[Rect2]):
	var kind:=cue(actor,record)
	var winding:=kind!=Cue.NONE
	var tone:=Ice if kind==Cue.CALL else (Coral if kind==Cue.SPORE else Gold)
	var boss:bool=actor.kind=="boss"
	var width:=66. if boss else (28. if crowded else 44.)
	var extent:=Vector2(width+29,24.) if winding else Vector2(width+4.,(12. if crowded else 13.) if actor.spec.armor>0. else 8.)
	var head:=at-Vector2(0.,(116. if boss else (94. if actor.kind=="armored" else 84.))*zoom)
	var desired:=head-Vector2(extent.x*.5,extent.y+3.)
	var area:=place(desired,extent,bodies,taken)
	var origin:=area.position+Vector2(25. if winding else 2.,area.size.y-6.)
	var start:=area.get_center()+Vector2(0,extent.y*.5)
	if (not crowded or winding) and area.position.distance_squared_to(desired)>64.:
		var end:=start.lerp(head,minf(1.,14./maxf(1.,start.distance_to(head))))
		canvas.draw_line(start,end,Ink,3.)
		canvas.draw_line(start,end,tone if winding else Color("a9a292a8"),1.5)
		if start.distance_to(head)>20.:
			canvas.draw_circle(head,3.,Ink)
			canvas.draw_circle(head,1.8,tone if winding else Color("a9a292"))
	canvas.draw_rect(area,Ink)
	canvas.draw_rect(Rect2(origin,Vector2(width,4)),Color("582d2c"))
	canvas.draw_rect(Rect2(origin,Vector2(width*clampf(record.vitals.hp/actor.spec.hp,0.,1.),4)),Color("ec806d"))
	if actor.spec.armor>0.:
		canvas.draw_rect(Rect2(origin-Vector2(0,5),Vector2(width*record.armor.durability/actor.spec.armor,3)),Ice)
	if not record.alerted and record.meter>0.:
		canvas.draw_arc(at,(actor.spec.radius+5)*zoom,-PI*.5,-PI*.5+TAU*record.meter,24,Gold,2.)
	panels[actor.get_instance_id()]={"area":area,"cue":kind}
	if not winding:return
	var calling:=kind==Cue.CALL
	var duration:float=actor.arena.ai_config.call_windup if calling else actor.spec.windup
	var left:float=record.call_left if calling else record.attack_left
	var progress:=1.-clampf(left/maxf(.001,duration),0.,1.)
	if kind==Cue.RESIN:
		var tip:=area.position+Vector2(11.,3.)
		for i in 8:
			var radius:=float([1,2,3,4,5,5,4,2][i])
			canvas.draw_rect(Rect2(tip+Vector2(-radius,i*2),Vector2(radius*2,2)),Gold)
		canvas.draw_rect(Rect2(tip+Vector2(-3,8),Vector2(2,4)),Ink)
		canvas.draw_rect(Rect2(tip+Vector2(-8,17),Vector2(16,2)),Gold)
	else:
		canvas.draw_texture_rect_region(Alerts,Rect2(area.position+Vector2.ONE,Vector2(22,22)),Rect2(kind*22,0,22,22))
	var meter_origin:=Vector2(origin.x,area.position.y+4.)
	canvas.draw_rect(Rect2(meter_origin,Vector2(width,4)),Color(tone,.22))
	canvas.draw_rect(Rect2(meter_origin,Vector2(ceilf(width*progress),4)),tone)
	canvas.draw_rect(Rect2(meter_origin+Vector2(maxf(0.,ceilf(width*progress)-2.),0.),Vector2(2,4)),Color("ffedbe"))
	var radius:float=(actor.spec.radius+8)*zoom
	if calling:
		for phase in [0.,.5]:
			var k:=fposmod(phase+progress*2.,1.)
			canvas.draw_arc(at,radius*(1.+k),0.,TAU,32,Color(Ice,1.-k),2.5)
		return
	if kind==Cue.RESIN:return
	var normal:=facing(actor,record)
	var angle:=normal.angle()
	var arc:=.58 if kind==Cue.SPORE else 1.19
	canvas.draw_arc(at,radius,angle-arc,angle+arc,24,Ink,5.)
	canvas.draw_arc(at,radius,angle-arc,angle+arc,24,tone,2.5)
	if kind==Cue.SPORE:
		for i in 2:
			var tip:=at+normal*(radius+9.+i*10.+progress*8.)
			var side:=normal.orthogonal()*6.
			var path:=PackedVector2Array([tip-8.*normal+side,tip,tip-8.*normal-side])
			canvas.draw_polyline(path,Ink,5.)
			canvas.draw_polyline(path,tone,2.5)
