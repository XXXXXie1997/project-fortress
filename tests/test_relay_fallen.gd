extends "res://tests/test_relay_poses.gd"
## Freeze the wave and align all six silhouettes for a live / restored pose comparison.
var actors:=[]
var roster:={}
func run():
	await start()
	assert(c.to_dusk().ok and c.begin_night("manual").ok)
	shell.queue_mount()
	await mounted()
	bind()
	connect_view()
	var a=shell.arena
	actor.position=Vector2(350,586)
	a.set_physics_process(false)
	for e in a.targets:e.set_physics_process(false)
	for i in crew.Roles.size():
		var kind=crew.Roles.keys()[i]
		var point=actor.position+Vector2((i-2.5)*106,-102)
		var d={"id":"roster:"+kind,"position":[point.x,point.y],"type":kind,"cost":1.}
		state.expedition.maps.base.enemies[d.id]=d.duplicate(true)
		a.spawn_enemy(d)
		var target=a.targets[-1]
		target.set_physics_process(false)
		target.art_visual.facing=Vector2.DOWN
		actors.append(target)
	await frames(12)
	for e in actors:
		assert(e.art_visual.visible)
		var v:Dictionary=crew.views[e.get_instance_id()]
		assert(v.fig.visible and v.alert==0. and v.fig.scale==crew.Builds[e.kind])
		assert(v.fig.body.mesh==stage.parts[crew.Roles[e.kind]+"Body"])
	await snapshot("five")
	for e in actors:
		e.hear(actor.position,true)
		e.velocity=Vector2(0,88)
	await frames(17)
	for e in actors:assert(crew.views[e.get_instance_id()].alert==1.)
	await snapshot("alert")
	for e in actors:
		e.velocity=Vector2.ZERO
		e.record().attack_left=.45*e.spec.windup
	await frames(13)
	for e in actors:assert(crew.views[e.get_instance_id()].wind==1.)
	await snapshot("impact")
	for e in actors:
		e.record().attack_left=0.
		e.record().cooldown=e.spec.interval-.105
	await frames(3)
	await snapshot("strike")
	for e in actors:
		e.record().cooldown=0.
		a.hit(e,10000,{"penetration":10000})
	await frames(9)
	await snapshot("falling")
	await frames(18)
	await snapshot("fallen")
	for e in actors:
		var v=crew.views[e.get_instance_id()]
		assert(v.dead==1. and v.fig.visible)
		roster[e.enemy_id]=[v.fig.scale,v.fig.arms[0].transform,v.fig.head.transform,v.fig.body.transform,v.fig.transform]
	assert(actors.size()==6 and a.blood_visual.stains.size()==actors.size())
	print("SIX_DOWN_PASS")
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	connect_view()
	a=shell.arena
	a.set_physics_process(false)
	await frames(7)
	var effects=a.blood_visual
	print("RELOADED ",effects.corpses.size()," ",effects.stains.size())
	assert(effects.corpses.size()==actors.size() and effects.stains.size()==actors.size())
	for id in roster:
		var r=roster[id]
		var src=effects.corpses[id]
		var now=crew.views[src.get_instance_id()].fig
		assert(now.visible and now.scale.is_equal_approx(r[0]))
		assert(now.arms[0].transform.is_equal_approx(r[1]))
		assert(now.head.transform.is_equal_approx(r[2]) and now.body.transform.is_equal_approx(r[3]))
		assert(now.transform.is_equal_approx(r[4]))
	await snapshot("back")
	a.ambient_brightness=.05
	await frames(6)
	for src in effects.corpses.values():
		var v=crew.views[src.get_instance_id()]
		assert(not v.fig.visible and not v.shadow.visible and not src.visible)
	await snapshot("hidden")
	a.ambient_brightness=1.
	await frames(6)
	for src in effects.corpses.values():assert(crew.views[src.get_instance_id()].fig.visible)
	print("CAST_RELOAD_PASS")
	shell.request_exit()
