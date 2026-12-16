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
	var shot:={"origin":start,"end":start,"age":0.,"fresh":true,"contact":false,
		"clipped":start.distance_squared_to(tip)>.01,"kind":kind,"first":first,"item":item}
	active.append(shot)
	projectile.swept.connect(advance.bind(shot))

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

func draw(surface:Control,canvas:Transform2D,scale:float,stage):
	for shot in active:
		var start:Vector2=canvas*shot.origin/scale
		var finish:Vector2=canvas*shot.end/scale
		var life:float=1.-shot.age/FADE
		var direction:=start.direction_to(finish)
		var scatter:bool=shot.kind==1
		var width:=1.1 if scatter else (2.1 if shot.kind==2 else 1.5)
		var alpha:=life*life*(.58 if scatter else .94)
		if start.distance_squared_to(finish)>1.:
			surface.draw_line(start,finish,Color(WARM,alpha*.32),width+3.,true)
			surface.draw_line(start,finish,Color(WHITE,alpha),width,true)
			if shot.first and not shot.clipped and life>.48:
				var length:=minf(16.*life,start.distance_to(finish))
				surface.draw_line(start,start+direction*length,Color(WARM,alpha*.8),6.*life,true)
				surface.draw_circle(start,3.6*life,Color(WHITE,life))
		if shot.contact and (not "geometry" in stage or stage.geometry.scenery.visible_at(shot.end)):
			surface.draw_circle(finish,2.7*life,Color(WHITE,life))
			if not scatter:
				for side in [-1.,1.]:
					var v:Vector2=direction.rotated(side*2.3)
					surface.draw_line(finish+v*3.,finish+v*(5.+9.*(1.-life)),Color(WARM,life),1.8,true)
