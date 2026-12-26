extends RefCounted
## 配电图与实战共用。只读塔内电容，不分摊基地电量。
const Fixture=preload("res://scripts/base/actors/defense_fixture.gd")
const Drive=preload("res://scripts/base/turret_drive.gd")

static func assigned(state:Dictionary)->String:
	if state.phase!="night":return ""
	return state.cycle.night.get("snapshot",{}).get("drive",{}).get("tower","")

static func rounds(cap:Dictionary,cost:float)->int:
	var energy:=float(cap.get("energy",0.))
	if energy<float(cap.get("capacity",Fixture.Capacity)) and Fixture.needs_charge(cap,cost):return 0
	return floori((energy+1e-8)/cost)

static func read(building:Dictionary,boosted:bool,power:bool)->Dictionary:
	var prefix:="装匣  " if boosted else ""
	if building.durability<=0.:
		return {"short":"损毁","detail":prefix+"已损毁","charge":false,"blocked":true}
	var cap:Dictionary=building.get("capacitor",{})
	var cost:float=Drive.config.shot_energy if boosted else Fixture.BaseCost
	var count:=rounds(cap,cost)
	var energy:=float(cap.get("energy",0.))
	var maximum:=float(cap.get("capacity",Fixture.Capacity))
	var value:=String.num(energy,2).trim_suffix(".0")+" / "+String.num(maximum,2).trim_suffix(".0")+" 电"
	if count>0:
		var shots:="%d 发"%count
		return {"short":shots,"detail":prefix+value+"  ·  还能打 "+shots,"charge":false,"blocked":false}
	var percent:=clampi(floori(100.*energy/maximum),0,99)
	var reason:="充满后开火" if power else "断电，充不满"
	return {"short":"%d%%"%percent,"detail":prefix+value+"  ·  "+reason,"charge":true,"blocked":not power}
