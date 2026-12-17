class_name NorikaeSolver
extends RefCounted
## Fastest way to the office from where you are, with what is known now (Connection Scan Algorithm:
## every train hop sorted by departure time, scanned once). Used for the par time of the "smart" star,
## the 💡 hint, the computer players and the data tests.
## The network only runs inbound, so the search graph has no loops.
##
## start = {station, came_line, t (when you are there), car (the car you rode, 0 = best),
##          on_run: the run you are riding (or null), run_i: index of its last stop}
## Returns {arrive: office time (INF = impossible), legs: [{line, from, to, run}]}.

const EPS := 0.001


static func is_full(r: Dictionary, st: String, events: Array) -> bool:
	for e in events:
		if e.type == "full" and r.line == e.line and r.kind == e.kind and st == e.at:
			var i := NorikaeTimetable.stop_index(r, st)
			if i >= 0 and r.stops[i].dep >= int(e.from) and r.stops[i].dep <= int(e.to):
				return true
	return false


static func solve(runs: Array, events: Array, office: String, office_walk: float, start: Dictionary) -> Dictionary:
	var t0: float = start.t
	var on_run = start.get("on_run", null)
	var conns: Array = []
	for r in runs:
		var from_i := 0
		if on_run != null and r.id == on_run.id:
			from_i = int(start.get("run_i", 0))
		for i in range(from_i, r.stops.size() - 1):
			if r.stops[i].dep < t0 - EPS and not (on_run != null and r.id == on_run.id):
				continue
			conns.append([float(r.stops[i].dep), float(r.stops[i + 1].arr), i, r])
	conns.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	# labels[st][line] = {t, run, board, prev}  (how you got to station st, arriving by `line`)
	var labels := {}
	var trips := {}  # run id -> {board, prev}
	if on_run != null:
		# riding: the car you are in now counts for the first transfer
		trips[on_run.id] = {"board": on_run.stops[int(start.get("run_i", 0))].st, "prev": "@"}
	else:
		labels[start.station] = {str(start.came_line): {"t": t0, "run": null, "board": "", "prev": ""}}
	for c in conns:
		var r: Dictionary = c[3]
		var i: int = c[2]
		var a: String = r.stops[i].st
		if not trips.has(r.id):
			if not labels.has(a) or is_full(r, a, events):
				continue
			var best_prev := ""
			var best_t := INF
			for line in labels[a]:
				var lb: Dictionary = labels[a][line]
				# later transfers: the best car if you can choose it, else the middle of the train
				var car: int = int(start.get("car", NorikaeNetwork.MID_CAR)) if lb.run == null \
					else (0 if start.get("cars", true) else NorikaeNetwork.MID_CAR)
				var ready: float = lb.t + NorikaeNetwork.walk(a, line, r.line, car)
				if ready <= c[0] + EPS and lb.t < best_t:
					best_t = lb.t
					best_prev = line
			if best_t == INF:
				continue
			trips[r.id] = {"board": a, "prev": best_prev}
		var b: String = r.stops[i + 1].st
		if not labels.has(b):
			labels[b] = {}
		var cur = labels[b].get(r.line)
		if cur == null or c[1] < cur.t - EPS:
			labels[b][r.line] = {"t": c[1], "run": r, "board": trips[r.id].board, "prev": trips[r.id].prev}
	# best arrival at the office station
	var best_line := ""
	var best := INF
	if labels.has(office):
		for line in labels[office]:
			if labels[office][line].t < best:
				best = labels[office][line].t
				best_line = line
	if best == INF:
		return {"arrive": INF, "legs": []}
	var legs: Array = []
	var st := office
	var line := best_line
	var guard := 0
	while guard < 40:
		guard += 1
		var lb: Dictionary = labels[st][line]
		if lb.run == null:
			break
		legs.push_front({"line": line, "from": lb.board, "to": st, "run": lb.run.id})
		if lb.prev == "@":
			break
		st = lb.board
		line = lb.prev
	return {"arrive": best + office_walk, "legs": legs}
