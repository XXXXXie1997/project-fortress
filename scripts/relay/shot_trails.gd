extends RefCounted
## A bright first frame, then a short world-space afterimage. The projectile
## alone decides the endpoint. Nothing here predicts hits or extends the ray.
const FADE:=.085
const WARM:=Color("ffac56")
const WHITE:=Color("fff6d6")
var active:Array[Dictionary]=[]

func track(projectile,tip:Vector2,kind:int,first:bool):
	var start:Vector2=projectile.position
	var item:String=projectile.arena.player.item().id
	var shot:={"origin":start,"muzzle":start,"end":start,"age":0.,"fresh":true,"contact":false,
		"pattern":projectile.attack.get("pattern",""),"beam":projectile.attack.get("beam",0),
		"series":projectile.attack.get("series",0),"links":[],"breaks":[],"piercing":projectile.attack.has("through"),
		"clipped":start.distance_squared_to(tip)>.01,"kind":kind,"first":first,"item":item}
	active.append(shot)
	projectile.swept.connect(advance.bind(shot))
	if shot.piercing:projectile.pierced.connect(func(p):shot.breaks.append(p))
	if shot.pattern=="arc":projectile.linked.connect(func(p,a,b):shot.links.append([p,a,b]))

func advance(point:Vector2,contact:bool,shot:Dictionary):
	shot.end=point
	shot.contact=contact

func tick(dt:float,tip:Vector2,held_id:String):
	for i in range(active.size()-1,-1,-1):
		var shot:=active[i]
		if shot.fresh:
			# Include the first rendered kick. Freeze the result so the streak
			# cannot pivot with the player or jump to a newly equipped model.
			if not shot.clipped and shot.item==held_id and tip.distance_squared_to(shot.origin)<256.:
				shot.origin=tip
			shot.fresh=false
		else:
			shot.age+=dt
			if shot.age>=FADE:active.remove_at(i)

func visible_point(arena,p:Vector2)->bool:
	if arena.perceived_brightness(p)<=.12 or not arena.clear_line(arena.player.global_position,p,9):return false
	return arena.get("geometry")==null or arena.geometry.scenery.visible_at(p)

func draw_arcs(surface:Control,canvas:Transform2D,scale:float,arena,shot:Dictionary,alpha:float):
	var a:Vector2=canvas*shot.end/scale
	var reduced:bool=arena.player.handling.impacts.fx.reduced
	for link in shot.links:
		if not visible_point(arena,link[1]) or not visible_point(arena,link[2]):return
		if not arena.clear_line(link[1],link[2],9):return
		var b:Vector2=canvas*link[0]/scale
		var side:=a.direction_to(b).orthogonal()*minf(3.,a.distance_to(b)*.08)
		var points:=PackedVector2Array([a])
		for t in ([.5] if reduced else [.22,.47,.64,.81]):
			if not visible_point(arena,link[1].lerp(link[2],t)):return
			points.append(a.lerp(b,t)+side)
			side*=-.88
		points.append(b)
		surface.draw_polyline(points,Color("44cbd9",alpha*.4),4.,true)
		surface.draw_polyline(points,Color("dbfff5",alpha),1.4,true)
		a=b

func draw(surface:Control,canvas:Transform2D,scale:float,stage):
	var dim:bool=stage.arena.player.handling!=null and stage.arena.player.handling.impacts.fx.dim
	for shot in active:
		var start:Vector2=canvas*shot.origin/scale
		var finish:Vector2=canvas*shot.end/scale
		var life:float=1.-shot.age/FADE
		var direction:=start.direction_to(finish)
		var scatter:bool=shot.kind==1
		var width:=1.1 if scatter else (2.1 if shot.kind==2 else 1.5)
		var alpha:=life*life*(.58 if scatter else .94)*(.56 if dim else 1.)
		var arc:bool=shot.pattern=="arc"
		if arc and not shot.links.is_empty():draw_arcs(surface,canvas,scale,stage.arena,shot,alpha)
		var glow:=Color("42bacf") if arc else WARM
		var core_color:=Color("ccfff5") if arc else WHITE
		if shot.pattern=="pulse":width=2. if shot.beam==0 else 1.2
		if start.distance_squared_to(finish)>1.:
			if shot.piercing:
				var a:=start
				for i in shot.breaks.size()+1:
					var b:Vector2=canvas*shot.breaks[i]/scale if i<shot.breaks.size() else finish
					if a.distance_squared_to(b)>1.:
						var core:float=3.1-.95*i
						surface.draw_line(a,b,Color("53b4bc",alpha*.54),core+3.,true)
						surface.draw_line(a,b,Color("ddffef",alpha),core,true)
					a=b
			else:
				surface.draw_line(start,finish,Color(glow,alpha*.32),width+3.,true)
				surface.draw_line(start,finish,Color(core_color,alpha),width,true)
			if shot.first and not dim and not shot.clipped and life>.64:
				var length:=minf(16.*life,start.distance_to(finish))
				surface.draw_line(start,start+direction*length,Color(glow,alpha*.8),6.*life,true)
				surface.draw_circle(start,3.6*life,Color(core_color,life))
