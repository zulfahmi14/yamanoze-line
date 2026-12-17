class_name NorikaeBot
extends RefCounted
## Computer commuters for Norikae Dash! (tests, tuning, the par time and the smoke test).
## They only use what a player sees: the map, the departure board and the announcements.
##   planner : asks the route finder at every station and again after every announcement
##             (also while riding: gets off early to go around a delay). Never runs for a train.
##   greedy  : takes the route with the fewest stops on the map, and on each leg the train that
##             gets there first (waits for the Express). Does not react to announcements.
##   naive   : same route, but always the first train that stops where it wants to go.
##   idle    : never leaves the platform.

var kind := "planner"
var _route: Array = []


func _init(p_kind := "planner") -> void:
	kind = p_kind


func act(sim: NorikaeSim, _dt: float) -> void:
	if sim.finished or kind == "idle":
		return
	var announced := false
	for e in sim.events:
		if e.type == "announce":
			announced = true
	match sim.state:
		"plan":
			_plan(sim)
		"wait":
			if announced and kind == "planner":
				sim.cancel()
		"ride":
			if announced and kind == "planner":
				var res := sim.best_route()
				if not res.legs.is_empty():
					sim.replan_ride(res.legs)
					if sim.level.cars and res.legs.size() > 1:
						sim.choose_car(NorikaeNetwork.best_car(res.legs[0].to, res.legs[0].line, res.legs[1].line))


func _plan(sim: NorikaeSim) -> void:
	if kind == "planner":
		var res := sim.best_route()
		if res.legs.is_empty():
			return
		sim.set_plan(res.legs, int(res.legs[0].run))
		if sim.level.cars and res.legs.size() > 1:
			sim.choose_car(NorikaeNetwork.best_car(res.legs[0].to, res.legs[0].line, res.legs[1].line))
		sim.go()
		return
	if sim.legs.is_empty() or sim.legs[-1].to != sim.level.office:
		var legs := shortest_on_map(sim.level, sim.station, sim.came_line)
		if legs.is_empty():
			return
		sim.set_plan(legs)
	if kind == "greedy":
		var best := sim.first_run_for(sim.legs[0], sim.station, maxf(sim.t, sim.arrived_t + sim.walk_to(sim.legs[0].line)))
		if not best.is_empty():
			sim.sel_run = best.id
	else:
		var rows := sim.board_rows(8)
		for row in rows:
			if row.ok and row.why == "":
				sim.sel_run = row.run
				break
	sim.go()


## The route with the fewest stations on the map (a line change counts as 3 stations).
static func shortest_on_map(level: NorikaeLevel, from: String, came: String) -> Array:
	var best := {}
	var open: Array = [[0, from, came, []]]
	while not open.is_empty():
		open.sort_custom(func(a, b): return a[0] < b[0])
		var cur: Array = open.pop_front()
		var key := "%s|%s" % [cur[1], cur[2]]
		if best.has(key):
			continue
		best[key] = true
		if cur[1] == level.office:
			return cur[3]
		for line in level.lines:
			var sts: Array = NorikaeNetwork.LINES[line].stations
			var i := sts.find(cur[1])
			if i < 0 or i == sts.size() - 1:
				continue
			if cur[2] != "" and cur[2] != line and NorikaeNetwork.transfer(cur[1], cur[2], line).is_empty():
				continue
			var nxt: String = sts[i + 1]
			var legs: Array = cur[3].duplicate(true)
			var cost: int = cur[0] + 1
			if cur[2] == line and not legs.is_empty():
				legs[-1].to = nxt
			else:
				if cur[2] != "" and cur[2] != line:
					cost += 3
				legs.append({"line": line, "from": cur[1], "to": nxt})
			open.append([cost, nxt, line, legs])
	return []
