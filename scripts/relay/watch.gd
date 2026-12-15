extends RefCounted
## The player sees current damage, the HUD never rolls a hypothetical result.
const Works = preload("res://scripts/relay/works.gd")
const Alert := Color("ff9981")
const Chassis := {"warehouse":"能源站","quest":"任务终端","technology":"科技终端","workstation":"工作站",
	"trade":"贸易站","generator":"发电厂","turret":"炮塔","farm":"农田"}

static func read(arena) -> Dictionary:
	var base:Dictionary=arena.state.base
	var start:Dictionary=arena.state.cycle.night.snapshot.base
	var living:=0
	var hurt:=0
	var returning:=0
	var charging:=0
	var lost:=0
	var refill:=0
	for r in start.get("residents",[]):
		if r.hp>0: lost+=1
	var spot:Vector2=arena.station+arena.grid.logical_vector_to_world(Vector2(0,90))
	for unit in arena.residents:
		var record:Dictionary=unit.data()
		if record.get("hp",0)<=0: continue
		living+=1
		if record.hp<record.max_hp: hurt+=1
		if not unit.returning: continue
		if unit.position.distance_to(spot)>12.: returning+=1
		else: charging+=1
	var ruins:=0
	var damaged:=0
	var worst:=1.
	var target:=""
	for b in base.buildings.values():
		if b.durability<=0:
			ruins+=1
			continue
		if b.type=="turret" and b.get("capacitor",{}).get("charging",false): refill+=1
		var ratio:float=b.durability/b.maximum
		if ratio>=1.: continue
		damaged+=1
		if ratio<worst:
			worst=ratio
			target=Chassis.get(b.type,"设施")
	return {"living":living,"hurt":hurt,"returning":returning,"charging":charging,
		"dead":maxi(0,lost-living),"ruins":ruins,"damaged":damaged,"refill":refill,
		"worst":target,"percent":ceili(worst*100.),"power":arena.station_active() and base.energy_store.energy>0,
		"broken":start.shield.energy>0 and base.shield.energy<=0}

static func line(hud,y:int,art:String,text:String,color:Color):
	if art.is_empty():
		hud.caption(Vector2(40,y+25),text,color,16)
	else:
		hud.draw_texture(Works.icon(art),Vector2(35,y+2))
		hud.caption(Vector2(75,y+25),text,color,17,true)

static func squad(hud, y:int, data:Dictionary):
	var detail:=[]
	if data.hurt or data.dead: detail.append(["受伤 %d    /    阵亡 %d"%[data.hurt,data.dead],Alert])
	if data.returning or data.charging:
		detail.append(["回站 %d    /    %s %d"%[data.returning,"补能" if data.power else "待电",data.charging],hud.Ice if data.power else hud.Gold])
	var facilities:=[]
	if data.damaged: facilities.append([data.worst+"耐久 %d%%"%data.percent,hud.Gold])
	if data.refill: facilities.append(["炮塔%s %d 座"%["补能中" if data.power else "待电",data.refill],hud.Ice if data.power else hud.Gold])
	hud.plate(24,y,258,90+27*(detail.size()+facilities.size()))
	y+=4
	line(hud,y,"resident","存活居民  %d 人"%data.living,hud.Paper)
	y+=35
	for row in detail:
		line(hud,y,"",row[0],row[1])
		y+=27
	hud.draw_rect(Rect2(40,y+4,226,1),hud.Border)
	y+=7
	line(hud,y,"damage","受损 %d   停用 %d"%[data.damaged,data.ruins],Alert if data.ruins else hud.Paper)
	y+=35
	for row in facilities:
		line(hud,y,"",row[0],row[1])
		y+=27

static func warning(hud):
	if not hud.hud.loss_warning.visible: return
	var failed:bool=hud.hud.warning_rules.warning_state(hud.arena.state).threshold_reached
	var instruction:="守住剩余设施" if hud.arena.running else "尽快修复废墟"
	var title:="已达到失守条件" if failed else "基地接近失守"
	hud.plate(377,80,526,44)
	hud.draw_rect(Rect2(377,80,4,44),Alert)
	hud.draw_texture(Works.icon("damage"),Vector2(391,86))
	if failed and hud.arena.running: instruction="本夜结束时结算"
	hud.caption(Vector2(430,109),title+"    /    "+instruction,Alert,19,true,457,HORIZONTAL_ALIGNMENT_CENTER)
