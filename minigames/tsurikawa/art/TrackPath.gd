class_name TrackPath
extends RefCounted
## The real 3D route of one ride. Built from TrainMotion: the rails bend exactly where curve
## events push the passenger, and the train covers distance with its speed profile
## (accelerates out of the first station, brakes into the last one).

const SPEED := 14.0  # m/s at full speed
const TURN_RATE := 0.22  # rad per second per unit of curvature
const DT := 0.05
const LEAD_IN := 160.0  # straight track behind the start station
const LEAD_OUT := 260.0  # straight track after the end station

var motion: TrainMotion
var duration := 0.0
## samples along the route (by distance): position, heading (psi), distance
var s_list := PackedFloat32Array()
var p_list := PackedVector3Array()
var h_list := PackedFloat32Array()
## time -> distance
var _t_s := PackedFloat32Array()
var s_start := 0.0  # distance at t = 0 (first station)
var s_end := 0.0  # distance at the end of the ride (last station)


func _init(p_motion: TrainMotion) -> void:
	motion = p_motion
	duration = motion.level.duration
	_build()


static func speed_factor(t: float, dur: float) -> float:
	if t <= 0.0 or t >= dur:
		return 0.0
	return smoothstep(0.0, TrainMotion.DEPART_SEC, t) * smoothstep(0.0, TrainMotion.ARRIVE_SEC, dur - t)


static func dir_of(psi: float) -> Vector3:
	return Vector3(sin(psi), 0.0, -cos(psi))


func _build() -> void:
	# lead-in: straight, ending at the start station (s = LEAD_IN)
	var step := 2.0
	var s := 0.0
	while s < LEAD_IN:
		_add(s, Vector3(0, 0, LEAD_IN - s), 0.0)
		s += step
	s_start = LEAD_IN
	var pos := Vector3.ZERO
	var psi := 0.0
	var t := 0.0
	s = LEAD_IN
	_add(s, pos, psi)
	var last_sample := s
	while t < duration:
		_t_s.append(s)
		var v := SPEED * speed_factor(t, duration)
		psi += motion.curvature(t) * TURN_RATE * DT
		pos += dir_of(psi) * v * DT
		s += v * DT
		t += DT
		if s - last_sample >= 1.0:
			_add(s, pos, psi)
			last_sample = s
	_t_s.append(s)
	s_end = s
	_add(s, pos, psi)
	var e := 0.0
	while e < LEAD_OUT:
		e += step
		_add(s + e, pos + dir_of(psi) * e, psi)


func _add(s: float, p: Vector3, psi: float) -> void:
	if s_list.size() > 0 and s <= s_list[s_list.size() - 1] + 0.0001:
		return
	s_list.append(s)
	p_list.append(p)
	h_list.append(psi)


func distance_at(t: float) -> float:
	if t <= 0.0:
		return s_start
	var i := int(t / DT)
	if i >= _t_s.size() - 1:
		return s_end
	var f := (t - i * DT) / DT
	return lerpf(_t_s[i], _t_s[i + 1], f)


func length() -> float:
	return s_list[s_list.size() - 1]


func _index(s: float) -> int:
	var lo := 0
	var hi := s_list.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if s_list[mid] <= s:
			lo = mid
		else:
			hi = mid
	return lo


func position_at(s: float) -> Vector3:
	s = clampf(s, 0.0, length())
	var i := _index(s)
	var j := mini(i + 1, s_list.size() - 1)
	var f := 0.0 if j == i else (s - s_list[i]) / (s_list[j] - s_list[i])
	return p_list[i].lerp(p_list[j], f)


func heading_at(s: float) -> float:
	s = clampf(s, 0.0, length())
	var i := _index(s)
	var j := mini(i + 1, s_list.size() - 1)
	var f := 0.0 if j == i else (s - s_list[i]) / (s_list[j] - s_list[i])
	return lerpf(h_list[i], h_list[j], f)


## Frame on the track at distance s: origin on the track center (ground level), -Z = forward.
func transform_at(s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -heading_at(s)), position_at(s))


## Point at lateral offset x (+ = right of travel) and height y, at distance s.
func offset_point(s: float, x: float, y := 0.0) -> Vector3:
	return transform_at(s) * Vector3(x, y, 0.0)


## Distance from point to the track centerline near distance s (to keep scenery off the rails).
func clearance(p: Vector3, near_s: float, window := 80.0) -> float:
	var best := INF
	var i0 := _index(maxf(0.0, near_s - window))
	var i1 := _index(minf(length(), near_s + window))
	for i in range(i0, i1 + 1):
		var q := p_list[i]
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
	return best
