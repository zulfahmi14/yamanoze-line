class_name SeatSim
extends RefCounted
## Rules of one Seat Hunter! ride, without graphics (so bots can play it in tests).
##
## Positions are in "seat units": seat i is at x = i (0..6, left to right). Standing people have a
## float `pos` along the bench (-1.5 and 7.5 are the doors at both ends).
## Inputs: request_move(seat), request_offer().  Outputs: state below + `events` of the last step.
##
## One station: RUN (hints play) -> doors open -> leavers stand, seats free, everyone rushes in,
## new people board -> doors close -> RUN to the next station. Ends at your destination.

const SEATS := 7
const WALK := 2.2  # seats per second (0.45 s per seat)
const WALK_DOORS := 1.7  # people are getting on and off
const WALK_PRIORITY := 1.0
const WALK_EXIT := 2.6
const DWELL := 4.5  # doors open
const FREE_DELAY := 0.6  # the leaver steps away, then the seat is free
const SHIFT_DELAY := 0.45  # a partner slides over...
const SHIFT_FREE := 1.05  # ...and their own seat frees a bit later
const FAKE_SIT := 1.4  # a "faker" stands up and sits back down after this
const BOARD_AT := 1.5
const FILL_AT := 2.3  # people getting on take any seat nobody is heading for
const ANNOUNCE := 6.0  # 「まもなく…」 seconds before arrival
const BRAKE := 2.5
const CLAIM_R := 0.2
const OFFER_WINDOW := 6.0
const NEAR := 1.2  # a priority passenger this close to your seat is "standing in front of you"
const FINISH_HOLD := 1.2
const SUBSTEP := 1.0 / 60.0
const DOOR_X := 7.6  # where people get on/off (both ends: -1.6 / 7.6)
const WAIT_DOOR := 6.7  # where new people stand, by the door (-0.7 on the other side)
const GIVE_AFTER := 1.2
const TIRED := 0.3  # below this part of the bar you walk slower
const TIRED_WALK := 0.65

## Hint kinds: value = how much it says "I'm getting off" (negative = "I'm not"),
## strength = how visible it is (before the level's cue_scale), icon for the hint bubbles.
const CUES := {
	"pocket_phone": {"value": 0.45, "strength": 0.6},
	"jacket_on": {"value": 0.6, "strength": 0.85},
	"look_lcd": {"value": 0.25, "strength": 0.4},
	"lift_bag": {"value": 0.6, "strength": 0.85},
	"earphones_off": {"value": 0.45, "strength": 0.55},
	"close_book": {"value": 0.45, "strength": 0.6},
	"look_window": {"value": 0.3, "strength": 0.45},
	"wake_up": {"value": 0.9, "strength": 0.95},
	"fidget": {"value": 0.12, "strength": 0.35},
	"shiver": {"value": -0.8, "strength": 0.55},
	"stretch": {"value": -0.2, "strength": 0.4},
}

## Hint scripts: [cue, seconds before the doors open] (times are multiplied by lead_scale).
const STYLES := {
	"phone": [["pocket_phone", 13.0], ["look_lcd", 8.5], ["lift_bag", 5.0]],
	"jacket": [["jacket_on", 12.0], ["look_window", 4.0]],
	"bag": [["look_lcd", 11.0], ["lift_bag", 7.0]],
	"book": [["close_book", 11.5], ["look_lcd", 6.0]],
	"earphones": [["earphones_off", 10.0], ["lift_bag", 5.0]],
	"subtle": [["look_lcd", 8.0], ["look_window", 4.5], ["pocket_phone", 3.0]],
	"sleeper": [["wake_up", 1.9]],
	# not getting off: stands up to stretch / put a bag on the rack, then sits back down
	"fake": [["look_lcd", 9.0], ["fidget", 5.0], ["stretch", 2.0]],
	# not getting off: cold air-con, so the jacket goes on
	"shiver": [["shiver", 10.0], ["jacket_on", 8.5]],
}

## Other standing people. reaction = seconds to act on a hint, read = how subtle a hint they see
## (sees strength >= 1 - read), greed = how many seats they walk, fooled = chance a faker fools them.
const RIVALS := {
	"lazy": {"reaction": 2.0, "read": 0.3, "greed": 1.0, "fooled": 0.9},
	"normal": {"reaction": 1.5, "read": 0.5, "greed": 2.0, "fooled": 0.6},
	"sharp": {"reaction": 1.1, "read": 0.62, "greed": 3.0, "fooled": 0.45},
	"veteran": {"reaction": 0.8, "read": 0.75, "greed": 4.0, "fooled": 0.25},
	"boarder": {"reaction": 0.4, "read": 0.0, "greed": 9.0, "fooled": 0.0},
}

var level: SeatLevel
var variant: Dictionary
var variant_index := 0
var rng := RandomNumberGenerator.new()

var t := 0.0
var hop := 0  # running from station `hop` to station `hop + 1`
var phase := "run"  # run | doors | done
var phase_t := 0.0
var last_stop := 0  # last station whose doors opened

var people: Array = []  # Dictionaries, see _person(); people[0] is you
var seat_occ: Array = []  # person id per seat, -1 = free
var events: Array = []

var finished := false
var result := ""  # seated | standing
var first_seat_stop := -1
var seated_stop := -1  # stop where you sat for the last time
var fooled := 0
var violations := 0
var toku := 0  # seats given
var lost := 0  # seats a rival took right under your nose
var offer_t := -1.0  # time left to give your seat (-1 = nobody needs it)
var offer_id := -1
var stamina := 100.0  # your legs (level.stamina_max = full)
var tired := false
var min_stamina := 1.0  # lowest part of the bar you had (stats / tuning)

var _carry: Array = []  # events from request_*() calls between steps
var _cues: Array = []  # scheduled hints for the coming stop
var _cue_i := 0
var _queue: Array = []  # scheduled actions [{at, what, ...}]
var _hop_start_t := 0.0
var _announced := false
var _braked := false
var _finish_at := -1.0


func _init(p_level: SeatLevel, p_variant := 0, seed_value := 1) -> void:
	level = p_level
	variant_index = clampi(p_variant, 0, level.variants.size() - 1)
	variant = level.variants[variant_index]
	rng.seed = seed_value * 104729 + variant_index * 31 + level.number
	seat_occ.resize(SEATS)
	stamina = level.stamina_max
	var you := _person("player")
	you.pos = float(variant.start)
	you.target = you.pos
	you.arrived_t = -1000.0
	for i in SEATS:
		var p := _person("sitter")
		p.spec = variant.sitters[i]
		p.seat = i
		p.pos = float(i)
		p.target = p.pos
		p.state = "seated"
		p.look = int(p.spec.get("look", i))
		seat_occ[i] = p.id
	for r in variant.rivals:
		_add_rival(r.preset, float(r.pos), float(r.pos))
	_schedule_cues(1)


# ================================================================== public API

func player() -> Dictionary:
	return people[0]


func request_move(seat: int) -> void:
	var p := player()
	if finished or p.state != "standing":
		return
	var target := float(clampi(seat, 0, SEATS - 1))
	if absf(p.target - target) < 0.01:
		return
	p.target = target
	p.arrived_t = INF


func request_offer() -> void:
	if finished or offer_id < 0 or player().state != "seated":
		return
	var you := player()
	var pr: Dictionary = people[offer_id]
	var s: int = you.seat
	you.seat = -1
	you.state = "standing"
	you.target = float(s)
	you.pos = float(s)
	you.arrived_t = t
	pr.seat = s
	pr.state = "seated"
	pr.pos = float(s)
	pr.target = pr.pos
	pr.handled = true
	seat_occ[s] = pr.id
	toku += 1
	_carry.append({"type": "offered", "seat": s, "id": pr.id, "kind": pr.kind, "t": t})
	offer_t = -1.0
	offer_id = -1
	_finish_at = -1.0


func can_offer() -> bool:
	return offer_id >= 0 and offer_t > 0.0 and player().state == "seated"


func is_seated() -> bool:
	return player().state == "seated"


func stations_left() -> int:
	return level.stop_count() - hop - (1 if phase == "doors" else 0)


func time_to_station() -> float:
	return maxf(0.0, level.run_time - phase_t) if phase == "run" else 0.0


## 0..1 along the whole ride (for the route bar).
func progress() -> float:
	var hops := float(level.stop_count())
	if phase == "run":
		return clampf((hop + phase_t / level.run_time) / hops, 0.0, 1.0)
	return clampf(float(last_stop) / hops, 0.0, 1.0)


## 0..1 of a full bar.
func stamina_ratio() -> float:
	return clampf(stamina / maxf(level.stamina_max, 1.0), 0.0, 1.0)


func manners_ok() -> bool:
	return violations == 0 and fooled <= 1


func fast_ok() -> bool:
	return first_seat_stop > 0 and first_seat_stop <= level.par


func stars() -> int:
	if result != "seated":
		return 0
	return 1 + int(fast_ok()) + int(manners_ok())


# ================================================================== simulation

func step(dt: float) -> void:
	events.clear()
	events.append_array(_carry)
	_carry.clear()
	if finished:
		return
	var left := minf(dt, 0.25)
	while left > 0.0 and not finished:
		var h := minf(left, SUBSTEP)
		_step(h)
		left -= h


func _step(dt: float) -> void:
	t += dt
	phase_t += dt
	_run_queue()
	if phase == "run":
		while _cue_i < _cues.size() and phase_t >= _cues[_cue_i].time:
			_fire_cue(_cues[_cue_i])
			_cue_i += 1
		if not _announced and phase_t >= level.run_time - ANNOUNCE:
			_announced = true
			_ev({"type": "announce", "stop": hop + 1})
		if not _braked and phase_t >= level.run_time - BRAKE:
			_braked = true
			_ev({"type": "brake", "stop": hop + 1})
			if player().state == "standing":
				stamina -= level.brake_cost
		if phase_t >= level.run_time:
			_open_doors()
	elif phase == "doors" and phase_t >= DWELL:
		_close_doors()
	if finished:
		return
	_stamina(dt)
	if finished:
		return
	_move(dt)
	_rivals_think()
	_claims()
	_offer_rules(dt)
	_check_early_finish()


## Standing drains your legs (more while walking), sitting recharges them. Empty = you give up.
func _stamina(dt: float) -> void:
	var you := player()
	if you.state == "seated":
		stamina = minf(level.stamina_max, stamina + level.recharge * dt)
	else:
		var walking: bool = absf(you.pos - you.target) > 0.0
		stamina -= (level.drain + (level.walk_drain if walking else 0.0)) * dt
	min_stamina = minf(min_stamina, stamina_ratio())
	var now_tired := stamina_ratio() < TIRED
	if now_tired != tired:
		tired = now_tired
		_ev({"type": "tired" if tired else "rested"})
	if stamina <= 0.0:
		stamina = 0.0
		_ev({"type": "exhausted"})
		_finish("exhausted")


func _ev(e: Dictionary) -> void:
	e["t"] = t
	events.append(e)


func _person(role: String) -> Dictionary:
	var p := {
		"id": people.size(), "role": role, "seat": -1, "pos": 0.0, "target": 0.0, "arrived_t": -1000.0,
		"state": "standing", "spec": {}, "look": people.size() * 7 + 3, "kind": "",
		"handled": false, "evidence": {}, "pending": [], "home": 0.0, "giver": -1,
		"reaction": 1.0, "read": 0.5, "greed": 2.0, "fooled": 0.5, "preset": "",
	}
	people.append(p)
	return p


func _add_rival(preset: String, pos: float, target: float) -> Dictionary:
	var r := _person("rival")
	var prm: Dictionary = RIVALS.get(preset, RIVALS.normal)
	for k in prm:
		r[k] = prm[k]
	r.preset = preset
	r.pos = pos
	r.target = target
	r.home = target
	r.arrived_t = -1000.0 if absf(pos - target) < 0.01 else INF
	return r


func _queue_at(at: float, item: Dictionary) -> void:
	item["at"] = at
	_queue.append(item)


func _run_queue() -> void:
	var i := 0
	while i < _queue.size():
		var q: Dictionary = _queue[i]
		if q.at > t:
			i += 1
			continue
		_queue.remove_at(i)
		match str(q.what):
			"free":
				if seat_occ[q.seat] == q.id:
					seat_occ[q.seat] = -1
					_ev({"type": "seat_free", "seat": q.seat})
			"shift":
				var pt: Dictionary = people[q.id]
				if pt.state == "seated" and seat_occ[q.to] == -2:
					seat_occ[q.to] = pt.id
					pt.seat = q.to
					pt.pos = float(q.to)
					pt.target = pt.pos
					_ev({"type": "shift", "id": pt.id, "from": q.from, "to": q.to})
					_queue_at(t + SHIFT_FREE - SHIFT_DELAY, {"what": "free", "seat": q.from, "id": pt.id})
			"sit_back":
				_ev({"type": "sit_back", "seat": q.seat, "id": q.id})
				# fooled = you walked over to them during this ride between stations (not: you happened
				# to be standing there already)
				var you := player()
				var moved: bool = you.arrived_t > _hop_start_t
				if you.state == "standing" and moved and (absf(you.pos - q.seat) <= CLAIM_R + 0.3 or absf(you.target - q.seat) < 0.01):
					fooled += 1
					_ev({"type": "fooled", "seat": q.seat})
			"board":
				_board(q.b)
			"fill":
				_fill_free_seats()
			"give":
				_someone_gives(people[q.id])


# ------------------------------------------------------------------ hints

func _schedule_cues(stop: int) -> void:
	_cues.clear()
	_cue_i = 0
	_announced = false
	_braked = false
	if stop >= level.stop_count():
		return  # next stop is your destination: nothing to read any more
	for p in people:
		if p.state != "seated" or p.role == "player":
			continue
		var spec: Dictionary = p.spec
		var script: Array = []
		var frees: int = p.seat
		if int(spec.get("leave", 0)) == stop:
			script = STYLES.get(str(spec.get("style", "bag")), STYLES.bag)
			if spec.has("partner"):
				frees = p.seat + int(spec.partner)
		elif int(spec.get("fake", 0)) == stop:
			script = STYLES.fake
		elif int(spec.get("shiver", 0)) == stop:
			script = STYLES.shiver
		for c in script:
			_add_cue(p, str(c[0]), level.run_time - float(c[1]) * level.lead_scale, frees)
		# background noise: people who are not getting off still move around
		if script.is_empty() or spec.has("partner"):
			if rng.randf() < level.noise * 0.45:
				_add_cue(p, "fidget", rng.randf_range(1.5, level.run_time - 1.0), p.seat)
			if rng.randf() < level.noise * 0.3:
				_add_cue(p, "look_lcd", rng.randf_range(2.0, level.run_time - 2.0), p.seat)
	_cues.sort_custom(func(a, b): return a.time < b.time)


func _add_cue(p: Dictionary, kind: String, time: float, frees: int) -> void:
	var c: Dictionary = CUES[kind]
	_cues.append({"time": maxf(0.3, time), "id": p.id, "seat": p.seat, "kind": kind, "frees": frees,
		"value": float(c.value), "strength": clampf(float(c.strength) * level.cue_scale, 0.0, 1.0)})


func _fire_cue(c: Dictionary) -> void:
	var p: Dictionary = people[c.id]
	if p.state != "seated" or p.seat != c.seat:
		return
	var e := c.duplicate()
	e["type"] = "cue"
	e["partner"] = int(p.spec.get("partner", 0)) if c.frees != c.seat else 0
	e["bubble"] = level.bubbles
	_ev(e)
	for r in people:
		if r.role == "rival" and r.state == "standing" and c.strength >= 1.0 - r.read:
			var seat: int = c.frees if r.read >= 0.7 else c.seat
			r.pending.append([t + r.reaction, seat, c.value])


# ------------------------------------------------------------------ stations

func _open_doors() -> void:
	phase = "doors"
	phase_t = 0.0
	var stop := hop + 1
	last_stop = stop
	_ev({"type": "doors_open", "stop": stop})
	if stop >= level.stop_count():
		_finish("seated" if is_seated() else "standing")
		return
	for p in people:
		if p.state != "seated" or p.role == "player":
			continue
		var spec: Dictionary = p.spec
		if int(spec.get("leave", 0)) == stop:
			var s: int = p.seat
			var frees := s
			p.state = "exiting"
			p.seat = -1
			p.target = -DOOR_X + 6.0 if s < 3 else DOOR_X
			p.pos = float(s)
			if spec.has("partner") and _partner_ok(s + int(spec.partner)):
				frees = s + int(spec.partner)
				var pt: Dictionary = people[seat_occ[frees]]
				seat_occ[s] = -2  # reserved for the partner
				_queue_at(t + SHIFT_DELAY, {"what": "shift", "id": pt.id, "from": frees, "to": s})
			else:
				_queue_at(t + FREE_DELAY, {"what": "free", "seat": s, "id": p.id})
			_ev({"type": "stand", "seat": s, "id": p.id, "frees": frees})
			_rivals_see_stand(frees, false)
		elif int(spec.get("fake", 0)) == stop:
			_ev({"type": "stand", "seat": p.seat, "id": p.id, "frees": p.seat, "fake": true})
			_queue_at(t + FAKE_SIT, {"what": "sit_back", "seat": p.seat, "id": p.id})
			_rivals_see_stand(p.seat, true)
	_queue_at(t + FILL_AT, {"what": "fill"})
	for b in variant.get("board", []):
		if int(b.stop) == stop:
			_queue_at(t + BOARD_AT + rng.randf_range(0.0, 0.4), {"what": "board", "b": b})


func _partner_ok(seat: int) -> bool:
	if seat < 0 or seat >= SEATS or seat_occ[seat] < 0:
		return false
	var pt: Dictionary = people[seat_occ[seat]]
	return pt.role == "sitter" and pt.state == "seated"


func _rivals_see_stand(seat: int, fake: bool) -> void:
	for r in people:
		if r.role != "rival" or r.state != "standing":
			continue
		var v := 1.0
		if fake and rng.randf() >= r.fooled:
			v = 0.0
		r.pending.append([t + r.reaction * 0.5, seat, v])


## A seated commuter stands up for the priority passenger (when you had no seat to give).
func _someone_gives(pr: Dictionary) -> void:
	if pr.handled or pr.state != "standing" or pr.giver < 0:
		return
	var g: Dictionary = people[pr.giver]
	if g.state != "seated" or absf(pr.pos - g.seat) > CLAIM_R:
		return
	var s: int = g.seat
	g.role = "rival"
	for k in RIVALS.lazy:
		g[k] = RIVALS.lazy[k]
	g.preset = "lazy"
	g.state = "standing"
	g.seat = -1
	g.pos = float(s) + (0.5 if s < SEATS - 1 else -0.5)  # steps aside, not in front of a seat
	g.target = g.pos
	g.home = g.pos
	g.arrived_t = t
	pr.seat = s
	pr.state = "seated"
	pr.handled = true
	seat_occ[s] = pr.id
	_ev({"type": "other_offered", "seat": s, "id": pr.id, "giver": g.id})


func _fill_free_seats() -> void:
	var you := player()
	for s in SEATS:
		if seat_occ[s] != -1 or _targeted(s, -1):
			continue
		if you.state == "standing" and absf(you.target - s) < 0.01:
			continue
		var from_left := s < 3 or (s == 3 and rng.randf() < 0.5)
		var r := _add_rival("boarder", -DOOR_X + 6.0 if from_left else DOOR_X, float(s))
		_ev({"type": "board", "id": r.id, "kind": "commuter"})


func _close_doors() -> void:
	_ev({"type": "doors_close", "stop": hop + 1})
	hop += 1
	phase = "run"
	phase_t = 0.0
	_hop_start_t = t
	for r in people:
		if r.role == "rival":
			if r.preset == "boarder":
				for k in RIVALS.lazy:
					r[k] = RIVALS.lazy[k]
				r.preset = "lazy"
			r.evidence = {}
			r.pending = []
			if r.state == "standing":
				r.home = roundf(clampf(r.pos, 0.0, SEATS - 1.0))
	_schedule_cues(hop + 1)
	_ev({"type": "depart", "hop": hop})


func _board(b: Dictionary) -> void:
	var door := -1.0 if int(b.get("door", 1)) < 0 else 1.0
	var start := -DOOR_X + 6.0 if door < 0 else DOOR_X
	var kind := str(b.kind)
	if kind == "rival":
		# new people wait by the door they came in (not in front of a seat): good at end seats
		var r := _add_rival(str(b.get("preset", "normal")), start, WAIT_DOOR if door > 0 else -1.0 - (WAIT_DOOR - 6.0))
		_ev({"type": "board", "id": r.id, "kind": "rival"})
		return
	var p := _person("priority")
	p.kind = kind
	p.pos = start
	p.arrived_t = INF
	var you := player()
	if you.state == "seated":
		p.target = float(you.seat)  # comes to you: will you give your seat?
	else:
		# you have no seat to give: somebody else will (the closest commuter who is not getting off soon)
		var best := -1
		var best_d := INF
		for q in people:
			if q.role != "sitter" or q.state != "seated":
				continue
			var lv := int(q.spec.get("leave", 0))
			if (lv != 0 and lv <= last_stop + 1) or int(q.spec.get("fake", 0)) > last_stop or q.spec.has("partner"):
				continue
			var d := absf(start - q.seat)
			if d < best_d:
				best_d = d
				best = q.id
		if best >= 0:
			p.giver = best
			p.target = float(people[best].seat)
		else:
			p.target = clampf(you.target + (-1.0 if you.target > 3.0 else 1.0), 0.0, SEATS - 1.0)
	_ev({"type": "board", "id": p.id, "kind": kind})


# ------------------------------------------------------------------ movement & seats

func _move(dt: float) -> void:
	for p in people:
		if p.state != "standing" and p.state != "exiting":
			continue
		var speed := WALK_DOORS if phase == "doors" else WALK
		if p.role == "player" and tired:
			speed *= TIRED_WALK
		if p.role == "priority":
			speed = WALK_PRIORITY
		elif p.state == "exiting":
			speed = WALK_EXIT
		if absf(p.pos - p.target) > 0.0:
			p.pos = move_toward(p.pos, p.target, speed * dt)
			if absf(p.pos - p.target) < 0.0001:
				p.pos = p.target
				p.arrived_t = t
				if p.state == "exiting":
					p.state = "gone"
					_ev({"type": "exit", "id": p.id})
				elif p.role == "priority" and p.giver >= 0 and not p.handled:
					_queue_at(t + GIVE_AFTER, {"what": "give", "id": p.id})


## Somebody (other than except_id) is already standing still in front of this seat.
func _standing_at(seat: int, except_id := -1) -> bool:
	for p in people:
		if p.id != except_id and p.state == "standing" and p.pos == p.target and absf(p.pos - seat) <= CLAIM_R:
			return true
	return false


func _targeted(seat: int, except_id: int) -> bool:
	for p in people:
		if p.id != except_id and p.state == "standing" and p.role != "player" and absf(p.target - seat) < 0.01:
			return true
	return false


func _rivals_think() -> void:
	for r in people:
		if r.state != "standing" or (r.role != "rival" and r.role != "priority"):
			continue
		if r.role == "priority":
			# slow; only takes a free seat right next to them
			for s in SEATS:
				if seat_occ[s] == -1 and absf(r.pos - s) <= 1.0 and not _standing_at(s, r.id):
					r.target = float(s)
			continue
		var changed := false
		var i := 0
		while i < r.pending.size():
			var pe: Array = r.pending[i]
			if pe[0] <= t:
				r.evidence[pe[1]] = float(r.evidence.get(pe[1], 0.0)) + float(pe[2])
				r.pending.remove_at(i)
				changed = true
			else:
				i += 1
		# a seat that is free right now beats any guess
		var best := -1
		var best_d := INF
		for s in SEATS:
			if seat_occ[s] == -1 and not _standing_at(s, r.id) and not _targeted(s, r.id):
				var d := absf(r.pos - s)
				if d <= r.greed + 1.0 and d < best_d:
					best = s
					best_d = d
		if best >= 0:
			_retarget(r, best)
			continue
		if not changed:
			continue
		var best_v := 0.5
		best = -1
		for s in r.evidence:
			var v: float = r.evidence[s]
			if v < best_v or absf(float(s) - r.home) > r.greed:
				continue
			if seat_occ[s] >= 0 and people[seat_occ[s]].role != "sitter":
				continue
			if _standing_at(s, r.id) or _targeted(s, r.id):
				continue
			best_v = v
			best = s
		if best >= 0:
			_retarget(r, best)


func _retarget(r: Dictionary, s: int) -> void:
	if absf(r.target - s) < 0.01:
		return
	r.target = float(s)
	r.arrived_t = INF
	_ev({"type": "rival_move", "id": r.id, "seat": s})


func _claims() -> void:
	for s in SEATS:
		if seat_occ[s] != -1:
			continue
		var winner: Dictionary = {}
		for p in people:
			if p.state != "standing" or absf(p.pos - s) > CLAIM_R or absf(p.target - s) > 0.01:
				continue
			if winner.is_empty():
				winner = p
			elif p.role == "priority" and winner.role != "priority":
				winner = p
			elif (p.role == "priority") == (winner.role == "priority"):
				if p.arrived_t < winner.arrived_t or (p.arrived_t == winner.arrived_t and p.role == "player"):
					winner = p
		if winner.is_empty():
			continue
		seat_occ[s] = winner.id
		winner.seat = s
		winner.state = "seated"
		winner.pos = float(s)
		winner.target = winner.pos
		winner.handled = true
		winner.pending = []
		_ev({"type": "claimed", "seat": s, "id": winner.id, "role": winner.role})
		var you := player()
		if winner.role == "player":
			var stop := last_stop if last_stop > 0 else 1
			if first_seat_stop < 0:
				first_seat_stop = stop
			seated_stop = stop
			_ev({"type": "sat", "seat": s, "stop": stop})
		elif you.state == "standing" and (absf(you.pos - s) <= 1.6 or absf(you.target - s) < 0.01):
			lost += 1
			_ev({"type": "lost", "seat": s, "role": winner.role})


func _offer_rules(dt: float) -> void:
	var you := player()
	if you.state != "seated":
		offer_t = -1.0
		offer_id = -1
		return
	if offer_id >= 0:
		offer_t -= dt
		if offer_t <= 0.0:
			people[offer_id].handled = true
			violations += 1
			_ev({"type": "offer_expired", "id": offer_id})
			offer_t = -1.0
			offer_id = -1
		return
	for p in people:
		if p.role == "priority" and p.state == "standing" and not p.handled and absf(p.pos - you.seat) <= NEAR:
			offer_id = p.id
			offer_t = OFFER_WINDOW
			_ev({"type": "priority_near", "id": p.id, "kind": p.kind})
			return


func _check_early_finish() -> void:
	## Seated and nobody will need your seat any more: the rest of the ride is a nap.
	var ok := is_seated() and offer_id < 0
	if ok:
		for p in people:
			if p.role == "priority" and p.state == "standing" and not p.handled:
				ok = false
		for b in variant.get("board", []):
			if str(b.kind) != "rival" and int(b.stop) > last_stop:
				ok = false
		for q in _queue:
			if q.what == "board" and str(q.b.kind) != "rival":
				ok = false
	if not ok:
		_finish_at = -1.0
		return
	if _finish_at < 0.0:
		_finish_at = t + FINISH_HOLD
	elif t >= _finish_at:
		_finish("seated")


func _finish(how: String) -> void:
	if finished:
		return
	finished = true
	result = how
	phase = "done"
	_ev({"type": "finish", "how": how})
