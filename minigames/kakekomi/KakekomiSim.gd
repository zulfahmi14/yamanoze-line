class_name KakekomiSim
extends RefCounted
## Rules of one Kakekomi! run, without graphics (so bots can play it in tests).
## Inputs each step: want_sprint (hold), request_lane(-1/+1), request_hop().
## Outputs: state below + `events` (what happened this step, for sound/HUD).

const WALK := 3.0
const SPRINT := 5.5
const ACCEL := 10.0
const DECEL := 16.0
const DRAIN := 0.24  # stamina per second while sprinting
const RECOVER := 0.2
const RECOVER_STAND := 0.5  # standing on the escalator
const RESUME := 0.35  # after running out of breath, sprint again from here
const LANE_TIME := 0.18
const LANE_TIME_WET := 0.3
const HOP_TIME := 0.6
const STAGGER := 0.7
const STAGGER_MAJOR := 1.2
const STAGGER_WALL := 0.6
const STAGGER_GATE := 1.0
const STAGGER_WRONG := 2.4
const SLIP := 0.6
const GATE_MAX := WALK * 1.12  # faster than this through a ticket gate = ピンポーン
const ESC_SPEED := 2.0
const STAIRS_UP := 0.75
const STAIRS_DOWN := 0.85
const DOOR_CLOSE := 2.5  # seconds the doors take to close
const DOOR_ZONE := 3.0  # last metres before the door: lane +1 is fine (you are boarding)
const PLAYER_W := 0.5
const PLAYER_D := 0.4
const SUBSTEP := 1.0 / 120.0

## size [width, depth], low = can be hopped over, major = manners foul, person = counts as a bump
const KINDS := {
	"walker": {"w": 0.55, "d": 0.45, "person": true},
	"phone": {"w": 0.55, "d": 0.45, "person": true},
	"staff": {"w": 0.55, "d": 0.45, "person": true},
	"rider": {"w": 0.55, "d": 0.45, "person": true},
	"umbrella": {"w": 0.95, "d": 0.6, "person": true},
	"group": {"w": 2.3, "d": 0.5, "person": true},
	"suitcase": {"w": 0.6, "d": 1.1, "person": true},
	"stroller": {"w": 0.65, "d": 1.3, "person": true, "major": true},
	"elder": {"w": 0.55, "d": 0.5, "person": true, "major": true},
	"trolley": {"w": 1.1, "d": 0.9, "person": false},
	"bag": {"w": 0.5, "d": 0.4, "low": true},
	"puddle": {"w": 1.1, "d": 1.0, "low": true, "slip": true},
}

var level: KakekomiLevel
var t := 0.0
var s := 0.0
var v := 0.0
var lane := 0  # target lane
var x := 0.0  # actual lateral position (m), moves toward lane * LANE_W
var stamina := 1.0
var exhausted := false
var stagger := 0.0
var hop := 0.0
var want_sprint := false
var sprinting := false

var bumps := 0
var majors := 0
var yellow := 0
var gate_errors := 0
var wrong_turns := 0
var slips := 0

var finished := false
var boarded := false
var arrival := ""  # early | closing | pinched | missed
var arrival_t := 0.0

var events: Array = []
var obs: Array = []  # runtime copies of level obstacles

var _in_yellow := false
var _passed := {}  # gate / branch segments already handled
var _acc := 0.0


func _init(p_level: KakekomiLevel) -> void:
	level = p_level
	for o in level.obstacles:
		var r: Dictionary = o.duplicate(true)
		var k: Dictionary = KINDS.get(r.kind, KINDS.walker)
		r["w"] = k.w
		r["d"] = k.d
		r["hit"] = false
		r["x"] = float(r.lane) * KakekomiLevel.LANE_W
		r["cs"] = float(r.s)  # current s
		r["drift"] = 0  # 0 none, 1 warning, 2 moving, 3 done
		r["dt"] = 0.0
		r["active"] = true
		r["crossing"] = false
		obs.append(r)
	_update_obstacles(0.0)


# ------------------------------------------------------------------ input

func request_lane(dir: int) -> bool:
	# changing lanes stays possible while staggered (that is how you get around
	# a closed gate or a wall); only the forward speed is held at zero
	if finished:
		return false
	var target := clampi(lane + dir, -1, 1)
	if target == lane:
		return false
	# you cannot step through a wall (escalator divider, branch pillar, gate cabinet)
	for probe in [s, s + 0.8]:
		if level.blocked(target, probe) and not level.blocked(lane, probe):
			return false
	if level.kind_at(s) == "escalator":
		return false  # stuck on your escalator until the top
	lane = target
	return true


func request_hop() -> bool:
	if finished or stagger > 0.0 or hop > 0.0:
		return false
	hop = HOP_TIME
	events.append({"type": "hop"})
	return true


func airborne() -> bool:
	return hop > 0.06


func time_left() -> float:
	return level.time_limit - t


## 1 = doors fully open, 0 = closed.
func door_gap(at := -1.0) -> float:
	var tt := t if at < 0.0 else at
	return clampf(1.0 - (tt - level.time_limit) / DOOR_CLOSE, 0.0, 1.0)


func progress() -> float:
	return clampf(s / level.length, 0.0, 1.0)


func lane_x() -> float:
	return lane * KakekomiLevel.LANE_W


# ------------------------------------------------------------------ step

func step(delta: float) -> void:
	events.clear()
	if finished:
		return
	_acc += delta
	while _acc >= SUBSTEP and not finished:
		_acc -= SUBSTEP
		_substep(SUBSTEP)


func _substep(dt: float) -> void:
	t += dt
	var kind := level.kind_at(s)
	var seg := level.segment_at(s)

	# --- speed
	var on_stand := kind == "escalator" and lane == -1
	var target := WALK
	sprinting = want_sprint and not exhausted and not on_stand
	if sprinting:
		target = SPRINT
	if kind == "stairs":
		target *= STAIRS_UP if float(seg.rise) > 0.0 else STAIRS_DOWN
	elif kind == "escalator":
		target = ESC_SPEED if on_stand else ESC_SPEED + target * 0.5
	if stagger > 0.0:
		stagger -= dt
		target = 0.0
	v = move_toward(v, target, (ACCEL if target > v else DECEL) * dt)

	# --- stamina
	if sprinting and v > WALK + 0.05:
		stamina -= DRAIN * dt
		if stamina <= 0.0:
			stamina = 0.0
			exhausted = true
			events.append({"type": "tired"})
	else:
		stamina = minf(1.0, stamina + (RECOVER_STAND if on_stand else RECOVER) * dt)
	if exhausted and stamina >= RESUME:
		exhausted = false

	# --- lateral
	var lt := LANE_TIME_WET if level.wet else LANE_TIME
	x = move_toward(x, lane_x(), KakekomiLevel.LANE_W / lt * dt)
	if hop > 0.0:
		hop = maxf(0.0, hop - dt)

	# --- move forward, then resolve what we ran into
	var s_prev := s
	s += v * dt
	_update_obstacles(dt)
	_check_walls(s_prev)
	_check_gates(s_prev)
	_check_branch(s_prev)
	_check_obstacles()
	_check_yellow()

	# --- the door
	if s >= level.length:
		s = level.length
		_board()
	elif t >= level.time_limit + DOOR_CLOSE:
		_finish("missed")


func _board() -> void:
	var gap := door_gap()
	if t <= level.time_limit:
		_finish("early")
	elif gap >= 0.5:
		_finish("closing")
	elif gap > 0.0:
		_finish("pinched")
	else:
		_finish("missed")


func _finish(how: String) -> void:
	finished = true
	arrival = how
	arrival_t = t
	boarded = how != "missed"
	events.append({"type": "finish", "how": how})


func _stagger(sec: float) -> void:
	stagger = maxf(stagger, sec)
	v = 0.0


func _current_lane() -> int:
	return clampi(roundi(x / KakekomiLevel.LANE_W), -1, 1)


func _check_walls(s_prev: float) -> void:
	var cl := _current_lane()
	# probe a little ahead of the body
	if level.blocked(cl, s + PLAYER_D * 0.5) and not level.blocked(cl, s_prev + PLAYER_D * 0.5 - 0.001):
		s = s_prev
		_stagger(STAGGER_WALL)
		events.append({"type": "wall"})


func _check_gates(s_prev: float) -> void:
	for g in level.segments:
		if g.kind != "gate" or _passed.has(g.s0):
			continue
		if s_prev < g.s0 and s >= g.s0:
			var cl := _current_lane()
			if cl in g.get("broken", []):
				continue  # handled as a wall
			if v > GATE_MAX:
				s = g.s0 - 0.5
				_stagger(STAGGER_GATE)
				gate_errors += 1
				events.append({"type": "gate_error", "lane": cl})
			else:
				_passed[g.s0] = true
				events.append({"type": "gate_ok", "lane": cl})


func _check_branch(s_prev: float) -> void:
	for g in level.segments:
		if g.kind != "branch" or _passed.has(g.s0):
			continue
		if s_prev < g.s0 and s >= g.s0:
			_passed[g.s0] = true
			var cl := _current_lane()
			if cl != int(g.correct):
				wrong_turns += 1
				_stagger(STAGGER_WRONG)
				lane = int(g.correct)
				events.append({"type": "wrong"})
			else:
				events.append({"type": "branch_ok"})


func _check_yellow() -> void:
	var on := level.kind_at(s) == "platform" and x > KakekomiLevel.LANE_W * 0.6 and s < level.length - DOOR_ZONE
	if on and not _in_yellow:
		yellow += 1
		events.append({"type": "yellow"})
	_in_yellow = on


func _check_obstacles() -> void:
	var on_escalator := level.kind_at(s) == "escalator"
	for o in obs:
		if not o.active or o.hit:
			continue
		var ds: float = o.cs - s
		if absf(ds) > 3.0:
			continue
		var dx: float = absf(o.x - x)
		if dx >= (o.w + PLAYER_W) * 0.5:
			continue
		var reach: float = (o.d + PLAYER_D) * 0.5
		if absf(ds) >= reach:
			continue
		var k: Dictionary = KINDS.get(o.kind, KINDS.walker)
		# on an escalator you just queue behind people
		if o.kind == "rider" or on_escalator:
			if ds > 0.0:
				s = o.cs - reach
				v = minf(v, maxf(0.0, o.v))
			continue
		if k.get("low", false):
			if airborne():
				continue
			o.hit = true
			if k.get("slip", false):
				slips += 1
				_stagger(SLIP)
				events.append({"type": "slip"})
			else:
				_stagger(STAGGER_WALL)
				events.append({"type": "trip"})
			continue
		o.hit = true
		if k.get("person", false):
			bumps += 1
			var major: bool = k.get("major", false)
			if major:
				majors += 1
			_stagger(STAGGER_MAJOR if major else STAGGER)
			events.append({"type": "bump", "kind": o.kind, "major": major})
		else:
			_stagger(STAGGER_MAJOR)
			events.append({"type": "bump", "kind": o.kind, "major": false})


func _update_obstacles(dt: float) -> void:
	for o in obs:
		var base: float = float(o.s) + float(o.v) * t
		if o.get("loop", false):
			var a: float = o.from
			var span: float = float(o.until) - a
			o.cs = a + fposmod(base - a, span)
		else:
			o.cs = base
		o.active = o.cs >= float(o.get("from", -INF)) and o.cs <= float(o.get("until", INF))
		# phone walkers drift into your lane (with a warning first)
		if o.has("drift_to") and o.drift < 3:
			match int(o.drift):
				0:
					if o.cs - s <= float(o.drift_gap) + 0.6 * maxf(v, WALK) and o.cs > s:
						o.drift = 1
						o.dt = 0.6
				1:
					o.dt -= dt
					if o.dt <= 0.0:
						o.drift = 2
				2:
					var tx: float = float(o.drift_to) * KakekomiLevel.LANE_W
					o.x = move_toward(o.x, tx, KakekomiLevel.LANE_W / 0.6 * dt)
					if is_equal_approx(o.x, tx):
						o.drift = 3
		# trolleys cross from one wall to the other when you come close
		if o.kind == "trolley":
			if not o.crossing and o.cs - s <= float(o.get("cross_gap", 14.0)):
				o.crossing = true
			if o.crossing:
				var dir := 1.0 if float(o.lane) < 0.0 else -1.0
				o.x = clampf(o.x + dir * 1.25 * dt, -3.4, 3.4)


## True while a phone walker shows its warning (for the "!" above the head).
static func drifting(o: Dictionary) -> bool:
	return int(o.get("drift", 0)) in [1, 2]


# ------------------------------------------------------------------ results

func manners_ok() -> bool:
	return bumps <= 1 and majors == 0 and yellow == 0


func stars() -> int:
	if not boarded:
		return 0
	var n := 1
	if manners_ok():
		n += 1
	if arrival == "early":
		n += 1
	return n
