class_name NorikaeTimetable
extends RefCounted
## Morning timetables of Norikae Dash!, built from patterns (first train, interval, kind) instead of
## typed by hand, plus the day's trouble (delays, suspensions) once it is known.
##
## A run (one train) = {id, line, kind, stops: [{st, arr, dep}], delay}. Times are minutes after
## midnight (8:05 = 485). Run ids are stable between builds, so a train keeps its id when a delay is
## announced.

const FIRST := 440  # 7:20
const LAST := 600  # 10:00

## wait = {station: minutes} extra stop for Locals (to be overtaken), wait_every: only every n-th Local.
const SERVICES := {
	"G": [
		{"kind": "local", "first": 444, "every": 6, "wait": {"sangenjaya": 2}, "wait_every": 2},
		{"kind": "express", "first": 447, "every": 12},
		{"kind": "semi", "first": 453, "every": 12},
	],
	"R": [
		{"kind": "local", "first": 440, "every": 5},
		{"kind": "express", "first": 442, "every": 10},
	],
	"B": [
		{"kind": "local", "first": 440, "every": 4},
		{"kind": "rapid", "first": 442, "every": 8},
	],
	"H": [
		{"kind": "local", "first": 440, "every": 6},
		{"kind": "express", "first": 443, "every": 6},
	],
	"Y": [
		{"kind": "local", "first": 440, "every": 3},
	],
}


## All runs of the active lines, with the events in `events` applied (delay / suspend).
static func build(active: Array, events: Array) -> Array:
	var runs: Array = []
	var id := 0
	for line in ["G", "R", "B", "H", "Y"]:
		for sv in SERVICES[line]:
			var n := 0
			var t0: int = sv.first
			while t0 <= LAST:
				var r := _run(line, sv, t0, n)
				r.id = id
				id += 1
				if line in active:
					runs.append(r)
				t0 += int(sv.every)
				n += 1
	for e in events:
		match str(e.type):
			"delay":
				for r in runs:
					_delay(r, e)
			"suspend":
				for r in runs:
					_suspend(r, e)
	return runs


static func _run(line: String, sv: Dictionary, t0: int, n: int) -> Dictionary:
	var kind: String = sv.kind
	var stops: Array = NorikaeNetwork.stops_of(line, kind)
	var out: Array = []
	var t := t0
	var wait: Dictionary = sv.get("wait", {})
	var waits := n % int(sv.get("wait_every", 1)) == 0
	for i in stops.size():
		var st: String = stops[i]
		if i > 0:
			t += NorikaeNetwork.travel(line, kind, stops[i - 1], st)
		var arr := t
		if waits and wait.has(st) and i > 0 and i < stops.size() - 1:
			t += int(wait[st])
		out.append({"st": st, "arr": arr, "dep": t})
	return {"id": -1, "line": line, "kind": kind, "stops": out, "delay": 0, "cut": false}


## Signal check at `at`: trains leaving `at` between from..to wait there `min` minutes.
static func _delay(r: Dictionary, e: Dictionary) -> void:
	if r.line != e.line:
		return
	var i := stop_index(r, str(e.at))
	if i < 0 or r.stops[i].dep < int(e.from) or r.stops[i].dep > int(e.to):
		return
	r.stops[i].dep += int(e.min)
	for k in range(i + 1, r.stops.size()):
		r.stops[k].arr += int(e.min)
		r.stops[k].dep += int(e.min)
	r.delay += int(e.min)


## Service stopped after `at` (運転見合わせ): trains reaching `at` between from..to end there.
static func _suspend(r: Dictionary, e: Dictionary) -> void:
	if r.line != e.line:
		return
	var i := stop_index(r, str(e.at))
	if i < 0 or i == r.stops.size() - 1 or r.stops[i].arr < int(e.from) or r.stops[i].arr > int(e.to):
		return
	r.stops.resize(i + 1)
	r.cut = true


static func stop_index(r: Dictionary, st: String) -> int:
	for i in r.stops.size():
		if r.stops[i].st == st:
			return i
	return -1


static func index_by_id(runs: Array) -> Dictionary:
	var d := {}
	for r in runs:
		d[r.id] = r
	return d
