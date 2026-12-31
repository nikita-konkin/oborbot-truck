extends RefCounted
## Room a scripted truck has before the one driving the same way in its lane.

const SIGHT_M := 22.0
const LANE_M := 2.6
const GAP_M := 9.0


func room(body: Node3D, others: Array) -> float:
	var room := INF
	var forward := -body.transform.basis.z
	var right := body.transform.basis.x
	for other: Node3D in others:
		var offset := other.position - body.position
		if offset.length_squared() > SIGHT_M * SIGHT_M:
			continue
		var ahead := offset.dot(forward)
		if ahead > 0.0 and ahead <= SIGHT_M and absf(offset.dot(right)) < LANE_M and forward.dot(-other.transform.basis.z) > 0.5:
			room = minf(room, maxf(0.0, ahead - GAP_M))
	return room
