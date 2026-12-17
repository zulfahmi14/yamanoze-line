extends Node
## Norikae Dash! (のりかえダッシュ！) - get to the office before the bell.
## Draw your route on the map (tap or drag station to station), pick a train on the departure
## board, choose your car, then 出発. Delays come up on the way: change your plan in time.
## Layout: LED (clock, deadline, ETA) | map | departure board | cars | buttons

enum State { INTRO, PLAYING, ENDING, RESULT }

const GAME_ID := "transfer"
const LED_H := 0.085
const MAP_B := 0.585
const BOARD_B := 0.765
const CARS_B := 0.85
const THEME_BG := {"city": Color("eef1ec"), "river": Color("e4eef0"), "rain": Color("d5dbe2"), "rush": Color("f2e8da")}

var level_number := 1
var level: NorikaeLevel
var sim: NorikaeSim
var state := State.INTRO
var bot: NorikaeBot  # set by the smoke test to play automatically

var _hud_root: Control
var map: NorikaeMap
var board: NorikaeBoard
var cars: NorikaeCars
var route_label: Label
var clock_label: Label
var deadline_label: Label
var eta_label: Label
var hint_label: Label
var undo_button: Button
var hint_button: Button
var go_button: Button
var pop_layer: Control
var overlay: Control

var _paused := false
var _hint_time := 0.0
var _hints_shown := {}
var _amb := ""
var _last_minute := -1


func _ready() -> void:
	level_number = int(SceneRouter.params.get("level", 1))
	level = NorikaeLevels.get_level(level_number)
	var variant := int(SceneRouter.params.get("variant", randi() % level.variants.size()))
	sim = NorikaeSim.new(level, variant)
	sim.relaxed = bool(GameState.settings.get("norikae_relax", false))
	AudioManager.stop_music()
	_build_hud()
	_ambience("station")
	if level.theme == "rain":
		AudioManager.play_loop("rain", -16.0, "rain")
	_show_intro()


# ================================================================== HUD

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = get_tree().root.theme
	hud.add_child(root)
	_hud_root = root
	var bg := ColorRect.new()
	bg.color = THEME_BG.get(level.theme, UI.BG)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	# --- LED: clock | deadline + minutes left | ETA
	var led := ColorRect.new()
	led.color = UI.LED_BG
	led.anchor_right = 1.0
	led.anchor_bottom = LED_H
	led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(led)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -20
	row.offset_top = 6
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	led.add_child(row)
	clock_label = UI.led_label("", 62, UI.LED_ORANGE)
	clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock_label.custom_minimum_size.x = 170
	row.add_child(clock_label)
	deadline_label = UI.led_label("", 25, Color("e6e9ec"))
	deadline_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deadline_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deadline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deadline_label.clip_text = false
	row.add_child(deadline_label)
	eta_label = UI.led_label("", 23, UI.LED_GREEN)
	eta_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	eta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	eta_label.custom_minimum_size.x = 230
	eta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eta_label.clip_text = false
	row.add_child(eta_label)

	# --- map
	map = NorikaeMap.new()
	map.anchor_top = LED_H
	map.anchor_right = 1.0
	map.anchor_bottom = MAP_B
	map.offset_left = 14
	map.offset_right = -14
	map.offset_top = 12
	map.offset_bottom = -6
	var colors := GameState.avatar_colors()
	map.you_color = colors.shirt
	map.tie_color = colors.tie
	root.add_child(map)
	map.setup(sim)
	map.station_picked.connect(_on_station)

	hint_label = UI.label("", 28, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	hint_label.anchor_top = LED_H + 0.012
	hint_label.anchor_right = 1.0
	hint_label.anchor_bottom = LED_H + 0.12
	hint_label.offset_left = 30
	hint_label.offset_right = -30
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hint_label.add_theme_constant_override("outline_size", 10)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)

	# --- departure board
	board = NorikaeBoard.new()
	board.sim = sim
	board.anchor_top = MAP_B
	board.anchor_right = 1.0
	board.anchor_bottom = BOARD_B
	board.offset_left = 14
	board.offset_right = -14
	board.offset_top = 4
	board.offset_bottom = -4
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(board)
	board.run_picked.connect(_on_run)

	# --- cars (from level 3) or the plan in words
	if level.cars:
		cars = NorikaeCars.new()
		cars.sim = sim
		cars.anchor_top = BOARD_B
		cars.anchor_right = 1.0
		cars.anchor_bottom = CARS_B
		cars.offset_left = 10
		cars.offset_right = -10
		cars.offset_top = 2
		cars.offset_bottom = -2
		cars.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(cars)
		cars.car_picked.connect(_on_car)
	route_label = UI.label("", 22, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	route_label.anchor_top = BOARD_B if not level.cars else CARS_B - 0.004
	route_label.anchor_right = 1.0
	route_label.anchor_bottom = CARS_B if not level.cars else CARS_B + 0.03
	route_label.offset_left = 20
	route_label.offset_right = -20
	route_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	route_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not level.cars:
		route_label.add_theme_font_size_override("font_size", 26)
	root.add_child(route_label)

	pop_layer = Control.new()
	pop_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pop_layer)

	# --- buttons
	var bottom := PanelContainer.new()
	bottom.anchor_top = 0.885
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.box(Color(0.06, 0.08, 0.1, 0.9), 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 20
	bottom.add_theme_stylebox_override("panel", sb)
	root.add_child(bottom)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	bottom.add_child(brow)
	undo_button = UI.button(tr("NK_UNDO"), _undo, "secondary", 96)
	undo_button.custom_minimum_size.x = 150
	brow.add_child(undo_button)
	hint_button = UI.button(tr("NK_HINT"), _hint, "secondary", 96)
	hint_button.custom_minimum_size.x = 150
	brow.add_child(hint_button)
	go_button = UI.button(tr("NK_GO"), _go, "primary", 96)
	go_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_button.add_theme_font_size_override("font_size", 38)
	brow.add_child(go_button)
	var pause := UI.button("II", _toggle_pause, "secondary", 96)
	pause.custom_minimum_size.x = 86
	pause.process_mode = Node.PROCESS_MODE_ALWAYS
	brow.add_child(pause)


# ================================================================== flow

func _show_intro() -> void:
	state = State.INTRO
	map.interactive = false
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var badge := UI.led_label(level.route_name(), 34, UI.LED_ORANGE)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var led_bg := PanelContainer.new()
	led_bg.add_theme_stylebox_override("panel", UI.box(UI.LED_BG, 14))
	led_bg.add_child(badge)
	v.add_child(led_bg)
	v.add_child(UI.label(tr("LEVEL_FMT") % level.number, 26, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.title_key), 44, Color("6b3fb5"), true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr("NK_INTRO_TIMES") % [NorikaeNetwork.clock(sim.t), NorikaeNetwork.clock(level.deadline),
		level.office_walk], 28, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.tip_key), 25, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	# news you already know this morning
	var news: Array = []
	for e in sim.known_events():
		news.append(_event_text(e))
	for e in sim.full_events():
		news.append(tr("NK_NEWS_FULL") % [tr(NorikaeNetwork.LINES[e.line].key), tr(NorikaeNetwork.KIND_KEYS[e.kind]),
			NorikaeNetwork.station_name(e.at)])
	for n in news:
		v.add_child(UI.label("⚠ " + n, 23, UI.RED, true, HORIZONTAL_ALIGNMENT_CENTER))
	if level.clock_running and not sim.relaxed:
		v.add_child(UI.label(tr("NK_CLOCK_RUNS"), 23, Color("c0603a"), true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(UI.stars_text(GameState.get_stars(GAME_ID, level.number)), 40, UI.YELLOW.darkened(0.15),
		true, HORIZONTAL_ALIGNMENT_CENTER))
	for k in _star_texts():
		v.add_child(UI.label("★ " + k, 22, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.button(tr("INTRO_START"), _start, "primary", 108))
	v.add_child(UI.button(tr("BACK"), _go_levels, "ghost", 70))


func _star_texts() -> Array:
	return [tr("NK_STAR1"), tr("NK_STAR2"), tr("NK_STAR3")]


func _start() -> void:
	_clear_overlay()
	state = State.PLAYING
	map.interactive = true
	AudioManager.play_sfx("chime", -8.0)
	if level.number == 1:
		_flash_hint(tr("NK_HINT_DRAW"), 4.5)
	elif level.number == 3:
		_flash_hint(tr("NK_HINT_CARS"), 4.5)
	elif level.clock_running and not sim.relaxed:
		_flash_hint(tr("NK_CLOCK_RUNS"), 3.5)


func _process(delta: float) -> void:
	_update_hint(delta)
	if state == State.PLAYING and not _paused:
		if bot:
			bot.act(sim, delta)
		sim.step(delta)
		for e in sim.events:
			_on_event(e)
	map.interactive = state == State.PLAYING and not _paused and sim.state in ["plan", "ride"]
	_update_led()
	_update_buttons()
	_update_route_label()


func _update_led() -> void:
	clock_label.text = NorikaeNetwork.clock(sim.t)
	var left := int(floor(level.deadline - sim.t))
	deadline_label.text = tr("NK_LED_DEADLINE") % [NorikaeNetwork.clock(level.deadline), maxi(left, 0)]
	deadline_label.add_theme_color_override("font_color", Color("e6e9ec") if left > 5 else Color("ff5a4e"))
	var eta := sim.office_t if sim.finished else sim.estimate()
	if eta == INF:
		eta_label.text = tr("NK_LED_ETA") % "--:--"
		eta_label.add_theme_color_override("font_color", Color("8a8f98"))
	else:
		var ok := eta <= level.deadline + 0.001
		eta_label.text = tr("NK_LED_ETA") % NorikaeNetwork.clock(eta) + (" ✓" if ok else " ✗")
		eta_label.add_theme_color_override("font_color", UI.LED_GREEN if ok else Color("ff5a4e"))
	# the clock ticks while you plan: a soft tick each minute
	if state == State.PLAYING and sim.state == "plan" and level.clock_running and not sim.relaxed:
		var m := int(sim.t)
		if _last_minute >= 0 and m != _last_minute:
			AudioManager.play_sfx("click", -16.0, 0.7)
		_last_minute = m


func _update_buttons() -> void:
	var playing := state == State.PLAYING and not _paused
	undo_button.text = tr("NK_CANCEL") if sim.state == "wait" else tr("NK_UNDO")
	undo_button.disabled = not playing or not ((sim.state == "plan" and not sim.legs.is_empty()) or sim.state == "wait")
	hint_button.disabled = not playing or not sim.state in ["plan", "ride"]
	go_button.disabled = not playing or not sim.can_go()
	if sim.state == "wait":
		go_button.text = tr("NK_WALKING")
	elif sim.state == "ride":
		go_button.text = tr("NK_RIDING")
	else:
		go_button.text = tr("NK_GO_RUSH") if sim.rush else tr("NK_GO")


func _update_route_label() -> void:
	if sim.legs.is_empty():
		route_label.text = tr("NK_ROUTE_EMPTY") if state == State.PLAYING else ""
		route_label.add_theme_color_override("font_color", UI.INK_SOFT)
		return
	# first leg in full, then only where each change goes: "G 鷺沼→二子玉川 › R 大井町 › B 田町"
	var parts: Array = []
	for k in sim.legs.size():
		var leg: Dictionary = sim.legs[k]
		var letter: String = NorikaeNetwork.LINES[leg.line].letter
		if k == 0:
			parts.append("%s %s→%s" % [letter, NorikaeNetwork.station_name(leg.from), NorikaeNetwork.station_name(leg.to)])
		else:
			parts.append("%s %s" % [letter, NorikaeNetwork.station_name(leg.to)])
	var text := " › ".join(parts)
	if sim.legs[-1].to != level.office:
		text += "  …"
	route_label.text = text
	route_label.add_theme_color_override("font_color", UI.INK)


func _event_text(e: Dictionary) -> String:
	var line := tr(NorikaeNetwork.LINES[e.line].key)
	var st := NorikaeNetwork.station_name(e.at)
	match str(e.type):
		"delay":
			return tr("NK_NEWS_DELAY") % [line, st, int(e.min)]
		"suspend":
			return tr("NK_NEWS_SUSPEND") % [line, st]
	return ""


func _on_event(e: Dictionary) -> void:
	match str(e.type):
		"choose":
			AudioManager.play_sfx("snap", -4.0, 1.2)
			if e.rush:
				_hint_once("rush", tr("NK_HINT_RUSH"))
		"go":
			AudioManager.play_sfx("step", -6.0)
			Haptics.pulse("ui")
		"left":
			AudioManager.play_sfx("ic_error", -8.0)
			_flash_hint(tr("NK_LEFT"), 3.0)
		"missed":
			AudioManager.play_sfx("ic_error", -4.0)
			Haptics.pulse("danger")
			_pop(tr("NK_MISSED"), Color.WHITE, UI.RED)
		"cancelled":
			AudioManager.play_sfx("warning", -8.0)
			_flash_hint(tr("NK_CANCELLED"), 3.5)
		"board":
			AudioManager.play_sfx("door_close", -6.0)
			Haptics.pulse("joint")
			get_tree().create_timer(0.5).timeout.connect(func(): AudioManager.play_sfx("depart", -10.0))
			_ambience("train")
			if e.rush:
				_pop(tr("NK_KAKEKOMI"), UI.INK, UI.YELLOW)
				_flash_hint(tr("NK_KAKEKOMI_HINT"), 3.0)
		"stop":
			AudioManager.play_sfx("joint", -14.0, 0.9)
		"terminated":
			AudioManager.play_sfx("warning", -6.0)
			Haptics.pulse("danger")
			_flash_hint(tr("NK_TERMINATED") % NorikaeNetwork.station_name(e.st), 4.0)
		"alight":
			AudioManager.play_sfx("door", -6.0)
			Haptics.pulse("ui")
			_ambience("station")
			if not sim.finished and not sim.legs.is_empty() and sim.legs[0].line != sim.came_line:
				_flash_hint(tr("NK_CHANGE") % tr(NorikaeNetwork.LINES[sim.legs[0].line].key), 3.0)
			elif not sim.finished and sim.legs.is_empty():
				_flash_hint(tr("NK_HINT_PLAN_MORE"), 3.0)
		"announce":
			AudioManager.play_sfx("paper", -4.0)
			AudioManager.play_sfx("chime", -6.0, 0.85)
			Haptics.pulse("danger")
			_pop(tr("NK_ANNOUNCE"), Color.WHITE, Color("c0603a"))
			_flash_hint(_event_text(e.event), 5.0)
		"hint":
			AudioManager.play_sfx("snap", -4.0, 0.8)
			_flash_hint(tr("NK_HINT_USED"), 3.0)
		"finish":
			_on_finish(str(e.result))


func _hint_once(key: String, text: String) -> void:
	if _hints_shown.has(key):
		return
	_hints_shown[key] = true
	_flash_hint(text, 3.5)


func _ambience(kind: String) -> void:
	if kind == _amb:
		return
	_amb = kind
	AudioManager.play_loop("train" if kind == "train" else "station", -16.0 if kind == "train" else -18.0, "amb")


func _on_finish(result: String) -> void:
	state = State.ENDING
	map.interactive = false
	var tw := create_tween()
	match result:
		"ontime":
			AudioManager.play_sfx("chime", -4.0)
			_pop(tr("NK_POP_ONTIME"), Color.WHITE, UI.GREEN)
		"certificate":
			AudioManager.play_sfx("stamp", 0.0)
			Haptics.pulse("push")
			_pop(tr("NK_POP_CERT"), Color.WHITE, Color("c0603a"))
		_:
			AudioManager.play_sfx("fall", -8.0, 1.3)
			Haptics.pulse("fall")
			_pop(tr("NK_POP_LATE"), Color.WHITE, UI.RED)
	tw.tween_interval(1.8)
	tw.tween_callback(_show_result)


func _show_result() -> void:
	state = State.RESULT
	var stars := sim.stars()
	var new_best := GameState.set_stars(GAME_ID, level.number, stars)
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var titles := {"ontime": "NK_RESULT_ONTIME", "certificate": "NK_RESULT_CERT", "late": "NK_RESULT_LATE"}
	var good := sim.result != "late"
	if sim.result == "ontime":
		AudioManager.play_sfx("clear")
	v.add_child(UI.label(tr(titles.get(sim.result, "NK_RESULT_LATE")), 50,
		UI.GREEN_DARK if sim.result == "ontime" else (Color("c0603a") if good else UI.RED), true, HORIZONTAL_ALIGNMENT_CENTER))
	if sim.result == "certificate":
		v.add_child(UI.label(tr("NK_CERT_INFO") % sim.max_delay, 23, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	var star_label := UI.label(UI.stars_text(0), 80, UI.YELLOW.darkened(0.15), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(star_label)
	var spare := int(round(level.deadline - sim.office_t))
	var spare_text := tr("NK_SPARE") % spare if spare >= 0 else tr("NK_LATE_BY") % -spare
	v.add_child(UI.label(tr("NK_STATS") % [NorikaeNetwork.clock(sim.office_t), spare_text, sim.transfers, int(round(sim.walked))],
		25, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	var got := [good, sim.smart_ok(), good and sim.manners_ok()]
	var texts := _star_texts()
	for i in 3:
		v.add_child(UI.label(("★ " if got[i] else "☆ ") + texts[i], 22,
			UI.INK if got[i] else UI.INK_SOFT, got[i], HORIZONTAL_ALIGNMENT_CENTER))
	# the best route this morning (what the route finder did)
	v.add_child(UI.label(tr("NK_BEST_ROUTE") % [NorikaeNetwork.clock(sim.par), best_route_text()], 21, Color("6b3fb5"),
		false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr("RESULT_NEW_BEST") if new_best else " ", 28, UI.GREEN, true, HORIZONTAL_ALIGNMENT_CENTER))
	if good and level.number < NorikaeLevels.COUNT:
		v.add_child(UI.button(tr("RESULT_NEXT"), func(): _goto_level(level.number + 1), "primary", 100))
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "secondary", 88))
	else:
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "primary", 100))
	v.add_child(UI.button(tr("RESULT_LEVELS"), _go_levels, "ghost", 72))
	for i in stars:
		await get_tree().create_timer(0.35).timeout
		star_label.text = UI.stars_text(i + 1)
		AudioManager.play_sfx("star", 0.0, 1.0 + i * 0.12)
		Haptics.pulse("ui")


## The route finder's morning, in words: "G 各停 駒沢大学→三軒茶屋 › G 急行 →渋谷".
func best_route_text() -> String:
	var s := NorikaeSim.new(level, sim.variant_index, false)
	var b := NorikaeBot.new("planner")
	var guard := 0
	while not s.finished and guard < 20000:
		b.act(s, 0.1)
		s.step(0.1)
		guard += 1
	var parts: Array = []
	for h in s.history:
		parts.append("%s %s %s→%s" % [NorikaeNetwork.LINES[h.line].letter, tr(NorikaeNetwork.KIND_KEYS[h.kind]),
			NorikaeNetwork.station_name(h.from), NorikaeNetwork.station_name(h.to)])
	return " › ".join(parts)


func _goto_level(n: int) -> void:
	AudioManager.stop_loop()
	SceneRouter.go("res://minigames/transfer/NorikaeGame.tscn", {"level": n})


func _go_levels() -> void:
	AudioManager.stop_loop()
	get_tree().paused = false
	SceneRouter.go("res://minigames/transfer/LevelSelect.tscn")


# ================================================================== actions

func _on_station(st: String) -> void:
	if state != State.PLAYING or _paused:
		return
	if sim.state == "ride":
		# riding: tap a later stop of this train to get off there instead
		var r := sim.run(sim.run_id)
		var i := NorikaeTimetable.stop_index(r, st)
		if i > sim.run_i:
			sim.replan_ride([{"line": r.line, "from": sim.station, "to": st}])
			AudioManager.play_sfx("snap", -4.0)
			_flash_hint(tr("NK_GET_OFF_AT") % NorikaeNetwork.station_name(st), 2.5)
		return
	if sim.state != "plan":
		return
	if sim.extend_to(st):
		AudioManager.play_sfx("snap", -6.0, 1.0 + 0.04 * sim.legs.size())
		Haptics.pulse("ui")
		if sim.legs[-1].to == level.office:
			_hint_once("office", tr("NK_HINT_BOARD"))
		if level.cars and sim.legs.size() > 1:
			_hint_once("cars", tr("NK_HINT_CARS"))


func _on_run(id: int) -> void:
	if state == State.PLAYING and not _paused:
		if not sim.choose_run(id):
			AudioManager.play_sfx("ic_error", -10.0)


func _on_car(n: int) -> void:
	if state == State.PLAYING and not _paused:
		sim.choose_car(n)
		AudioManager.play_sfx("step", -10.0, 1.2)
		Haptics.pulse("ui")


func _undo() -> void:
	if state != State.PLAYING or _paused:
		return
	if sim.state == "wait":
		sim.cancel()
	else:
		sim.undo()


func _hint() -> void:
	if state == State.PLAYING and not _paused:
		sim.use_hint()


func _go() -> void:
	if state == State.PLAYING and not _paused:
		sim.go()


# ================================================================== pause

func _toggle_pause() -> void:
	if state != State.PLAYING:
		return
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		var card := _overlay_card()
		var v: VBoxContainer = card.get_meta("col")
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(UI.label(tr("PAUSE"), 48, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.button(tr("RESUME"), _toggle_pause, "primary", 108))
		v.add_child(UI.button(tr("RETRY"), func():
			get_tree().paused = false
			_goto_level(level.number), "secondary", 96))
		v.add_child(UI.button(tr("EXIT_TO_MENU"), _go_levels, "secondary", 96))
		_guard_buttons(v)
		AudioManager.set_loop_volume(-40.0, 1.0, "amb")
	else:
		_clear_overlay()
		AudioManager.set_loop_volume(-16.0, 1.0, "amb")


## Android back button: pause / resume while playing, otherwise back to the level list.
func on_back() -> void:
	if state == State.PLAYING:
		_toggle_pause()
	elif state != State.ENDING:
		_go_levels()


func _guard_buttons(box: Control) -> void:
	for b in box.get_children():
		if b is Button:
			b.disabled = true
	get_tree().create_timer(0.35, true).timeout.connect(func():
		if is_instance_valid(box):
			for b in box.get_children():
				if b is Button:
					b.disabled = false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if state == State.PLAYING and not _paused:
			_toggle_pause()


# ================================================================== keyboard (PC)

func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAYING or _paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE, KEY_ENTER:
				_go()
			KEY_BACKSPACE, KEY_Z:
				_undo()
			KEY_H:
				_hint()
			KEY_LEFT, KEY_A:
				if level.cars:
					_on_car(sim.car - 1)
			KEY_RIGHT, KEY_D:
				if level.cars:
					_on_car(sim.car + 1)
			KEY_1, KEY_2, KEY_3, KEY_4:
				var rows := sim.board_rows(4)
				var i := int(event.physical_keycode - KEY_1)
				if i < rows.size():
					_on_run(int(rows[i].run))


# ================================================================== hints + pops

func _flash_hint(text: String, seconds: float) -> void:
	hint_label.text = text
	_hint_time = seconds
	hint_label.modulate.a = 1.0


func _update_hint(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		hint_label.modulate.a = clampf(_hint_time / 0.5, 0.0, 1.0)


## A stamp-like balloon in the middle of the map.
func _pop(text: String, fg: Color, bg: Color) -> void:
	var p := PanelContainer.new()
	var sb := UI.box(bg, 20)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	var l := UI.label(text, 40, fg, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop_layer.add_child(p)
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var vs := get_viewport().get_visible_rect().size
	p.position = Vector2((vs.x - p.size.x) * 0.5, vs.y * 0.3)
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2.ONE * 1.5
	p.rotation = -0.06
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(0.9)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)


# ================================================================== overlay helpers

func _overlay_card() -> PanelContainer:
	_clear_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_hud_root.add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var card := PanelContainer.new()
	card.anchor_left = 0.05
	card.anchor_right = 0.95
	card.anchor_top = 0.08
	card.anchor_bottom = 0.97
	var sb := UI.box(UI.BG, 32)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 26
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	overlay.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_END
	card.add_child(v)
	card.set_meta("col", v)
	return card


func _clear_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null
