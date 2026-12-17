class_name NorikaeMap
extends Control
## The route map (路線図) of Norikae Dash!: the active lines, stations, trains moving on them,
## your drawn route and where you are. Tap or drag from station to station to draw the route.

signal station_picked(st: String)

const PICK_RADIUS := 52.0  # px: a tap this close to a station picks it
const DRAG_RADIUS := 36.0  # px: while dragging, a little tighter
const LANE := 8.0  # px between two lines sharing a track
const LINE_W := 9.0
## Where a station's name goes when the default (outside of the map's middle) would collide:
## r / l = right / left, t / b = above / below, tl = above-left.
const LABEL_SIDE := {"mizonokuchi": "l", "futako": "l", "kaminoge": "b", "jiyugaoka": "tl", "hatanodai": "b",
	"togoshi": "t", "oimachi": "r", "denenchofu": "l", "kosugi": "r", "saginuma": "r"}

var sim: NorikaeSim
var level: NorikaeLevel
var you_color := Color("2f3b52")
var tie_color := Color("d94a4a")
var interactive := true

var _scale := 40.0
var _origin := Vector2.ZERO
var _min := Vector2.ZERO
var _stations: Array = []  # active station ids
var _shared := {}  # "a|b" -> [lines on that track]
var _dragging := false
var _last_pick := ""
var _time := 0.0


func setup(p_sim: NorikaeSim) -> void:
	sim = p_sim
	level = sim.level
	_stations = []
	_shared = {}
	for line in level.lines:
		var sts: Array = NorikaeNetwork.LINES[line].stations
		for i in sts.size():
			if not sts[i] in _stations:
				_stations.append(sts[i])
			if i + 1 < sts.size():
				var key := _seg_key(sts[i], sts[i + 1])
				if not _shared.has(key):
					_shared[key] = []
				_shared[key].append(line)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit)
	_fit()


func _seg_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func _fit() -> void:
	if _stations.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for st in _stations:
		var p: Vector2 = NorikaeNetwork.STATIONS[st].pos
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	# leave room for the station names beside the dots
	var pad := Vector2(110, 54)
	var span := (hi - lo).max(Vector2(1.0, 1.0))
	_scale = minf((size.x - pad.x * 2.0) / span.x, (size.y - pad.y * 2.0) / span.y)
	_scale = clampf(_scale, 12.0, 120.0)
	_min = lo
	_origin = (size - span * _scale) * 0.5


func to_screen(st: String) -> Vector2:
	return _origin + (NorikaeNetwork.STATIONS[st].pos - _min) * _scale


## Where a line's track between a and b is drawn (lines sharing a track sit side by side).
func _lane_offset(line: String, a: String, b: String) -> Vector2:
	var lines: Array = _shared.get(_seg_key(a, b), [line])
	if lines.size() < 2:
		return Vector2.ZERO
	var d := (to_screen(b) - to_screen(a)).normalized()
	var n := Vector2(-d.y, d.x)
	if a > b:
		n = -n  # same side whichever way the line runs
	return n * (float(lines.find(line)) - (lines.size() - 1) * 0.5) * LANE


func nearest_station(p: Vector2, radius: float) -> String:
	var best := ""
	var best_d := radius
	for st in _stations:
		var d := to_screen(st).distance_to(p)
		if d < best_d:
			best_d = d
			best = st
	return best


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


# ================================================================== input

func _gui_input(event: InputEvent) -> void:
	if not interactive:
		_dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_last_pick = ""
			_pick(event.position, PICK_RADIUS)
		else:
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_pick(event.position, DRAG_RADIUS)
		accept_event()


func _pick(p: Vector2, radius: float) -> void:
	var st := nearest_station(p, radius)
	if st != "" and st != _last_pick:
		_last_pick = st
		station_picked.emit(st)


# ================================================================== drawing

func _draw() -> void:
	if sim == null:
		return
	var paper := UI.box(Color("fbfaf6"), 26, 3, Color("d5dbe0"))
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	# lines
	for line in level.lines:
		var L: Dictionary = NorikaeNetwork.LINES[line]
		var sts: Array = L.stations
		for i in sts.size() - 1:
			var off := _lane_offset(line, sts[i], sts[i + 1])
			draw_line(to_screen(sts[i]) + off, to_screen(sts[i + 1]) + off, L.color, LINE_W, true)
	_draw_route()
	_draw_candidates()
	_draw_events()
	_draw_trains()
	_draw_stations()
	_draw_you()


## The drawn plan: a white casing with the line colour inside, the stations it rides through.
func _draw_route() -> void:
	for pass_i in 2:
		for leg in sim.legs:
			var sts: Array = NorikaeNetwork.LINES[leg.line].stations
			var i0 := sts.find(leg.from)
			var i1 := sts.find(leg.to)
			var col: Color = NorikaeNetwork.LINES[leg.line].color
			for i in range(i0, i1):
				var off := _lane_offset(leg.line, sts[i], sts[i + 1])
				var a := to_screen(sts[i]) + off
				var b := to_screen(sts[i + 1]) + off
				if pass_i == 0:
					draw_line(a, b, UI.INK, LINE_W + 14.0, true)
					draw_circle(a, (LINE_W + 14.0) * 0.5, UI.INK)
					draw_circle(b, (LINE_W + 14.0) * 0.5, UI.INK)
				else:
					draw_line(a, b, Color.WHITE, LINE_W + 7.0, true)
					draw_line(a, b, col, LINE_W, true)
	# changes: a ring where you switch lines
	for k in range(1, sim.legs.size()):
		var p := to_screen(sim.legs[k].from)
		draw_arc(p, 20.0, 0, TAU, 32, UI.YELLOW.darkened(0.1), 6.0, true)


## Where the route can go next from its end (soft pulsing rings).
func _draw_candidates() -> void:
	if not interactive or sim.state != "plan":
		return
	var end := sim.station if sim.legs.is_empty() else str(sim.legs[-1].to)
	if end == level.office:
		return
	var cur := "" if sim.legs.is_empty() else str(sim.legs[-1].line)
	var a := 0.35 + 0.25 * sin(_time * 4.0)
	for line in NorikaeNetwork.lines_at(end, level.lines):
		if line != cur and cur != "" and NorikaeNetwork.transfer(end, cur, line).is_empty():
			continue
		var sts: Array = NorikaeNetwork.LINES[line].stations
		var col: Color = NorikaeNetwork.LINES[line].color
		for i in range(sts.find(end) + 1, sts.size()):
			draw_arc(to_screen(sts[i]), 17.0, 0, TAU, 28, Color(col, a), 4.0, true)


## Announced trouble: a warning sign at the station (遅延 +N / 運転見合わせ).
func _draw_events() -> void:
	var font := UI.bold_font()
	for e in sim.known_events():
		if not e.has("at") or not e.at in _stations:
			continue
		var p := to_screen(e.at) + Vector2(-24, -28)
		var tri := PackedVector2Array([p + Vector2(0, -16), p + Vector2(15, 11), p + Vector2(-15, 11)])
		draw_colored_polygon(tri, UI.YELLOW)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), UI.INK, 3.0, true)
		draw_string(font, p + Vector2(-4, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.INK)
		var txt: String = "+%d" % int(e.min) if e.type == "delay" else "×"
		draw_string_outline(font, p + Vector2(-50, 8), txt, HORIZONTAL_ALIGNMENT_RIGHT, 32, 22, 6, Color.WHITE)
		draw_string(font, p + Vector2(-50, 8), txt, HORIZONTAL_ALIGNMENT_RIGHT, 32, 22, UI.RED)


func _train_pos(r: Dictionary, t: float) -> Variant:
	var stops: Array = r.stops
	if t < float(stops[0].dep) - 0.5 or t > float(stops[-1].arr):
		return null
	for i in stops.size() - 1:
		var a: Dictionary = stops[i]
		var b: Dictionary = stops[i + 1]
		if t <= float(a.dep):
			return _on_track(r.line, a.st, a.st, 0.0)
		if t < float(b.arr):
			var f := (t - float(a.dep)) / maxf(float(b.arr) - float(a.dep), 0.01)
			return _on_track(r.line, a.st, b.st, f)
	return _on_track(r.line, stops[-1].st, stops[-1].st, 0.0)


## A point between two stops of a line (the train follows the drawn track, not a straight cut).
func _on_track(line: String, a: String, b: String, f: float) -> Vector2:
	var sts: Array = NorikaeNetwork.LINES[line].stations
	var i0 := sts.find(a)
	var i1 := sts.find(b)
	if i0 == i1:
		var off := _lane_offset(line, sts[i0], sts[mini(i0 + 1, sts.size() - 1)]) if i0 + 1 < sts.size() else Vector2.ZERO
		return to_screen(a) + off
	var total := 0.0
	var lens: Array = []
	for i in range(i0, i1):
		var l := to_screen(sts[i]).distance_to(to_screen(sts[i + 1]))
		lens.append(l)
		total += l
	var want := total * f
	for k in lens.size():
		if want <= lens[k] or k == lens.size() - 1:
			var s0: String = sts[i0 + k]
			var s1: String = sts[i0 + k + 1]
			var off := _lane_offset(line, s0, s1)
			return to_screen(s0).lerp(to_screen(s1), clampf(want / maxf(lens[k], 0.01), 0.0, 1.0)) + off
		want -= lens[k]
	return to_screen(b)


func _draw_trains() -> void:
	var t := sim.t
	var mine := sim.run_id if sim.state == "ride" else sim.sel_run
	for r in sim.public_runs():
		var p = _train_pos(r, t)
		if p == null:
			continue
		var col: Color = NorikaeNetwork.LINES[r.line].color
		if r.id == mine:
			continue
		var w := 13.0 if r.kind == "local" else 16.0
		draw_rect(Rect2(p - Vector2(w, 7) * 0.5, Vector2(w, 7)), Color(col.darkened(0.35), 0.55))
	# your train (chosen or riding) on top, bigger
	if mine >= 0:
		var r := sim.run(mine)
		if not r.is_empty():
			var p = _train_pos(r, t)
			if p != null:
				var col: Color = NorikaeNetwork.LINES[r.line].color
				draw_rect(Rect2(p - Vector2(26, 14) * 0.5, Vector2(26, 14)), UI.INK)
				draw_rect(Rect2(p - Vector2(20, 9) * 0.5, Vector2(20, 9)), col.lightened(0.15))


func _draw_stations() -> void:
	var font := UI.bold_font()
	var lang := TranslationServer.get_locale().substr(0, 2)
	var mid := size.x * 0.5
	for st in _stations:
		var p := to_screen(st)
		var n := NorikaeNetwork.lines_at(st, level.lines).size()
		var on_route: bool = st == sim.station
		for leg in sim.legs:
			var sts: Array = NorikaeNetwork.LINES[leg.line].stations
			var i := sts.find(st)
			if i >= sts.find(leg.from) and i <= sts.find(leg.to):
				on_route = true
		if n > 1:
			draw_circle(p, 14.0, UI.INK)
			draw_circle(p, 10.5, Color.WHITE)
		else:
			draw_circle(p, 10.0, UI.INK)
			draw_circle(p, 6.5, Color.WHITE)
		# name: Japanese big, the other language small under it
		var left := p.x > mid
		var name_main := NorikaeNetwork.station_name(st, "ja")
		var name_sub := NorikaeNetwork.station_name(st, "en")
		if lang == "en":
			var tmp := name_main
			name_main = name_sub
			name_sub = tmp
		var fs := 22 if on_route or st == level.office or st == level.home else 18
		var w := 150.0
		var side: String = LABEL_SIDE.get(st, "l" if p.x > mid else "r")
		var at := p + Vector2(20.0, 3.0)
		var align := HORIZONTAL_ALIGNMENT_LEFT
		match side:
			"l":
				at = p + Vector2(-20.0 - w, 3.0)
				align = HORIZONTAL_ALIGNMENT_RIGHT
			"t":
				at = p + Vector2(-w * 0.5, -32.0)
				align = HORIZONTAL_ALIGNMENT_CENTER
			"b":
				at = p + Vector2(-w * 0.5, 34.0)
				align = HORIZONTAL_ALIGNMENT_CENTER
			"tl":
				at = p + Vector2(-14.0 - w, -22.0)
				align = HORIZONTAL_ALIGNMENT_RIGHT
		var col := UI.INK if on_route or st == level.office or st == level.home else UI.INK_SOFT
		draw_string_outline(font, at, name_main, align, w, fs, 7, Color("fbfaf6"))
		draw_string(font, at, name_main, align, w, fs, col)
		draw_string_outline(font, at + Vector2(0, 17), name_sub, align, w, 12, 5, Color("fbfaf6"))
		draw_string(font, at + Vector2(0, 17), name_sub, align, w, 12, UI.INK_SOFT)
	# home and office
	_draw_house(to_screen(level.home) + Vector2(0, 30))
	_draw_office(to_screen(level.office) + Vector2(0, -34))


func _draw_house(p: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -2), p + Vector2(0, -14), p + Vector2(12, -2)]), UI.RED)
	draw_rect(Rect2(p + Vector2(-9, -2), Vector2(18, 13)), Color("f6e7c8"))
	draw_rect(Rect2(p + Vector2(-3, 3), Vector2(6, 8)), Color("8a5a3a"))


func _draw_office(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-13, -16), Vector2(26, 30)), Color("5f6b76"))
	for yy in 3:
		for xx in 2:
			draw_rect(Rect2(p + Vector2(-9 + xx * 11, -12 + yy * 9), Vector2(7, 5)), Color("ffe08a"))
	draw_line(p + Vector2(13, -16), p + Vector2(13, -32), UI.INK, 3.0)
	draw_colored_polygon(PackedVector2Array([p + Vector2(13, -32), p + Vector2(27, -27), p + Vector2(13, -22)]), UI.RED)


## You: a little round face with your tie colour, on the platform or riding your train.
func _draw_you() -> void:
	var p := to_screen(sim.station)
	if sim.state == "ride":
		var pos = _train_pos(sim.run(sim.run_id), sim.t)
		if pos != null:
			p = pos
	p += Vector2(0, -4)
	var bob := sin(_time * 6.0) * 2.0 if sim.state == "wait" else 0.0
	p.y += bob - 22.0
	draw_circle(p + Vector2(0, 2), 15.0, Color(0, 0, 0, 0.2))
	draw_circle(p, 14.0, you_color)
	draw_circle(p + Vector2(0, -3), 8.0, Color("f6d7b8"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 6), p + Vector2(3, 6), p + Vector2(0, 13)]), tie_color)
	draw_arc(p, 14.0, 0, TAU, 28, Color.WHITE, 3.0, true)
