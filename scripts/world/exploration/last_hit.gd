extends RefCounted
## 只在本次野外探索被击倒时留下事实。方向是屏幕上的伤害来向，不记录敌人位置。
static func remember(s:Dictionary,loss:float,source:String,direction:Vector2,open_box:String):
	var trip:Dictionary=s.get("expedition",{})
	if not trip.get("active",false) or loss<=0. or s.player.vitals.hp>0.:return
	# 读档后搜索进度可能还在，但玩家未必打开了搜刮面板。
	var searching:bool=not open_box.is_empty() and trip.get("search",{}).get("box_id","")==open_box
	var hit:={"map_id":trip.map_id,"loss":loss,"searching":searching}
	if source in ["round","melee","self_blast"]:
		hit.source=source
		if source!="self_blast" and direction.is_finite() and not direction.is_zero_approx():
			hit.bearing=posmod(roundi((-direction).angle()*4./PI),8)
	trip.last_hit=hit

static func settle(s:Dictionary,bag:Dictionary):
	var hit:Dictionary=s.expedition.get("last_hit",{})
	if hit.is_empty():return
	if hit.get("map_id")==bag.map_id and s.player.vitals.hp<=0.:
		bag.last_hit=hit
	s.expedition.erase("last_hit")
