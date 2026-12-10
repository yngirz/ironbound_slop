extends RefCounted

const WINDOW := 60.0
enum {DAMAGE, HEALING, ABSORBED, DODGED, TAKEN, DODGE_COUNT}
var events: Array[Vector4] = []
var hero_totals: Dictionary = {}
var totals := PackedFloat64Array([0,0,0,0,0,0])
var head := 0

func record(now: float, metric: int, amount: float, hero := -1) -> void:
	if amount <= 0:
		return
	expire(now)
	events.append(Vector4(now,metric,amount,hero))
	totals[metric] += amount
	if hero >= 0 and metric in [DAMAGE,HEALING]:
		var key := Vector2i(hero,metric)
		hero_totals[key] = float(hero_totals.get(key,0.0))+amount

func rates(now: float) -> PackedFloat64Array:
	expire(now)
	var result := totals.slice(0,DODGE_COUNT)
	for metric in range(result.size()):
		result[metric] = maxf(0,result[metric]/sample_seconds(now))
	return result

func hero_rate(now: float, hero: int, metric: int) -> float:
	expire(now)
	return maxf(0.0,float(hero_totals.get(Vector2i(hero,metric),0.0))/sample_seconds(now))

func sample_seconds(now: float) -> float:
	return clampf(now,1.0,WINDOW)

func dodge_count(now: float) -> int:
	expire(now)
	return roundi(totals[DODGE_COUNT])

func expire(now: float) -> void:
	while head < events.size() and events[head].x <= now-WINDOW:
		var event := events[head]
		totals[int(event.y)] -= event.z
		if event.w >= 0 and int(event.y) in [DAMAGE,HEALING]:
			var key := Vector2i(int(event.w),int(event.y))
			hero_totals[key] = maxf(0.0,float(hero_totals.get(key,0.0))-event.z)
		head += 1
	if head >= 256:
		events = events.slice(head)
		head = 0
