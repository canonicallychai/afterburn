extends RefCounted
## Standing duel collision dimensions, checked against the real actor by tests.
const HEIGHT: float = 2.14894199371338
const RADIUS: float = 0.2681385576725
const EYE_HEIGHT: float = 1.9625
const SIZE := Vector3(RADIUS*2,HEIGHT,RADIUS*2)
const CENTER := Vector3(0,HEIGHT/2,0)
static func is_reference(item: Dictionary) -> bool:
	return item.get("type","") in ["spawn1","spawn2"]
