extends RefCounted
## Conservative broad phase for crowded 1280 × 720 HUDs. One 64-bit mask
## per 8px column, one bit per 12px row. Used only for display placement.
const COLUMNS:=160
var columns:=PackedInt64Array()

func _init():
	columns.resize(COLUMNS)

func clear():
	columns.fill(0)

func reserve(area:Rect2):
	var lo:=clampi(floori(area.position.y/12.),0,60)
	var hi:=clampi(ceili(area.end.y/12.),0,60)
	var mask:=(1<<hi)-(1<<lo)
	for x in range(maxi(0,floori(area.position.x/8.)),mini(COLUMNS,ceili(area.end.x/8.))):
		columns[x]|=mask

func overlaps(area:Rect2)->bool:
	# Callers reject off-screen candidates before querying.
	var mask:=(1<<ceili(area.end.y/12.))-(1<<floori(area.position.y/12.))
	for x in range(floori(area.position.x/8.),ceili(area.end.x/8.)):
		if columns[x]&mask:return true
	return false
