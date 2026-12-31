class_name WebcamSlot
extends RefCounted
## Bare piece of the screen kept for the streamer's camera, on the left between
## the telemetry and the speedometer. It moves above the central banner or
## narrows beside it, whichever leaves the larger picture.

const NOMINAL := Vector2(400, 225)
const REFERENCE := Vector2(1920, 1080)
const LEFT := 14.0
const GAP := 8.0


func frame(screen: Vector2, telemetry: Rect2, speedometer: Rect2, banner: Rect2) -> Rect2:
	var nominal := NOMINAL * minf(screen.x / REFERENCE.x, screen.y / REFERENCE.y)
	var top := telemetry.end.y + GAP
	var beside := minf(minf(nominal.x, banner.position.x - GAP - LEFT), (speedometer.position.y - GAP - top) * NOMINAL.aspect())
	var above := minf(nominal.x, (banner.position.y - GAP - top) * NOMINAL.aspect())
	var width := maxf(0.0, maxf(beside, above))
	var bottom := (speedometer.position.y if beside >= above else banner.position.y) - GAP
	return Rect2(LEFT, bottom - width / NOMINAL.aspect(), width, width / NOMINAL.aspect())
