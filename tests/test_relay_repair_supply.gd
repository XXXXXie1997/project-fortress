extends "res://tests/test_relay_main_walk.gd"
## 第一天只调查中继，第二天回城郊找维修材料。不写入物资和角色状态。
func shown(text:String)->bool:
	return shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains(text))

func second_day():
	var bill:=Repair.power_quote(state)
	var need:int=bill.bill.price.scrap
	assert(need==19 and scrap()==0 and state.cycle.pending_loot.size()==1)
	assert(shown("修仓库和电厂要 %d 废料"%need) and shown("还缺 %d，战利品待领 2"%need))
	await key(KEY_R)
	await frames(126)
	await pick(shell.rows,"城郊")
	await mounted()
	var meters=instance_from_id(shell.arena.hud.get_meta("field_meters"))
	for id in ["starter_cache","cottage_box","road_parts"]:
		await loot_box(id)
		var left:int=need-inv.count(state,"scrap","bag")
		for tick in 300:
			if meters.visible and meters.remaining<=0 and meters.supply_time>0:break
			await physics_frame
		print("SUPPLY ",id," ",meters.supply_hint)
		assert(meters.visible and meters.remaining<=0 and meters.supply_time>0)
		assert(meters.supply_hint.contains("还差 %d 废料"%left if left>0 else "够修仓库和电厂"))
		await snapshot("tip-"+id)
	await walk(shell.arena.catalog.suburbs.points.escape.position)
	await key(KEY_F)
	await mounted()
	assert(state.phase=="dusk")
	await key(KEY_F3)
	assert(shown("按 B 存入背包废料再修"))
	await snapshot("before")
	await key(KEY_ESCAPE)
	ui=shell.arena.management
	await key(KEY_B)
	await choose("存入背包废料")
	await key(KEY_ESCAPE)
	await key(KEY_F3)
	assert(shown("仓库够用") and not shown("加建"))
	await snapshot("stored")
	await key(KEY_ESCAPE)
	await key(KEY_B)
	await choose("只修供电")
	await key(KEY_ESCAPE)
	await key(KEY_F3)
	assert(shown("加建发电厂") and not shown("修仓库"))
	await snapshot("after")
	print("SUPPLY_WALK_PASS need=",need," stock=",scrap())
	shell.request_exit()
