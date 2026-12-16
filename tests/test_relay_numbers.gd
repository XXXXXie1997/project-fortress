extends "res://tests/test_relay_shots.gd"
## Drive the real combat loop until each capacitor can no longer pay for a shot.
var issues:=0
func check(value:bool,message:String):
	if not value:
		issues+=1
		push_error(message)

var paths:=0
var max_ratio:=0.
var max_edge_error:=0.

func measure_cone(expected:float,volley:=false):
	var h=actor.handling
	check(is_equal_approx(h.spread_angle,expected),"sampled spread differs from combat")
	var center:Vector2=h.sampled_cursor
	var canvas:Transform2D=actor.get_canvas_transform()
	var source:Vector2=canvas*h.spread_origin
	var radius:float=h.spread_radius(center)
	var scale:float=h.Layout.ui_scale(h.size)
	var gap:float=h.reticle_gap(radius/scale)*scale
	check(is_equal_approx(gap,maxf(4.*scale,radius)),"crosshair gap lost the spread boundary")
	var axis:=source.direction_to(center)
	var distance:=source.distance_to(center)
	var directions:=[axis.rotated(-expected),axis.rotated(expected)]
	var edges:=2
	if volley:
		for shot in crew.shots.active:
			if shot.clipped:continue
			directions.append(source.direction_to(canvas*shot.end))
	for v:Vector2 in directions:
		var along:=v.dot(axis)
		check(along>0.,"backward projection")
		var offset:float=(source+v*distance/along).distance_to(center)
		if edges>0:
			max_edge_error=maxf(max_edge_error,absf(offset-radius))
			check(absf(offset-radius)<.01,"limit missed projected spread")
			edges-=1
		else:
			paths+=1
			max_ratio=maxf(max_ratio,offset/radius)
			check(offset<=radius+.01 and offset<=gap+.01,"actual projectile outside crosshair")

func assist():
	equip("rifle_basic")
	var spec:Dictionary=actor.arena.weapons["rifle_basic"]
	var id:String=actor.item().id
	var mod_id:String=inv.spawn(state,"tactical_laser","warehouse").id
	assert(c.services.workstation.modify(state,Station,id,"install",mod_id))
	state.items[mod_id].energy=15.
	await frames(4)
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=KEY_V
		e.keycode=KEY_V
		e.pressed=pressed
		game.push_input(e,true)
		await frames(2)
	check(actor.tactical.enabled and actor.tactical.mode==1,"laser not active")
	var module:=inv.spawn(state,"aim_assist","warehouse")
	assert(inv.equip(state,module.id,"extra_1").ok)
	state.items[module.id].energy=20.
	point(Vector2(300,0))
	await frames(6)
	print("ASSIST hip=",actor.handling.spread_angle," active=",actor.tactical.enabled)
	measure_cone(spec.base_spread*.8*.7)
	toggle_aim(true)
	Input.action_press("move_up")
	await frames(18)
	print("ASSIST move=",actor.handling.spread_angle)
	measure_cone(spec.base_spread*.8*.7*spec.aim_factor+spec.move_spread)
	Input.action_release("move_up")
	toggle_aim(false)
	state.items[module.id].energy=0.
	state.items[mod_id].energy=0.
	await frames(18)
	measure_cone(spec.base_spread)
	print("ASSIST_SPREAD_END")

func check_carryover():
	# Reproduce a saved value from before the caps diverged, then swap gear.
	equip("rifle_basic")
	await physics_frame
	actor.bloom=.2
	equip("sniper_basic")
	var spec:Dictionary=actor.arena.weapons["sniper_basic"]
	await physics_frame
	var recovered:float=spec.max_bloom-spec.bloom_recovery/Engine.physics_ticks_per_second
	check(is_equal_approx(actor.bloom,recovered),"first frame retained oversized spread")
	measure_cone(spec.base_spread+recovered)
	await frames(8)
	check(is_zero_approx(actor.bloom),"swapped spread did not settle")

func burst(kind:String):
	equip(kind)
	var gun:Dictionary=actor.item()
	var spec:Dictionary=actor.arena.weapons[kind]
	var n:=floori(gun.capacity/spec.energy_cost)
	var ticks:=roundi(spec.interval*Engine.physics_ticks_per_second)
	var wear:float=actor.effective_config().ranged_durability_wear
	gun.energy=gun.capacity
	var before:float=gun.durability
	var energy:float=gun.energy
	var actual:Array[int]=[]
	var spread:Array[float]=[]
	var aimed:bool=kind.ends_with("advanced")
	toggle_aim(aimed)
	point(Vector2(265,-80))
	await frames(16)
	await physics_frame
	Input.action_press("fire")
	for i in (n+2)*(ticks+1):
		if not Input.is_action_pressed("fire"):Input.action_press("fire")
		if aimed and not Input.is_action_pressed("aim"):toggle_aim(true)
		if i%(ticks*4)==0:
			point(Vector2(140.+((i/ticks)%12)*42.,-60.))
		var moving:bool=(i/ticks)%4==1
		if moving:Input.action_press("move_up" if (i/ticks)%8==1 else "move_down")
		else:
			Input.action_release("move_up")
			Input.action_release("move_down")
		await physics_frame
		if energy==gun.energy:continue
		var expected:float=spec.base_spread*(spec.aim_factor if aimed else 1.)+minf(spec.max_bloom,actual.size()*spec.bloom_per_shot)
		if moving:expected+=spec.move_spread
		measure_cone(expected,true)
		check(is_equal_approx(energy-gun.energy,spec.energy_cost),kind+" cost")
		energy=gun.energy
		actual.append(i)
		spread.append(snappedf(actor.bloom,.0001))
	Input.action_release("fire")
	Input.action_release("move_up")
	Input.action_release("move_down")
	toggle_aim(false)
	check(actual.size()==n and energy<spec.energy_cost,kind+" count")
	check(is_equal_approx(before-gun.durability,wear*n),kind+" wear per shot")
	if actual.size()<2:
		check(false,kind+" too few shots to measure interval")
		return
	# Compare the full aimed circle against the same on-screen distance as the
	# eight-shot replay. The budget is a test only, never a drawing clamp.
	var radius:=570.*tan(WeaponRules.spread(spec,spread.max(),false,true))
	var limit:float={"rifle":35., "scatter":48., "sniper":11.}[kind.get_slice("_",0)]
	check(radius<=limit,kind+" sustained aim too wide")
	print("METRIC RADIUS ",kind," aimed_peak_570=",snappedf(radius,.01))
	var gap:=actual[1]-actual[0]
	print("METRIC ",kind," capacity=",gun.capacity," fired=",actual.size()," remaining=",energy," wear=",snappedf(before-gun.durability,.001)," interval=",gap," expected=",ticks," first=",spread[0]," last=",spread.back()," peak=",spread.max())
	for i in range(1,actual.size()):
		check(actual[i]-actual[i-1]==ticks,kind+" interval")
		check(is_equal_approx(spread[i],minf(spec.max_bloom,spread[i-1]+spec.bloom_per_shot)),kind+" sustained spread")
	await frames(90)
	check(is_zero_approx(actor.bloom),kind+" recover")
	var packet:Dictionary
	gun.energy=spec.energy_cost
	for level in [100.,20.,19.,0.]:
		gun.durability=level
		packet=WeaponRules.attack_parameters(gun,spec)
		if level==0.:
			check(packet.is_empty(),kind+" broken")
			continue
		var scale:=1. if level>=20. else .65
		check(is_equal_approx(packet.damage,spec.damage*scale),kind+" condition")
		if level!=100.:continue
		var raw:=0.
		var protected:=0.
		var armor:={"durability":100.,"rating":10.}
		for i in int(spec.get("pellets",1)):
			raw+=DamageRules.hit({"hp":500.},{"dodge_left":0.},{},packet,actor.arena.config,"enemy").hp_loss
			protected+=DamageRules.hit({"hp":500.},{"dodge_left":0.},armor,packet,actor.arena.config,"enemy").hp_loss
		check(is_equal_approx(raw,spec.damage*spec.get("pellets",1)) and protected<raw and protected>0.,kind+" protection")
		print("DAMAGE ",kind," unarmored=",raw," rating10=",snappedf(protected,.001)," armor_loss=",snappedf(100.-armor.durability,.001))
	gun.durability=before
	gun.energy=0.

func run():
	await setup_world()
	# This long synthetic input stream lives in a private SubViewport. The host
	# can lose focus to the editor. Real window gating is tested in relay_yard.
	root.focus_exited.disconnect(actor.handling.blur)
	root.focus_entered.disconnect(actor.handling.refocus)
	actor.handling.refocus()
	root.focus_exited.connect(func():print("VIRTUAL_INPUT_HOST_BLUR"))
	for kind in ["rifle_basic","rifle_advanced","scatter_basic","scatter_advanced","sniper_basic","sniper_advanced"]:
		await burst(kind)
	await check_carryover()
	await assist()
	print("METRIC CONE actual=",paths," max_ratio=",max_ratio," limit_error=",max_edge_error)
	check(paths==193,"missing or duplicate paths")
	print("NUMBERS_DONE errors=",issues)
	if issues==0:print("RELAY_NUMBERS_PASS")
	shell.request_exit()
