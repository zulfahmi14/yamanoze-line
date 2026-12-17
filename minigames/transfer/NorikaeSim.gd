class_name NorikaeSim
extends RefCounted
## The rules of one morning of Norikae Dash! (no graphics, so tests and bots can play it).
##
## You are either on a platform planning (state "plan"), walking to / waiting for the train you chose
## ("wait"), riding it ("ride"), or done. The clock is in minutes after midnight. It stands still while
## you plan (unless the level says the clock keeps running), and the real seconds per minute below
## make waiting and riding quick to watch.
##
## Your plan = legs [{line, from, to}] drawn on the map + the train chosen for the first leg (sel_run).
## Later legs use the first train that fits, until you get there and choose again.
##
## Input:  set_plan(), extend_to(station), undo(), choose_run(id), choose_car(n), go(), cancel(),
##         use_hint()        Output: `events` (see _ev calls)

const REAL_WAIT := 0.45  # real seconds per game minute while walking / waiting
const REAL_RIDE := 0.9  # ... while riding
const REAL_PLAN := 6.0  # ... while planning, on mornings where the clock keeps running
const RUSH := 0.6  # running for it: walking takes this much of the time (駆け込み)
const CERT_MIN := 5  # a train this many minutes late gives you a delay certificate (遅延証明書)
const SMART_SLACK := 1.0  # minutes over the best possible arrival that still count as "smart"

var level: NorikaeLevel
var variant: Dictionary
var variant_index := 0
var relaxed := false  # Settings: the clock always stops while you plan

var t := 0.0
var state := "plan"  # plan | wait | ride | done
var station := ""
var came_line := ""  # the line you arrived by ("" = you just left home)
var arrived_t := 0.0
var ride_car := NorikaeNetwork.MID_CAR  # the car you rode last
var car := NorikaeNetwork.MID_CAR  # the car you will board
var legs: Array = []
var sel_run := -1
var rush := false  # the chosen train is only catchable by running
var run_id := -1  # the train you are on
var run_i := 0  # index of its last stop you passed

var events: Array = []
var finished := false
var result := ""  # ontime | certificate | late
var office_t := 0.0
var par := INF  # best possible arrival (the route finder playing perfectly)
var kakekomi := 0  # trains you ran for
var hints := 0
var transfers := 0
var walked := 0.0
var max_delay := 0  # the most delayed train you rode
var history: Array = []  # [{line, kind, from, to}] what you rode

var _known: Array = []  # indices of variant events that were announced
var _public: Array = []  # runs as the timetable shows them now (known events applied)
var _public_by_id := {}
var _actual: Array = []  # runs as they will really run
var _actual_by_id := {}
var _carry: Array = []
var _stepping := false


func _init(p_level: NorikaeLevel, p_variant := 0, with_par := true) -> void:
	level = p_level
	variant_index = clampi(p_variant, 0, level.variants.size() - 1)
	variant = level.variants[variant_index]
	t = float(variant.start)
	station = level.home
	arrived_t = t
	_actual = NorikaeTimetable.build(level.lines, variant.events)
	_actual_by_id = NorikaeTimetable.index_by_id(_actual)
	_announce(false)
	_rebuild_public()
	if with_par:
		par = compute_par(level, variant_index)


## The best arrival a perfect commuter gets (reacting to each announcement, never running).
static func compute_par(p_level: NorikaeLevel, vi: int) -> float:
	var s := NorikaeSim.new(p_level, vi, false)
	var bot := NorikaeBot.new("planner")
	var guard := 0
	while not s.finished and guard < 20000:
		bot.act(s, 0.1)
		s.step(0.1)
		guard += 1
	return s.office_t if s.finished else INF


# ================================================================== queries

func public_runs() -> Array:
	return _public


func run(id: int) -> Dictionary:
	return _public_by_id.get(id, {})


func actual_run(id: int) -> Dictionary:
	return _actual_by_id.get(id, {})


func known_events() -> Array:
	var out := []
	for i in _known:
		out.append(variant.events[i])
	return out


func full_events() -> Array:
	return variant.events.filter(func(e): return e.type == "full")


func is_full(r: Dictionary, st: String) -> bool:
	return NorikaeSolver.is_full(r, st, variant.events)


## Minutes of walking before you can board a train of `line` here.
func walk_to(line: String, p_car := -1) -> float:
	return NorikaeNetwork.walk(station, came_line, line, ride_car if p_car < 0 else p_car)


## Departure rows for the board: the next trains of the first leg's line (or every line here).
## Each row: {run, dep, kind, dest, ok, why: "" | pass | full | rush | gone, delay}
func board_rows(n := 4) -> Array:
	var lines: Array = [legs[0].line] if not legs.is_empty() else NorikaeNetwork.lines_at(station, level.lines)
	var rows: Array = []
	var now := t if state == "plan" else arrived_t
	for r in _public:
		if not r.line in lines:
			continue
		var i := NorikaeTimetable.stop_index(r, station)
		if i < 0 or i == r.stops.size() - 1:
			continue
		var dep: float = r.stops[i].dep
		var walk := walk_to(r.line)
		if dep < now - 0.001 or dep < arrived_t + walk * RUSH - 0.001:
			continue
		var row := {"run": r.id, "dep": dep, "kind": r.kind, "line": r.line, "dest": r.stops[-1].st,
			"ok": true, "why": "", "delay": r.delay, "cut": r.cut}
		if not legs.is_empty():
			var j := NorikaeTimetable.stop_index(r, legs[0].to)
			if j <= i:
				row.ok = false
				row.why = "pass"
		if row.ok and is_full(r, station):
			row.ok = false
			row.why = "full"
		if row.ok and dep < arrived_t + walk - 0.001:
			row.why = "rush"
		rows.append(row)
	rows.sort_custom(func(a, b): return a.dep < b.dep or (a.dep == b.dep and a.run < b.run))
	return rows.slice(0, n)


## The earliest train for leg 0 you can catch walking (or -1).
func first_run_for(leg: Dictionary, from_st: String, ready: float) -> Dictionary:
	var best := {}
	for r in _public:
		if r.line != leg.line:
			continue
		var i := NorikaeTimetable.stop_index(r, from_st)
		var j := NorikaeTimetable.stop_index(r, leg.to)
		if i < 0 or j <= i or r.stops[i].dep < ready - 0.001 or is_full(r, from_st):
			continue
		if best.is_empty() or r.stops[j].arr < best.stops[NorikaeTimetable.stop_index(best, leg.to)].arr:
			best = r
	return best


## Expected time at the office door with the current plan (INF = the plan does not get there).
func estimate() -> float:
	if legs.is_empty() or legs[-1].to != level.office:
		return INF
	var st := station
	var line := came_line
	var at := arrived_t if state != "ride" else t
	var car_used := ride_car
	var start_i := 0
	if state == "ride":
		var r := run(run_id)
		var j := NorikaeTimetable.stop_index(r, legs[0].to)
		if j < 0:
			return INF
		at = r.stops[j].arr
		st = legs[0].to
		line = r.line
		car_used = car
		start_i = 1
	for k in range(start_i, legs.size()):
		var leg: Dictionary = legs[k]
		var ready := at + NorikaeNetwork.walk(st, line, leg.line, car_used)
		var r: Dictionary = {}
		if k == 0 and sel_run >= 0:
			r = run(sel_run)
			var i0 := NorikaeTimetable.stop_index(r, st)
			if i0 < 0 or NorikaeTimetable.stop_index(r, leg.to) <= i0:
				r = {}
		else:
			r = first_run_for(leg, st, maxf(ready, t))
		if r.is_empty():
			return INF
		at = r.stops[NorikaeTimetable.stop_index(r, leg.to)].arr
		st = leg.to
		line = leg.line
		car_used = car
	return at + level.office_walk


## The route finder from where you are now (known events only).
func best_route() -> Dictionary:
	var start := {"station": station, "came_line": came_line, "t": maxf(arrived_t, t if state == "plan" else arrived_t),
		"car": ride_car, "on_run": null}
	if state == "ride":
		start = {"station": station, "came_line": "", "t": t, "car": car, "on_run": run(run_id), "run_i": run_i}
	elif state == "plan" and came_line != "":
		start.t = arrived_t
	start["cars"] = level.cars
	var res := NorikaeSolver.solve(_public, variant.events, level.office, level.office_walk, start)
	if state == "plan" and not res.legs.is_empty():
		# departures before `t` are gone (the clock may have run while you planned)
		var r := run(int(res.legs[0].run))
		var i := NorikaeTimetable.stop_index(r, station)
		if i >= 0 and r.stops[i].dep < t - 0.001:
			start.t = t
			start.came_line = came_line
			res = NorikaeSolver.solve(_public, variant.events, level.office, level.office_walk, start)
	return res


func minutes_left() -> float:
	return level.deadline - t


func manners_ok() -> bool:
	return kakekomi == 0


func smart_ok() -> bool:
	return result == "ontime" and hints == 0 and office_t <= par + SMART_SLACK + 0.001


func stars() -> int:
	if result == "late" or result == "":
		return 0
	return 1 + int(smart_ok()) + int(manners_ok())


# ================================================================== planning input

func set_plan(new_legs: Array, run_choice := -1) -> void:
	legs = []
	for l in new_legs:
		legs.append({"line": l.line, "from": l.from, "to": l.to})
	sel_run = run_choice
	_auto_select()


## Draw the route one station further (tap / drag on the map). Returns true if the plan changed.
func extend_to(st: String) -> bool:
	if state == "ride" or st == "":
		return false
	var end := station if legs.is_empty() else str(legs[-1].to)
	if st == end:
		return false
	# going back along the drawn route: shorten it
	for k in range(legs.size() - 1, -1, -1):
		var leg: Dictionary = legs[k]
		if leg.from == st:
			legs.resize(k)
			_auto_select()
			return true
		if NorikaeNetwork.forward(leg.line, leg.from, st) and NorikaeNetwork.forward(leg.line, st, leg.to):
			leg.to = st
			legs.resize(k + 1)
			_auto_select()
			return true
	# further on the same line
	if not legs.is_empty() and NorikaeNetwork.forward(legs[-1].line, end, st):
		legs[-1].to = st
		_auto_select()
		return true
	# change to another line here
	var current_line := "" if legs.is_empty() else str(legs[-1].line)
	for line in level.lines:
		if line == current_line:
			continue
		if NorikaeNetwork.forward(line, end, st):
			if not legs.is_empty() and NorikaeNetwork.transfer(end, current_line, line).is_empty():
				continue
			legs.append({"line": line, "from": end, "to": st})
			_auto_select()
			return true
	return false


func undo() -> void:
	if state == "plan" and not legs.is_empty():
		legs.pop_back()
		_auto_select()


func choose_run(id: int) -> bool:
	if state != "plan":
		return false
	for row in board_rows(8):
		if row.run == id and row.ok:
			sel_run = id
			rush = row.why == "rush"
			if legs.is_empty():
				# picking a train first: plan one leg to its next stop
				var r := run(id)
				var i := NorikaeTimetable.stop_index(r, station)
				legs = [{"line": r.line, "from": station, "to": r.stops[i + 1].st}]
			_ev({"type": "choose", "run": id, "rush": rush})
			return true
	return false


func choose_car(n: int) -> void:
	car = clampi(n, 1, NorikaeNetwork.CARS)


func can_go() -> bool:
	return state == "plan" and not legs.is_empty() and sel_run >= 0 and not run(sel_run).is_empty()


func go() -> bool:
	if not can_go():
		return false
	state = "wait"
	_ev({"type": "go", "run": sel_run, "walk": walk_to(legs[0].line) * (RUSH if rush else 1.0)})
	return true


## Back to planning (while walking / waiting on the platform).
func cancel() -> void:
	if state == "wait":
		state = "plan"
		_auto_select()


## 💡: the route finder's plan becomes yours (and the smart star is gone).
func use_hint() -> bool:
	if finished:
		return false
	var res := best_route()
	if res.legs.is_empty():
		return false
	hints += 1
	if state == "ride":
		legs = []
		for l in res.legs:
			legs.append({"line": l.line, "from": l.from, "to": l.to})
		_ev({"type": "hint"})
		return true
	set_plan(res.legs, int(res.legs[0].run))
	rush = false
	_ev({"type": "hint"})
	return true


## While riding: change where you get off (the planner reacts to delays like this).
func replan_ride(new_legs: Array) -> void:
	if state != "ride" or new_legs.is_empty():
		return
	legs = []
	for l in new_legs:
		legs.append({"line": l.line, "from": l.from, "to": l.to})


func _auto_select() -> void:
	rush = false
	sel_run = -1
	if legs.is_empty():
		return
	var r := first_run_for(legs[0], station, maxf(t, arrived_t + walk_to(legs[0].line)))
	if not r.is_empty():
		sel_run = r.id


# ================================================================== simulation

func step(dt: float) -> void:
	events.clear()
	events.append_array(_carry)
	_carry.clear()
	if finished:
		return
	var rate := 0.0
	match state:
		"plan":
			rate = 1.0 / REAL_PLAN if level.clock_running and not relaxed else 0.0
		"wait":
			rate = 1.0 / REAL_WAIT
		"ride":
			rate = 1.0 / REAL_RIDE
	var minutes := dt * rate
	_stepping = true
	while minutes > 0.0 and not finished:
		var h := minf(minutes, 0.05)
		minutes -= h
		_advance(h)
	_stepping = false


## Skip the waiting (bots / tests): run until something needs you.
func fast_forward(max_minutes := 120.0) -> void:
	var end := t + max_minutes
	while not finished and state != "plan" and t < end:
		_advance(0.05)


func _advance(h: float) -> void:
	t += h
	_announce(true)
	match state:
		"plan":
			if sel_run >= 0:
				var r := run(sel_run)
				var i := NorikaeTimetable.stop_index(r, station)
				if i < 0 or r.stops[i].dep < t - 0.001:
					_ev({"type": "left", "run": sel_run})
					_auto_select()
		"wait":
			_wait()
		"ride":
			_ride()


func _wait() -> void:
	var r := actual_run(sel_run)
	var i := NorikaeTimetable.stop_index(r, station)
	if i < 0 or i == r.stops.size() - 1:
		_ev({"type": "cancelled", "run": sel_run})
		state = "plan"
		_auto_select()
		return
	if t < r.stops[i].dep:
		return
	var walk := walk_to(r.line) * (RUSH if rush else 1.0)
	if arrived_t + walk > r.stops[i].dep + 0.001 or is_full(r, station):
		_ev({"type": "missed", "run": sel_run})
		state = "plan"
		_auto_select()
		return
	# all aboard
	if came_line != "" and came_line != r.line:
		transfers += 1
	walked += walk
	if rush:
		kakekomi += 1
	state = "ride"
	run_id = r.id
	run_i = i
	t = maxf(t, r.stops[i].dep)
	ride_car = car
	history.append({"line": r.line, "kind": r.kind, "from": station, "to": legs[0].to, "run": r.id})
	_ev({"type": "board", "run": r.id, "rush": rush, "line": r.line, "kind": r.kind})
	rush = false


func _ride() -> void:
	var r := actual_run(run_id)
	if run_i + 1 >= r.stops.size():
		_alight(r, true)
		return
	var nxt: Dictionary = r.stops[run_i + 1]
	if t < nxt.arr:
		return
	run_i += 1
	station = nxt.st
	_ev({"type": "stop", "st": station, "run": run_id})
	max_delay = maxi(max_delay, int(r.delay))
	var last: bool = run_i == r.stops.size() - 1
	if legs.is_empty() or station == legs[0].to or station == level.office or last:
		_alight(r, last and not legs.is_empty() and station != legs[0].to and station != level.office)


func _alight(r: Dictionary, forced: bool) -> void:
	came_line = r.line
	ride_car = car  # the car you were in (you may have moved along the train while riding)
	arrived_t = r.stops[run_i].arr
	station = r.stops[run_i].st
	state = "plan"
	run_id = -1
	if not legs.is_empty() and legs[0].to == station:
		legs.pop_front()
		if not history.is_empty():
			history[-1].to = station
	elif forced:
		legs = []
		if not history.is_empty():
			history[-1].to = station
		_ev({"type": "terminated", "st": station})
	_ev({"type": "alight", "st": station})
	if station == level.office:
		_finish()
		return
	_auto_select()


func _finish() -> void:
	office_t = arrived_t + level.office_walk
	t = office_t
	finished = true
	state = "done"
	if office_t <= level.deadline + 0.001:
		result = "ontime"
	elif max_delay >= CERT_MIN:
		result = "certificate"
	else:
		result = "late"
	_ev({"type": "finish", "result": result})


func _announce(emit: bool) -> void:
	var changed := false
	for i in variant.events.size():
		var e: Dictionary = variant.events[i]
		if e.type == "full" or i in _known:
			continue
		if float(e.get("announce", 0)) <= t + 0.001:
			_known.append(i)
			changed = true
			if emit:
				_ev({"type": "announce", "event": e})
	if changed:
		_rebuild_public()
		if emit and state == "plan":
			var keep := sel_run
			_auto_select()
			if keep >= 0 and not run(keep).is_empty():
				sel_run = keep


func _rebuild_public() -> void:
	_public = NorikaeTimetable.build(level.lines, known_events())
	_public_by_id = NorikaeTimetable.index_by_id(_public)


func _ev(e: Dictionary) -> void:
	e["t"] = t
	# input calls between two steps: keep their events for the next step's `events`
	(events if _stepping else _carry).append(e)
