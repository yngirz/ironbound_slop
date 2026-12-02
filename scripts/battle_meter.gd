extends RefCounted

const WINDOW := 60.0
enum {DAMAGE, HEALING, ABSORBED, DODGED, TAKEN, DODGE_COUNT}
var events: Array[Vector3] = []
var totals := PackedFloat64Array([0,0,0,0,0,0])
var head := 0

func record(now: float, metric: int, amount: float) -> void:
	if amount <= 0:
		return
	expire(now)
	events.append(Vector3(now,metric,amount))
	totals[metric] += amount

func rates(now: float) -> PackedFloat64Array:
	expire(now)
	var result := totals.slice(0,DODGE_COUNT)
	for metric in range(result.size()):
		result[metric] = maxf(0,result[metric]/WINDOW)
	return result

func dodge_count(now: float) -> int:
	expire(now)
	return roundi(totals[DODGE_COUNT])

func expire(now: float) -> void:
	while head < events.size() and events[head].x <= now-WINDOW:
		var event := events[head]
		totals[int(event.y)] -= event.z
		head += 1
	if head >= 256:
		events = events.slice(head)
		head = 0
