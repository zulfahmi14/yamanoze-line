extends Node
## Seat Hunter! (せきとり！) - read the seated passengers: who is getting off at the next station?
## Stand in front of them before the doors open, and the seat is yours.
## Portrait, one thumb: tap a seat (on the bench or on the pads at the bottom) to walk there,
## tap どうぞ to give your seat to someone who needs it more.
## Layout: LED board (next station + route) | 3D car | seat pads | どうぞ / status / pause

enum State { INTRO, PLAYING, ENDING, RESULT }

const GAME_ID := "seat"
const LED_H := 0.1
const PADS_H := 0.085
const BOTTOM_H := 0.11
const BUBBLE_TIME := 2.2

var level_number := 1
var level: SeatLevel
var sim: SeatSim
var world: SeatWorld
var state := State.INTRO
var bot: SeatBot  # set by the smoke test to play automatically

var _hud_root: Control
var led_label: Label
var route: RouteBar
var pads: SeatPads
var hint_label: Label
var status_label: Label
var stamina_bar: StaminaBar
var offer_button: Button
var pop_layer: Control
var overlay: Control

var _paused := false
var _led_timer := 0.0
var _led_index := 0
var _hint_time := 0.0
var _hints_shown := {}
var _bubbles: Array = []  # [{node, id, ttl}]
var _beat := 0.0


func _ready() -> void:
	level_number = int(SceneRouter.params.get("level", 1))
	level = SeatLevels.get_level(level_number)
	var variant := int(SceneRouter.params.get("variant", randi() % level.variants.size()))
	sim = SeatSim.new(level, variant, randi() % 100000 + 1)
	AudioManager.stop_music()
	world = SeatWorld.new()
	add_child(world)
	world.build(level, sim, GameState.avatar_colors())
	_build_hud()
	AudioManager.play_loop("train", -14.0, "amb")
	if level.theme == "rain":
		AudioManager.play_loop("rain", -14.0, "rain")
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

	# --- LED board: next station + route
	var led := ColorRect.new()
	led.color = UI.LED_BG
	led.anchor_right = 1.0
	led.anchor_bottom = LED_H
	led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(led)
	led_label = UI.led_label("", 38)
	led_label.anchor_right = 1.0
	led_label.anchor_bottom = 0.6
	led_label.offset_left = 20
	led_label.offset_right = -20
	led_label.offset_top = 6
	led_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	led_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	led.add_child(led_label)
	route = RouteBar.new()
	route.level = level
	route.anchor_top = 0.6
	route.anchor_right = 1.0
	route.anchor_bottom = 1.0
	route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	led.add_child(route)

	hint_label = UI.label("", 30, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	hint_label.anchor_top = LED_H + 0.01
	hint_label.anchor_right = 1.0
	hint_label.anchor_bottom = LED_H + 0.12
	hint_label.offset_left = 26
	hint_label.offset_right = -26
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hint_label.add_theme_constant_override("outline_size", 10)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)

	pop_layer = Control.new()
	pop_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pop_layer)

	# --- seat pads (thumb zone, lined up under the seats)
	pads = SeatPads.new()
	pads.game = self
	pads.anchor_top = 1.0 - BOTTOM_H - PADS_H
	pads.anchor_right = 1.0
	pads.anchor_bottom = 1.0 - BOTTOM_H
	pads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pads)

	# --- bottom row: どうぞ, status, pause
	var bottom := PanelContainer.new()
	bottom.anchor_top = 1.0 - BOTTOM_H
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.box(Color(0.06, 0.08, 0.1, 0.88), 0)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 18
	bottom.add_theme_stylebox_override("panel", sb)
	root.add_child(bottom)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(row)
	offer_button = UI.button(tr("SEAT_OFFER"), _offer, "primary", 84)
	offer_button.custom_minimum_size.x = 210
	offer_button.add_theme_font_size_override("font_size", 34)
	offer_button.add_theme_stylebox_override("normal", UI.box(UI.YELLOW, 18))
	offer_button.add_theme_stylebox_override("hover", UI.box(UI.YELLOW.lightened(0.1), 18))
	offer_button.add_theme_stylebox_override("pressed", UI.box(UI.YELLOW.darkened(0.2), 18))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		offer_button.add_theme_color_override(c, UI.INK)
	offer_button.visible = false
	row.add_child(offer_button)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	stamina_bar = StaminaBar.new()
	stamina_bar.custom_minimum_size = Vector2(0, 30)
	stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_bar.capacity = level.stamina_max / 100.0
	col.add_child(stamina_bar)
	status_label = UI.label("", 22, Color("c9d1d9"), false, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(status_label)
	var pause := UI.button("II", _toggle_pause, "secondary", 84)
	pause.custom_minimum_size.x = 90
	pause.process_mode = Node.PROCESS_MODE_ALWAYS
	row.add_child(pause)


# ================================================================== flow

func _show_intro() -> void:
	state = State.INTRO
	led_label.text = level.route_name()
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var badge := UI.led_label(_route_line(), 30, UI.LED_ORANGE)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.clip_text = false
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var led_bg := PanelContainer.new()
	led_bg.add_theme_stylebox_override("panel", UI.box(UI.LED_BG, 14))
	led_bg.add_child(badge)
	v.add_child(led_bg)
	v.add_child(UI.label("%s  ·  %s" % [tr("LEVEL_FMT") % level.number, tr("SEAT_STOPS_FMT") % level.stop_count()],
		26, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.title_key), 44, UI.GREEN_DARK, true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.tip_key), 27, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(UI.stars_text(GameState.get_stars(GAME_ID, level.number)), 40, UI.YELLOW.darkened(0.15),
		true, HORIZONTAL_ALIGNMENT_CENTER))
	for k in _star_texts():
		v.add_child(UI.label("★ " + k, 22, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr("SEAT_STAMINA_INFO") % [level.stand_seconds(), _stamina_word()], 22, UI.GREEN_DARK,
		true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.button(tr("INTRO_START"), _start, "primary", 110))
	v.add_child(UI.button(tr("BACK"), _go_levels, "ghost", 70))


## How quickly sitting gives your legs back (shown on the intro card).
func _stamina_word() -> String:
	var refill := level.stamina_max / maxf(level.recharge, 0.1)
	if refill <= 20.0:
		return tr("SEAT_RECHARGE_FAST")
	elif refill <= 28.0:
		return tr("SEAT_RECHARGE_NORMAL")
	return tr("SEAT_RECHARGE_SLOW")


func _route_line() -> String:
	var ja: Array = []
	for st in level.stations:
		ja.append(str(st.ja))
	return " → ".join(ja)


func _star_texts() -> Array:
	return [tr("SEAT_STAR1"), tr("SEAT_STAR2") % [level.par, level.station_name(level.par)], tr("SEAT_STAR3")]


func _start() -> void:
	_clear_overlay()
	state = State.PLAYING
	AudioManager.play_sfx("depart", -6.0)
	_big_pop(tr("SEAT_GO"), UI.LED_GREEN)
	if level.number == 1:
		_flash_hint(tr("SEAT_HINT_START"), 4.0)


func _process(delta: float) -> void:
	_update_hint(delta)
	if state == State.PLAYING and not _paused:
		if bot:
			bot.act(sim, delta)
		sim.step(delta)
		for e in sim.events:
			_on_event(e)
		world.update_world(delta)
	elif state in [State.INTRO, State.ENDING, State.RESULT]:
		world.update_world(delta)
	_update_led(delta)
	_update_bubbles(delta)
	route.progress = sim.progress()
	route.seated_stop = sim.first_seat_stop
	stamina_bar.value = sim.stamina_ratio()
	stamina_bar.seated = sim.is_seated()
	stamina_bar.tired = sim.tired
	stamina_bar.walking = absf(float(sim.player().pos) - float(sim.player().target)) > 0.0
	_heartbeat(delta)
	offer_button.visible = state == State.PLAYING and sim.can_offer()
	_update_status()


## Almost out of breath: a soft heartbeat, faster the emptier the bar.
func _heartbeat(delta: float) -> void:
	if state != State.PLAYING or _paused or sim.is_seated() or sim.stamina_ratio() > 0.18:
		_beat = 0.0
		return
	_beat -= delta
	if _beat <= 0.0:
		_beat = lerpf(0.55, 1.1, sim.stamina_ratio() / 0.18)
		AudioManager.play_sfx("heartbeat", -10.0)


func _update_status() -> void:
	if state != State.PLAYING:
		status_label.text = ""
		return
	if sim.can_offer():
		status_label.text = tr("SEAT_STATUS_OFFER") % int(ceil(sim.offer_t))
		status_label.add_theme_color_override("font_color", UI.YELLOW)
	elif sim.is_seated():
		status_label.text = tr("SEAT_STATUS_SEATED")
		status_label.add_theme_color_override("font_color", UI.LED_GREEN)
	else:
		status_label.text = tr("SEAT_STATUS_STANDING") % sim.stations_left()
		status_label.add_theme_color_override("font_color", Color("c9d1d9"))


func _on_event(e: Dictionary) -> void:
	world.on_event(e)
	match str(e.type):
		"cue":
			_cue_bubble(e)
		"announce":
			AudioManager.play_sfx("chime", -10.0)
			_flash_hint(tr("SEAT_ANNOUNCE") % level.station_name(int(e.stop)), 3.0)
		"brake":
			AudioManager.play_sfx("joint", -8.0, 0.8)
		"doors_open":
			AudioManager.play_sfx("door", -4.0)
			Haptics.pulse("joint")
			if int(e.stop) < level.stop_count():
				_hint_once("doors", tr("SEAT_HINT_DOORS"))
		"doors_close":
			AudioManager.play_sfx("door_close", -8.0)
		"depart":
			AudioManager.play_sfx("depart", -10.0)
		"stand":
			if e.get("fake", false) and level.number >= 3:
				_hint_once("fake", tr("SEAT_HINT_FAKE"))
		"fooled":
			AudioManager.play_sfx("fooled", -4.0)
			Haptics.pulse("danger")
			_pop_over(sim.player().id, tr("SEAT_FOOLED"), Color.WHITE, Color("8a4fd0"))
		"sat":
			AudioManager.play_sfx("sit", -2.0)
			Haptics.pulse("ui")
			get_tree().create_timer(0.15).timeout.connect(func(): Haptics.pulse("ui"))
			_pop_over(sim.player().id, tr("SEAT_SAT"), Color.WHITE, UI.GREEN)
		"lost":
			AudioManager.play_sfx("seat_lost", -4.0)
			Haptics.pulse("push")
			_pop_over(sim.player().id, tr("SEAT_LOST"), Color.WHITE, Color("5f6b76"))
		"board":
			if str(e.kind) in ["elder", "pregnant", "injured"]:
				AudioManager.play_sfx("chime", -12.0, 1.3)
				_flash_hint(tr("SEAT_HINT_PRIORITY_" + str(e.kind).to_upper()), 3.5)
		"priority_near":
			AudioManager.play_sfx("warning", -12.0, 1.4)
			Haptics.pulse("ui")
			_flash_hint(tr("SEAT_HINT_OFFER"), 4.0)
		"offered":
			AudioManager.play_sfx("kind", -4.0)
			Haptics.pulse("ui")
			_pop_over(sim.player().id, tr("SEAT_OFFER"), UI.INK, UI.YELLOW)
			var id := int(e.id)
			get_tree().create_timer(0.8).timeout.connect(func():
				if state != State.RESULT:
					_pop_over(id, tr("SEAT_THANKS"), Color.WHITE, Color("d0607f")))
		"other_offered":
			AudioManager.play_sfx("kind", -14.0)
			_pop_over(int(e.id), tr("SEAT_THANKS"), Color.WHITE, Color("d0607f"))
		"offer_expired":
			AudioManager.play_sfx("ic_error", -8.0)
			_flash_hint(tr("SEAT_HINT_NO_OFFER"), 3.5)
		"tired":
			Haptics.pulse("push")
			_pop_over(sim.player().id, tr("SEAT_TIRED"), Color.WHITE, Color("c0603a"))
			_hint_once("tired", tr("SEAT_HINT_TIRED"))
		"exhausted":
			AudioManager.play_sfx("fall", -6.0, 1.2)
			Haptics.pulse("fall")
			_pop_over(sim.player().id, tr("SEAT_EXHAUSTED"), Color.WHITE, UI.RED)
		"finish":
			_on_finish(str(e.how))


func _hint_once(key: String, text: String) -> void:
	if _hints_shown.has(key):
		return
	_hints_shown[key] = true
	_flash_hint(text, 3.5)


## Small bubble above a seated passenger: what they just did (only on the easy rides).
func _cue_bubble(e: Dictionary) -> void:
	var b := float(e.get("bubble", 0.0))
	if b <= 0.0 or (b < 1.0 and float(e.strength) < 0.5):
		return
	var p := PanelContainer.new()
	var sb := UI.box(Color(1, 1, 1, 0.92), 14, 3, UI.INK)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 2
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var l := UI.label(tr("SEAT_CUE_" + str(e.kind).to_upper()), 22 if b >= 1.0 else 18, UI.INK, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate.a = 0.0
	pop_layer.add_child(p)
	for old in _bubbles:
		if old.id == e.id:
			old.ttl = minf(old.ttl, 0.2)
	_bubbles.append({"node": p, "id": int(e.id), "ttl": BUBBLE_TIME if b >= 1.0 else BUBBLE_TIME * 0.6})


func _update_bubbles(delta: float) -> void:
	var vw := get_viewport().get_visible_rect().size.x
	for b in _bubbles.duplicate():
		var p: PanelContainer = b.node
		b.ttl -= delta
		if b.ttl <= 0.0 or not is_instance_valid(p):
			if is_instance_valid(p):
				p.queue_free()
			_bubbles.erase(b)
			continue
		var at := world.head_screen(b.id)
		p.position = Vector2(clampf(at.x - p.size.x * 0.5, 8.0, vw - p.size.x - 8.0), at.y - p.size.y - 6.0)
		p.modulate.a = clampf(b.ttl / 0.3, 0.0, 1.0) * clampf((BUBBLE_TIME - b.ttl) / 0.12 + 0.2, 0.0, 1.0)


func _on_finish(how: String) -> void:
	state = State.ENDING
	offer_button.visible = false
	var tw := create_tween()
	if how == "seated" and sim.last_stop < level.stop_count():
		# a seat and nobody needs it: nap until the destination (time-lapse)
		_flash_hint(tr("SEAT_NAP"), 3.0)
		world.nap = true
		AudioManager.set_loop_volume(-20.0, 1.0, "amb")
		tw.tween_interval(3.2)
	elif how == "seated":
		AudioManager.play_sfx("chime", -6.0)
		_flash_hint(tr("SEAT_ARRIVED") % level.station_name(level.stop_count()), 2.5)
		tw.tween_interval(2.0)
	else:
		AudioManager.play_sfx("chime", -6.0, 0.8)
		_flash_hint(tr("SEAT_EXHAUSTED_HINT") if how == "exhausted" else tr("SEAT_STOOD_ALL_WAY"), 2.5)
		tw.tween_interval(2.0)
	tw.tween_callback(_show_result)


func _show_result() -> void:
	state = State.RESULT
	var stars := sim.stars()
	var new_best := GameState.set_stars(GAME_ID, level.number, stars)
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var seated := sim.result == "seated"
	if seated:
		AudioManager.play_sfx("clear")
	var title := tr("SEAT_RESULT_SEATED") if seated else tr("SEAT_RESULT_STANDING")
	if sim.result == "exhausted":
		title = tr("SEAT_RESULT_EXHAUSTED")
	v.add_child(UI.label(title, 50,
		UI.GREEN_DARK if seated else UI.RED, true, HORIZONTAL_ALIGNMENT_CENTER))
	var star_label := UI.label(UI.stars_text(0), 80, UI.YELLOW.darkened(0.15), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(star_label)
	var where := level.station_name(sim.first_seat_stop) if sim.first_seat_stop > 0 else "-"
	v.add_child(UI.label(tr("SEAT_STATS") % [where, sim.toku, sim.fooled], 26, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	var got := [seated, seated and sim.fast_ok(), seated and sim.manners_ok()]
	var texts := _star_texts()
	for i in 3:
		v.add_child(UI.label(("★ " if got[i] else "☆ ") + texts[i], 22,
			UI.INK if got[i] else UI.INK_SOFT, got[i], HORIZONTAL_ALIGNMENT_CENTER))
	if sim.toku > 0:
		v.add_child(UI.label(tr("SEAT_TOKU") % sim.toku, 24, Color("d0607f"), true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr("RESULT_NEW_BEST") if new_best else " ", 28, UI.GREEN, true, HORIZONTAL_ALIGNMENT_CENTER))
	if seated and level.number < SeatLevels.COUNT:
		v.add_child(UI.button(tr("RESULT_NEXT"), func(): _goto_level(level.number + 1), "primary", 104))
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "secondary", 92))
	else:
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "primary", 104))
	v.add_child(UI.button(tr("RESULT_LEVELS"), _go_levels, "ghost", 76))
	for i in stars:
		await get_tree().create_timer(0.35).timeout
		star_label.text = UI.stars_text(i + 1)
		AudioManager.play_sfx("star", 0.0, 1.0 + i * 0.12)
		Haptics.pulse("ui")


func _goto_level(n: int) -> void:
	AudioManager.stop_loop()
	SceneRouter.go("res://minigames/seat/SeatGame.tscn", {"level": n})


func _go_levels() -> void:
	AudioManager.stop_loop()
	get_tree().paused = false
	SceneRouter.go("res://minigames/seat/LevelSelect.tscn")


# ================================================================== actions

func _move_to(seat: int) -> void:
	if state != State.PLAYING or _paused or seat < 0:
		return
	if not sim.is_seated():
		Haptics.pulse("ui")
	sim.request_move(seat)


func _offer() -> void:
	if state == State.PLAYING and not _paused and sim.can_offer():
		sim.request_offer()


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
		AudioManager.set_loop_volume(-14.0, 1.0, "amb")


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


# ================================================================== input: tap a seat

func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAYING or _paused:
		return
	var vs := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch and event.pressed and event.index == 0:
		var y: float = event.position.y
		if y > vs.y * LED_H and y < vs.y * (1.0 - BOTTOM_H):
			_move_to(world.seat_at_screen(event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		var you := sim.player()
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7:
				_move_to(int(event.physical_keycode - KEY_1))
			KEY_A, KEY_LEFT:
				_move_to(clampi(int(roundf(you.target)) - 1, 0, SeatSim.SEATS - 1))
			KEY_D, KEY_RIGHT:
				_move_to(clampi(int(roundf(you.target)) + 1, 0, SeatSim.SEATS - 1))
			KEY_SPACE, KEY_ENTER:
				_offer()


# ================================================================== LED + hints + pops

func _update_led(delta: float) -> void:
	if state == State.INTRO:
		return
	_led_timer -= delta
	if _led_timer <= 0.0:
		_led_timer = 2.5
		_led_index += 1
	var lang := "ja" if _led_index % 2 == 0 else "en"
	var nxt := mini(sim.hop + 1, level.stop_count())
	if state in [State.ENDING, State.RESULT]:
		led_label.text = level.station_name(level.stop_count(), lang)
		led_label.add_theme_color_override("font_color", UI.LED_GREEN)
	elif sim.phase == "doors":
		led_label.text = _tr_lang("SEAT_LED_DOORS", lang) % level.station_name(sim.last_stop, lang)
		led_label.add_theme_color_override("font_color", UI.LED_GREEN)
	else:
		var sec := int(ceil(sim.time_to_station()))
		led_label.text = _tr_lang("SEAT_LED_NEXT", lang) % [level.station_name(nxt, lang), sec]
		led_label.add_theme_color_override("font_color", UI.LED_ORANGE)


func _tr_lang(key: String, lang: String) -> String:
	var tobj := TranslationServer.get_translation_object(lang)
	var text := String(tobj.get_message(key)) if tobj else ""
	return text if text != "" else tr(key)


func _flash_hint(text: String, seconds: float) -> void:
	hint_label.text = text
	_hint_time = seconds
	hint_label.modulate.a = 1.0


func _update_hint(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		hint_label.modulate.a = clampf(_hint_time / 0.5, 0.0, 1.0)


## Speech balloon above someone's head (座れた！, ありがとう...).
func _pop_over(id: int, text: String, fg: Color, bg: Color) -> void:
	var at := world.head_screen(id)
	var p := PanelContainer.new()
	var sb := UI.box(bg, 18)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	var l := UI.label(text, 32, fg, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop_layer.add_child(p)
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var vw := get_viewport().get_visible_rect().size.x
	p.position = Vector2(clampf(at.x - p.size.x * 0.5, 12.0, vw - p.size.x - 12.0), at.y - p.size.y - 20.0)
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2.ONE * 0.5
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(p, "position:y", p.position.y - 50, 1.1)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)


func _big_pop(text: String, color: Color) -> void:
	var l := UI.led_label(text, 110, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.anchor_top = 0.3
	l.anchor_bottom = 0.5
	l.anchor_right = 1.0
	l.add_theme_color_override("font_outline_color", UI.LED_BG)
	l.add_theme_constant_override("outline_size", 24)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop_layer.add_child(l)
	l.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x * 0.5, 120)
	l.scale = Vector2.ONE * 1.4
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)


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
	card.anchor_left = 0.06
	card.anchor_right = 0.94
	card.anchor_top = 0.14
	card.anchor_bottom = 0.97
	var sb := UI.box(UI.BG, 32)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 30
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	overlay.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_END
	card.add_child(v)
	card.set_meta("col", v)
	return card


func _clear_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null


# ================================================================== drawn widgets

class RouteBar extends Control:
	## The stations of this ride in the LED board, the train's position and where you sat.
	var level: SeatLevel
	var progress := 0.0
	var seated_stop := -1

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var y := size.y * 0.45
		var x0 := w * 0.06
		var x1 := w * 0.94
		var n := level.stop_count()
		draw_line(Vector2(x0, y), Vector2(x1, y), Color("3d4750"), 6.0)
		draw_line(Vector2(x0, y), Vector2(lerpf(x0, x1, progress), y), UI.GREEN, 6.0)
		for i in n + 1:
			var x := lerpf(x0, x1, float(i) / n)
			var r := 9.0 if i == n else 6.0
			draw_circle(Vector2(x, y), r, UI.LED_ORANGE if i == n else Color("dfe3e6"))
			if i == level.par and i < n:
				draw_rect(Rect2(x - 2, y + 9, 4, 8), UI.YELLOW)
			if i == seated_stop:
				draw_rect(Rect2(x - 9, y - 22, 18, 9), UI.LED_GREEN)
				draw_rect(Rect2(x - 9, y - 30, 4, 10), UI.LED_GREEN)
		var px := lerpf(x0, x1, progress)
		draw_rect(Rect2(px - 13, y - 8, 26, 16), UI.LED_GREEN, true)
		draw_rect(Rect2(px - 9, y - 5, 8, 6), UI.LED_BG, true)
		draw_rect(Rect2(px + 1, y - 5, 8, 6), UI.LED_BG, true)


class StaminaBar extends Control:
	## Your legs: drains while you stand (faster while walking), refills while you sit.
	## The bar is shorter on rides where your legs hold less (capacity < 1).
	var value := 1.0
	var capacity := 1.0
	var seated := false
	var tired := false
	var walking := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var icon_w := 30.0
		var w := (size.x - icon_w - 6.0) * clampf(capacity, 0.3, 1.0)
		var h := 16.0
		var y := (size.y - h) * 0.5
		# a little leg / shoe icon
		var c := Color("c9d1d9")
		draw_line(Vector2(12, y - 4), Vector2(12, y + h - 2), c, 5.0)
		draw_rect(Rect2(10, y + h - 4, 14, 6), c)
		var x0 := icon_w + 6.0
		draw_rect(Rect2(x0, y, w, h), Color("2b3138"))
		var col := UI.LED_GREEN if seated else (UI.RED if tired else (UI.LED_ORANGE if walking else UI.YELLOW))
		if tired and not seated and int(Time.get_ticks_msec() / 300) % 2 == 0:
			col = col.lightened(0.3)
		draw_rect(Rect2(x0, y, w * value, h), col)
		draw_rect(Rect2(x0 + w * SeatSim.TIRED - 1, y - 3, 2, h + 6), Color(1, 1, 1, 0.35))
		if seated and value < 1.0:  # recharging: little arrows
			var ax := x0 + w * value + 6.0
			if ax + 10.0 < x0 + w:
				draw_line(Vector2(ax, y + 3), Vector2(ax + 6, y + h * 0.5), UI.LED_GREEN, 3.0)
				draw_line(Vector2(ax + 6, y + h * 0.5), Vector2(ax, y + h - 3), UI.LED_GREEN, 3.0)


class SeatPads extends Control:
	## Seven pads lined up under the seats: you, where you are going, and free seats.
	var game: Node

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if game == null or game.world == null or game.world.camera == null:
			return
		var sim: SeatSim = game.sim
		var you: Dictionary = sim.player()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.08, 0.1, 0.55))
		var xs: Array = []
		for i in SeatSim.SEATS:
			xs.append(game.world.seat_screen(i).x - global_position.x)
		var gap: float = absf(xs[1] - xs[0]) if xs.size() > 1 else 80.0
		var w := gap * 0.86
		var font := UI.led_font()
		for i in SeatSim.SEATS:
			var x: float = xs[i]
			var r := Rect2(x - w * 0.5, size.y * 0.14, w, size.y * 0.72)
			var free: bool = sim.seat_occ[i] == -1
			var mine: bool = you.state == "seated" and int(you.seat) == i
			var col := Color("2b3138")
			if free:
				col = Color("1d6b45")
			if mine:
				col = UI.GREEN
			var sb := UI.box(col, 12, 3, Color(1, 1, 1, 0.12))
			if you.state == "standing" and absf(float(you.target) - i) < 0.01:
				sb.border_color = UI.LED_GREEN
				sb.set_border_width_all(5)
			draw_style_box(sb, r)
			# a little seat
			var c := r.get_center()
			var sc := r.size.y * 0.2
			var ink := Color.WHITE if (free or mine) else Color("8a8f98")
			draw_rect(Rect2(c.x - sc * 1.1, c.y - sc * 0.2, sc * 2.2, sc * 0.6), ink)
			draw_rect(Rect2(c.x - sc * 1.1, c.y - sc * 1.3, sc * 0.5, sc * 1.2), ink)
			draw_string(font, Vector2(r.position.x + 8, r.position.y + 26), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
			# somebody else is already waiting here: they are first in line for this seat
			var waiting := 0
			for q in sim.people:
				if q.role != "player" and q.state == "standing" and absf(float(q.pos) - i) <= 0.25 \
						and absf(float(q.pos) - float(q.target)) < 0.01:
					waiting += 1
			for k in mini(waiting, 3):
				var dc := Vector2(r.end.x - 9.0 - k * 13.0, r.position.y + 11.0)
				draw_circle(dc, 5.5, Color("ffa630"))
		# you (standing): a green dot that slides along the pads
		if you.state != "seated":
			var p := clampf(float(you.pos), 0.0, SeatSim.SEATS - 1.0)
			var k := int(floor(p))
			var k2 := mini(k + 1, SeatSim.SEATS - 1)
			var x2 := lerpf(xs[k], xs[k2], p - k)
			draw_circle(Vector2(x2, size.y * 0.86), 10.0, UI.LED_GREEN)
			draw_circle(Vector2(x2, size.y * 0.86), 4.0, UI.LED_BG)
