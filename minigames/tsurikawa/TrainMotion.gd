class_name TrainMotion
extends RefCounted
## Turns a LevelData into the forces the train puts on the passenger over time.
## Pure math (no nodes) so the same numbers drive physics, the rails preview, visuals and tests.
##   push(t).x = sideways push on the passenger (+ = to the right)
##   push(t).y = forward/back push (+ = pushed forward, e.g. braking)

const JOINT_GAP := 0.16  # "katan" ... "koton"
const DEPART_SEC := 5.0
const ARRIVE_SEC := 6.0

var level: LevelData


func _init(p_level: LevelData) -> void:
	level = p_level


static func shape(u: float) -> float:
	## 0 -> ramp up -> hold -> ramp down -> 0 over u in [0, 1].
	if u <= 0.0 or u >= 1.0:
		return 0.0
	return smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.75, 1.0, u))


static func _hash_sign(k: int) -> float:
	var v := sin(float(k) * 12.9898) * 43758.5453
	return 1.0 if v - floor(v) > 0.5 else -1.0


func push(t: float) -> Vector2:
	var x := 0.0
	var y := 0.0
	for w in level.sway_waves:
		x += w.x * sin(TAU * w.y * t + w.z)
	x += joint_push(t)
	for e in level.events:
		var u: float = (t - e.t) / e.len
		if u <= 0.0 or u >= 1.0:
			continue
		var d: float = e.dir * e.strength
		match int(e.type):
			LevelData.Ev.CURVE:
				x += d * shape(u)
			LevelData.Ev.WIND:
				x += d * shape(u) * (0.7 + 0.3 * sin(9.0 * t))
			LevelData.Ev.PUSH:
				x += d * sin(PI * u)
			LevelData.Ev.EXPRESS:
				x += d * 0.6 * sin(TAU * 2.5 * (t - e.t)) * sin(PI * u)
			LevelData.Ev.BRAKE:
				y += d * shape(u)
			LevelData.Ev.EMERGENCY:
				y += d * sin(PI * u)
				x += 0.5 * e.strength * sin(TAU * 1.7 * t) * sin(PI * u)
	# Departure pushes you back, arrival braking pushes you forward.
	if t < DEPART_SEC:
		y -= 1.0 * sin(PI * t / DEPART_SEC)
	var to_end := level.duration - t
	if to_end < ARRIVE_SEC and to_end > 0.0:
		y += 1.1 * sin(PI * (ARRIVE_SEC - to_end) / ARRIVE_SEC)
	return Vector2(x, y)


func joint_times(from_t: float, to_t: float) -> Array[float]:
	## Times of rail joints between from_t and to_t (first click of each pair).
	var out: Array[float] = []
	if level.joint_interval <= 0.0:
		return out
	var k := maxi(1, int(ceil(from_t / level.joint_interval)))
	while k * level.joint_interval <= to_t:
		out.append(k * level.joint_interval)
		k += 1
	return out


func joint_push(t: float) -> float:
	if level.joint_interval <= 0.0 or t < level.joint_interval:
		return 0.0
	var k := int(floor(t / level.joint_interval))
	var tj := k * level.joint_interval
	var s := _hash_sign(k) * level.joint_strength
	var v := 0.0
	for off in [0.0, JOINT_GAP]:
		var dt: float = t - tj - off
		if dt >= 0.0:
			v += s * exp(-dt / 0.08) * (1.0 if off == 0.0 else 0.8)
	return v


func curvature(t: float) -> float:
	## How the rails bend at time t (+ = bending right). Curves push you to the OUTSIDE,
	## so a curve that pushes right bends the rails left.
	var c := 0.0
	for e in level.events:
		if int(e.type) != LevelData.Ev.CURVE:
			continue
		var u: float = (t - e.t) / e.len
		c += -float(e.dir) * shape(u) * (e.strength / 3.0)
	return c


func upcoming_event(t: float, window: float) -> Dictionary:
	## The next event starting within `window` seconds (or already active), for the LED board.
	for e in level.events:
		if t >= e.t - window and t < e.t + e.len:
			return e
	return {}
