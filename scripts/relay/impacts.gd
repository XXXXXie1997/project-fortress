extends RefCounted
## Short-lived, world-anchored results. Never read a target's new position after the hit.
const Gear=preload("res://scripts/relay/supplies.gd")
const Icons=preload("res://scripts/relay/signals.gd")
const Ink=Color("0a1017")
const Life=Color("ff9076")
const Armor=Color("92dcff")
const Heal=Color("94ebb2")
const LIFETIME=.72
const LIMIT=128
var events:Array[Dictionary]=[]
var bounds:Array[Rect2]=[]
var occupied=preload("res://scripts/relay/coverage.gd").new()
var crowded:=false
var fx=preload("res://scripts/relay/impact_fx.gd").new()

func clear():
	fx.clear()
	events.clear()
	bounds.clear()

func tick(dt:float):
	for i in range(events.size()-1,-1,-1):
		events[i].age+=dt
		if events[i].age>=LIFETIME:events.remove_at(i)
	if events.is_empty():bounds.clear()

static func number(value:float)->String:
	if value>0. and value<.1:return "<0.1"
	return String.num(value,1).trim_suffix(".0")

func contact(arena,target,result:Dictionary,packet:Dictionary,direction:Vector2):
	if not target.is_visible_in_tree() or not is_instance_valid(target.art_visual) or not target.art_visual.visible:return
	if packet.get("pattern")=="arc" and not target.visible_to_player():return
	if arena.get("geometry")!=null and not arena.geometry.scenery.visible_at(target.global_position):return
	if result.hp_loss<=0. and result.armor_loss<=0.:
		hit(target,result,false,packet.get("volley",0))
		return
	var axis:=direction.normalized()
	if axis.is_zero_approx():axis=arena.player.global_position.direction_to(target.global_position)
	var point:Vector2=packet.get("contact_point",preload("res://scripts/combat/body_geometry.gd").center(target))
	var e:Dictionary=fx.contact(packet,target,point,axis,"soft",true)
	if e.hp==0. and result.hp_loss>0. and not fx.reduced:arena.show_blood(result.hp_loss,target.position,direction)
	e.hp+=result.hp_loss
	e.armor+=result.armor_loss
	var record:Dictionary=target.record()
	e.dead=record.vitals.hp<=0.
	if result.armor_loss>0.:
		e.material="plate"
		e.broken=record.armor.durability<=0.
	hit(target,result,false,e.volley)

func add(point:Vector2,kind:String,amount:float,own:bool,volley:=0,victim:=0):
	if volley:
		for prior in events:
			if prior.volley==volley and prior.victim==victim and prior.kind==kind:
				prior.amount+=amount
				return
	if events.size()>=LIMIT:events.pop_front()
	events.append({"point":point,"age":0.,"kind":kind,"amount":amount,"own":own,"lane":-1,"volley":volley,"victim":victim})

func hit(target,result:Dictionary,own:=false,volley:=0):
	if not own and (not target.is_visible_in_tree() or not is_instance_valid(target.art_visual) or not target.art_visual.visible):return
	var point:Vector2=target.global_position
	if result.hp_loss>0.:add(point,"hp",result.hp_loss,own,volley,target.get_instance_id())
	if result.armor_loss>0.:add(point,"armor",result.armor_loss,own,volley,target.get_instance_id())
	if result.hp_loss==0. and result.armor_loss==0.:
		add(point,"blocked" if result.blocked else "zero",0.,own,volley,target.get_instance_id())

func restored(point:Vector2,amount:float):
	if amount<=0.:return
	# Continuous regeneration: keep one live total rather than one label per tick.
	for e in events:
		if e.kind=="heal" and e.age<.1:
			e.amount+=amount
			e.point=point
			e.age=0.
			return
	add(point,"heal",amount,true)

func slot(event:Dictionary,center:Vector2,extent:Vector2,reserved:Array[Rect2])->Rect2:
	# Prefer the original lane while moving. Try either shoulder, then above the bar.
	var right:=1. if center.x>=640. else -1.
	var x:float=(extent.x*.5+32.)*right
	var y:=extent.y+3.
	var candidates:=[Vector2(x,0),Vector2(-x,0),Vector2(x,-y),Vector2(-x,-y),
		Vector2(0,-3*y),Vector2(0,-4*y),Vector2(x,y),Vector2(-x,y),Vector2(x,-2*y),
		Vector2(-x,-2*y),Vector2(x,-3*y),Vector2(-x,-3*y),Vector2(0,3*y),
		Vector2(0,2*y),Vector2(x,2*y),Vector2(-x,2*y),Vector2(0,-5*y),Vector2(0,4*y)]
	for i in range(-1,candidates.size()):
		var lane:int=event.lane if i==-1 else i
		if lane<0 or (i>=0 and lane==event.lane):continue
		var origin:Vector2=(center+candidates[lane]-extent*.5).round()
		var box:=Rect2(origin,extent)
		if not Rect2(8,10,1264,698).encloses(box):continue
		if crowded:
			if occupied.overlaps(box):continue
			occupied.reserve(box)
			event.lane=lane
			return box
		var free:=true
		for other in reserved:
			if box.intersects(other):
				free=false
				break
		if free:
			event.lane=lane
			return box
	return Rect2()

func draw(canvas,zoom:float,bodies:Array[Rect2]):
	bounds.clear()
	if events.is_empty():return
	var arena=canvas.arena
	var reserved:Array[Rect2]=canvas.obstacles.duplicate()
	reserved.append_array(bodies)
	crowded=bodies.size()>24 or events.size()>32
	if crowded:
		occupied.clear()
		for region in reserved:occupied.reserve(region)
	var view:Transform2D=arena.get_canvas_transform()
	var font:Font=canvas.face
	var px:=maxi(19,canvas.text_size)
	for event in events:
		var foot:Vector2=view*event.point/canvas.factor
		if not Rect2(0,0,1280,720).has_point(foot):continue
		if not event.own:
			if not arena.clear_line(arena.player.global_position,event.point,1) or arena.perceived_brightness(event.point)<=.12:continue
			if "geometry" in canvas.stage and not canvas.stage.geometry.scenery.visible_at(event.point):continue
		var text:=number(event.amount)
		var icon:Texture2D
		var tint:=Life
		match event.kind:
			"hp":
				icon=Gear.icon("hud_heart")
				if event.own:text="-"+text
			"armor":
				icon=Icons.icon("armor")
				tint=Armor
				if event.own:text="-"+text
			"heal":
				icon=Icons.icon("heal")
				text="+"+text
				tint=Heal
			"blocked":
				icon=Icons.icon("shield")
				tint=Armor
			"zero":
				text="×"
				tint=Color("c8ced3")
		var leading:=25. if icon else 0.
		var extent:=Vector2(leading+6.+ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x),26.)
		var origin:=foot-Vector2(0.,56.*zoom+23.*ease(event.age/LIFETIME,.48))
		var box:=slot(event,origin,extent,reserved)
		if not box.has_area():continue
		bounds.append(box)
		reserved.append(box.grow(1.))
		canvas.obstacles.append(box)
		var alpha:=clampf((LIFETIME-event.age)*6.,0.,1.)
		if icon:
			var pos:=box.position+Vector2(1,1)
			canvas.draw_texture(icon,pos+Vector2(0,2),Color(Ink,alpha))
			canvas.draw_texture(icon,pos,Color(Color.WHITE,alpha))
		var at:=box.position+Vector2(leading+2,20)
		canvas.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color(Ink,alpha))
		canvas.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(tint,alpha))
