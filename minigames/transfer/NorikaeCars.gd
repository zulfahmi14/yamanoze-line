class_name NorikaeCars
extends Control
## Choose your car (乗車位置): the 10 cars of the train, and stairs over the car that stops
## nearest the stairs to your next line. Tap a car (or ←/→) to stand at its doors.

signal car_picked(n: int)

var sim: NorikaeSim
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if sim == null or sim.finished:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		car_picked.emit(_car_at(event.position.x))
		accept_event()


func _car_w() -> float:
	return (size.x - 24.0) / NorikaeNetwork.CARS


func _car_at(x: float) -> int:
	return clampi(int((x - 12.0) / _car_w()) + 1, 1, NorikaeNetwork.CARS)


## The next change of lines: {st, car} or {} (no change ahead).
func next_transfer() -> Dictionary:
	if sim == null:
		return {}
	# planning or riding, legs[0] is the train you take now: the change is onto legs[1]
	var legs := sim.legs
	if legs.size() < 2:
		return {}
	var from_line := str(legs[0].line)
	var st := str(legs[1].from)
	var to_line := str(legs[1].line)
	var tr := NorikaeNetwork.transfer(st, from_line, to_line)
	if tr.is_empty():
		return {}
	return {"st": st, "car": int(tr.car), "walk": int(tr.walk), "line": to_line}


func _draw() -> void:
	if sim == null:
		return
	var font := UI.bold_font()
	var cw := _car_w()
	var nt := next_transfer()
	var top := 30.0
	var h := size.y - top - 6.0
	for i in NorikaeNetwork.CARS:
		var n := i + 1
		var r := Rect2(Vector2(12.0 + cw * i + 2.0, top), Vector2(cw - 4.0, h))
		var picked := n == sim.car
		var col := Color("e6e9ec") if not picked else UI.GREEN
		draw_style_box(UI.box(col, 8, 2, UI.INK if picked else Color("9aa3ab")), r)
		var stairs := not nt.is_empty() and n == int(nt.car)
		var nx := r.position.x - (r.size.x * 0.18 if stairs else 0.0)
		draw_string(font, Vector2(nx, r.position.y + h * 0.5 + 8), str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22,
			Color.WHITE if picked else UI.INK_SOFT)
		if stairs:
			_draw_stairs(Vector2(r.end.x - r.size.x * 0.3, r.end.y - 8.0), Color(NorikaeNetwork.LINES[nt.line].color))
	var label := tr("NK_CARS_HINT")
	if not nt.is_empty():
		label = tr("NK_CARS_STAIRS") % [NorikaeNetwork.station_name(nt.st), tr(NorikaeNetwork.LINES[nt.line].key), int(nt.car)]
	draw_string(font, Vector2(12, 20), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 19, UI.INK_SOFT)


func _draw_stairs(p: Vector2, col: Color) -> void:
	var a := 0.75 + 0.25 * sin(_time * 5.0)
	for k in 4:
		draw_rect(Rect2(p + Vector2(-12 + k * 6, -k * 6 - 6), Vector2(6, k * 6 + 6)), Color(col.darkened(0.15), a))
