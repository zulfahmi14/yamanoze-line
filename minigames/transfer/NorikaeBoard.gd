class_name NorikaeBoard
extends Control
## The LED departure board (発車案内) of the station you are at. Tap a row to take that train.
## While riding it shows your train instead: kind, destination, next stop, where you get off.

signal run_picked(run_id: int)

const HEADER_H := 44.0
const ROWS := 4

var sim: NorikaeSim
var _rows: Array = []
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	if sim:
		_rows = sim.board_rows(ROWS) if sim.state in ["plan", "wait"] else []
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if sim == null or sim.state != "plan":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := int((event.position.y - HEADER_H) / _row_h())
		if event.position.y > HEADER_H and i >= 0 and i < _rows.size():
			run_picked.emit(int(_rows[i].run))
		accept_event()


func _row_h() -> float:
	return (size.y - HEADER_H - 8.0) / ROWS


static func kind_color(kind: String) -> Color:
	match kind:
		"express":
			return Color("ff5a4e")
		"semi":
			return Color("ffa630")
		"rapid":
			return Color("4fc3ff")
	return Color("5df29b")


func _tr_lang(key: String, lang: String) -> String:
	var tobj := TranslationServer.get_translation_object(lang)
	var text := String(tobj.get_message(key)) if tobj else ""
	return text if text != "" else tr(key)


func _draw() -> void:
	if sim == null:
		return
	draw_style_box(UI.box(UI.LED_BG, 18), Rect2(Vector2.ZERO, size))
	var font := UI.led_font()
	# alternate Japanese / English every few seconds, like a real board
	var lang := "ja" if int(_time / 3.0) % 2 == 0 else "en"
	var head := ""
	if sim.state == "ride":
		head = _tr_lang("NK_BOARD_RIDING", lang)
	else:
		head = _tr_lang("NK_BOARD_TITLE", lang) % NorikaeNetwork.station_name(sim.station, lang)
	draw_string(font, Vector2(18, 33), head, HORIZONTAL_ALIGNMENT_LEFT, size.x - 150, 26, UI.LED_ORANGE)
	draw_string(font, Vector2(size.x - 130, 33), NorikaeNetwork.clock(sim.t), HORIZONTAL_ALIGNMENT_RIGHT, 112, 26,
		Color("c9d1d9"))
	draw_line(Vector2(12, HEADER_H), Vector2(size.x - 12, HEADER_H), Color(1, 1, 1, 0.12), 2.0)
	if sim.state == "ride":
		_draw_ride(font, lang)
		return
	if _rows.is_empty():
		draw_string(font, Vector2(20, HEADER_H + _row_h()), _tr_lang("NK_BOARD_NONE", lang), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 40, 24, Color("8a8f98"))
		return
	var rh := _row_h()
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var y := HEADER_H + 4.0 + rh * i
		var base := y + rh * 0.5 + 9.0
		var picked := int(row.run) == sim.sel_run
		if picked:
			var sel := Color("1b5e3a") if sim.state == "plan" else Color("2a4a6a")
			draw_style_box(UI.box(sel, 10), Rect2(Vector2(8, y + 2), Vector2(size.x - 16, rh - 4)))
			draw_string(font, Vector2(14, base), "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.LED_GREEN)
		var dim := 1.0 if row.ok else 0.45
		var line: Dictionary = NorikaeNetwork.LINES[row.line]
		# line chip
		var chip := Vector2(54, y + rh * 0.5)
		draw_circle(chip, 15.0, Color(line.color, dim))
		draw_string(UI.bold_font(), chip + Vector2(-15, 7), line.letter, HORIZONTAL_ALIGNMENT_CENTER, 30, 20,
			Color(1, 1, 1, dim))
		# kind, time, destination
		var kcol := kind_color(row.kind)
		draw_string(font, Vector2(78, base), _tr_lang(NorikaeNetwork.KIND_KEYS[row.kind], lang),
			HORIZONTAL_ALIGNMENT_LEFT, 92, 24, Color(kcol, dim))
		draw_string(font, Vector2(172, base), NorikaeNetwork.clock(row.dep), HORIZONTAL_ALIGNMENT_LEFT, 80, 26,
			Color(UI.LED_ORANGE, dim))
		var dest := _tr_lang("NK_BOARD_DEST", lang) % NorikaeNetwork.station_name(row.dest, lang)
		draw_string(font, Vector2(258, base), dest, HORIZONTAL_ALIGNMENT_LEFT, size.x - 258 - 150, 22,
			Color(Color("e6e9ec"), dim))
		# tag on the right
		var tag := ""
		var tcol := Color("8a8f98")
		match str(row.why):
			"pass":
				tag = _tr_lang("NK_TAG_PASS", lang)
			"full":
				tag = _tr_lang("NK_TAG_FULL", lang)
				tcol = Color("ff5a4e")
			"rush":
				tag = _tr_lang("NK_TAG_RUSH", lang)
				tcol = UI.YELLOW
		if tag == "" and int(row.delay) > 0:
			tag = _tr_lang("NK_TAG_DELAY", lang) % int(row.delay)
			tcol = Color("ff5a4e")
		if tag == "" and row.cut:
			tag = _tr_lang("NK_TAG_CUT", lang)
			tcol = Color("ff5a4e")
		if tag != "":
			draw_string(font, Vector2(size.x - 150, base), tag, HORIZONTAL_ALIGNMENT_RIGHT, 136, 22, tcol)


func _draw_ride(font: Font, lang: String) -> void:
	var r := sim.run(sim.run_id)
	if r.is_empty():
		return
	var line: Dictionary = NorikaeNetwork.LINES[r.line]
	var rh := _row_h()
	var y := HEADER_H + rh * 0.5 + 12.0
	draw_circle(Vector2(36, y - 9), 15.0, line.color)
	draw_string(UI.bold_font(), Vector2(21, y - 2), line.letter, HORIZONTAL_ALIGNMENT_CENTER, 30, 20, Color.WHITE)
	draw_string(font, Vector2(62, y), _tr_lang(NorikaeNetwork.KIND_KEYS[r.kind], lang), HORIZONTAL_ALIGNMENT_LEFT, 100,
		26, kind_color(r.kind))
	draw_string(font, Vector2(160, y), _tr_lang("NK_BOARD_DEST", lang) % NorikaeNetwork.station_name(r.stops[-1].st, lang),
		HORIZONTAL_ALIGNMENT_LEFT, size.x - 180, 26, Color("e6e9ec"))
	if int(r.delay) > 0:
		draw_string(font, Vector2(size.x - 150, y), _tr_lang("NK_TAG_DELAY", lang) % int(r.delay),
			HORIZONTAL_ALIGNMENT_RIGHT, 136, 22, Color("ff5a4e"))
	var nxt := mini(sim.run_i + 1, r.stops.size() - 1)
	var s: Dictionary = r.stops[nxt]
	draw_string(font, Vector2(20, y + rh), _tr_lang("NK_BOARD_NEXT", lang) % [NorikaeNetwork.station_name(s.st, lang),
		NorikaeNetwork.clock(s.arr)], HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 26, UI.LED_ORANGE)
	var off := level_off()
	if off != "":
		var j := NorikaeTimetable.stop_index(r, off)
		var at := NorikaeNetwork.clock(r.stops[j].arr) if j >= 0 else "--:--"
		draw_string(font, Vector2(20, y + rh * 2.0), _tr_lang("NK_BOARD_OFF", lang) % [NorikaeNetwork.station_name(off, lang),
			at], HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 26, UI.LED_GREEN)
	var blink := int(_time * 2.0) % 2 == 0
	if blink:
		draw_string(font, Vector2(20, y + rh * 3.0 - 6), _tr_lang("NK_BOARD_TAP_OFF", lang), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 40, 20, Color("8a8f98"))


## Where you plan to get off this train.
func level_off() -> String:
	return str(sim.legs[0].to) if not sim.legs.is_empty() else ""
