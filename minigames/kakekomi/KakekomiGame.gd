extends Node
## Kakekomi! - the departure melody is playing: reach the train door before it closes.
## Portrait, one thumb: hold = run, slide left/right = change lane, swipe up = hop.
## Layout: LED board (timer + route) | 3D station | thumb zone (stamina, pause)

enum State { INTRO, COUNTDOWN, PLAYING, ENDING, RESULT }

const GAME_ID := "kakekomi"
const LED_H := 0.1
const BOTTOM_H := 0.13
const LANE_SWIPE := 0.12  # of screen width
const HOP_SWIPE := 0.07  # of screen height, within HOP_WINDOW seconds
const HOP_WINDOW := 0.25

var level_number := 1
var level: KakekomiLevel
var sim: KakekomiSim
var world: KakekomiWorld
var state := State.INTRO
var bot: KakekomiBot  # set by the smoke test to play automatically

var _hud_root: Control
var led_label: Label
var route: RouteBar
var stamina_bar: StaminaBar
var hint_label: Label
var pop_layer: Control
var touch_ring: TouchRing
var vignette: ColorRect
var overlay: Control

var _touching := false
var _anchor := Vector2.ZERO
var _up_anchor := Vector2.ZERO
var _up_t := 0.0
var _paused := false
var _led_timer := 0.0
var _led_index := 0
var _hint_time := 0.0
var _hints_shown := {}
var _hurry := false
var _closing := false
var _tick := -1


func _ready() -> void:
	level_number = int(SceneRouter.params.get("level", 1))
	level = KakekomiLevels.get_level(level_number)
	sim = KakekomiSim.new(level)
	AudioManager.stop_music()
	world = KakekomiWorld.new()
	add_child(world)
	world.build(level, sim, GameState.avatar_colors())
	world.on_step(func(running: bool): AudioManager.play_sfx("step", -14.0 if running else -18.0, randf_range(0.9, 1.1)))
	_build_hud()
	AudioManager.play_loop("station", -16.0, "amb")
	if level.theme == "rain":
		AudioManager.play_loop("rain", -12.0, "rain")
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

	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 0.7));
	COLOR = vec4(1.0, 0.45, 0.1, smoothstep(0.3, 0.65, d) * amount);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	vignette.material = mat
	root.add_child(vignette)

	# --- LED board: timer + route
	var led := ColorRect.new()
	led.color = UI.LED_BG
	led.anchor_right = 1.0
	led.anchor_bottom = LED_H
	led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(led)
	led_label = UI.led_label("", 40)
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
	hint_label.anchor_top = LED_H + 0.015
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

	# --- thumb zone
	var bottom := PanelContainer.new()
	bottom.anchor_top = 1.0 - BOTTOM_H
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.box(Color(0.06, 0.08, 0.1, 0.82), 0)
	sb.corner_radius_top_left = 28
	sb.corner_radius_top_right = 28
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 16
	sb.content_margin_bottom = 22
	bottom.add_theme_stylebox_override("panel", sb)
	root.add_child(bottom)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	stamina_bar = StaminaBar.new()
	stamina_bar.custom_minimum_size = Vector2(0, 30)
	stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(stamina_bar)
	var how := UI.label(tr("KK_CONTROLS"), 22, Color("c9d1d9"), false, HORIZONTAL_ALIGNMENT_CENTER)
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(how)
	var pause := UI.button("II", _toggle_pause, "secondary", 84)
	pause.custom_minimum_size.x = 90
	pause.process_mode = Node.PROCESS_MODE_ALWAYS
	row.add_child(pause)

	touch_ring = TouchRing.new()
	touch_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_ring)


# ================================================================== flow

func _show_intro() -> void:
	state = State.INTRO
	led_label.text = level.station_name()
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var badge := UI.led_label("%s  %s" % [level.station.ja, level.station.en], 34, UI.LED_ORANGE)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.clip_text = false
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var led_bg := PanelContainer.new()
	led_bg.add_theme_stylebox_override("panel", UI.box(UI.LED_BG, 14))
	led_bg.add_child(badge)
	v.add_child(led_bg)
	v.add_child(UI.label("%s  ·  %s  ·  %s" % [tr("LEVEL_FMT") % level.number, tr(level.train_key),
		tr("SEC_FMT") % int(level.time_limit)], 26, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.title_key), 44, UI.GREEN_DARK, true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.tip_key), 27, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(UI.stars_text(GameState.get_stars(GAME_ID, level.number)), 40, UI.YELLOW.darkened(0.15),
		true, HORIZONTAL_ALIGNMENT_CENTER))
	for k in ["KK_STAR1", "KK_STAR2", "KK_STAR3"]:
		v.add_child(UI.label("★ " + tr(k), 22, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr("KK_DISCLAIMER"), 20, UI.RED.darkened(0.1), false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.button(tr("INTRO_START"), _countdown, "primary", 110))
	v.add_child(UI.button(tr("BACK"), _go_levels, "ghost", 70))


func _countdown() -> void:
	_clear_overlay()
	state = State.COUNTDOWN
	AudioManager.play_loop("melody", -8.0)
	for n in [3, 2, 1]:
		_big_pop(str(n), UI.LED_ORANGE)
		AudioManager.play_sfx("click", -2.0, 1.4)
		Haptics.pulse("ui")
		await get_tree().create_timer(0.75).timeout
	_big_pop(tr("KK_GO"), UI.LED_GREEN)
	state = State.PLAYING
	if level.number == 1:
		_flash_hint(tr("KK_HINT_KEYBOARD") if not DisplayServer.is_touchscreen_available() else tr("KK_HINT_HOLD"), 3.0)


func _process(delta: float) -> void:
	_update_hint(delta)
	if state == State.PLAYING and not _paused:
		_play_step(delta)
	elif state == State.ENDING:
		world.update_world(delta)
	elif state in [State.INTRO, State.COUNTDOWN]:
		world.update_world(delta)
	_update_led(delta)
	route.progress = sim.progress()
	stamina_bar.stamina = sim.stamina
	stamina_bar.exhausted = sim.exhausted
	stamina_bar.running = sim.sprinting
	touch_ring.stamina = sim.stamina
	touch_ring.exhausted = sim.exhausted


func _play_step(delta: float) -> void:
	if bot:
		bot.act(sim, delta)
	else:
		sim.want_sprint = _touching or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_SHIFT)
	sim.step(delta)
	for e in sim.events:
		_on_event(e)
	world.update_world(delta)
	_contextual_hints()
	# hurry up: melody speeds up in the last 10 seconds, doors close at 0
	var left := sim.time_left()
	if not _hurry and left <= 10.0:
		_hurry = true
		AudioManager.set_loop_volume(-6.0, 1.12)
	if left <= 5.0 and left > 0.0:
		var sec := int(ceil(left))
		if sec != _tick:
			_tick = sec
			AudioManager.play_sfx("warning", -14.0, 1.4)
	if not _closing and left <= 0.0:
		_closing = true
		AudioManager.stop_loop("main")
		AudioManager.play_sfx("door_close", -2.0)
		Haptics.pulse("joint")
		_flash_hint(tr("KK_DOORS_CLOSING"), 2.5)
	(vignette.material as ShaderMaterial).set_shader_parameter("amount",
		clampf((6.0 - left) / 6.0, 0.0, 1.0) * (0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.012)))


func _on_event(e: Dictionary) -> void:
	world.on_event(e)
	match str(e.type):
		"bump":
			AudioManager.play_sfx("bump", -2.0, randf_range(0.9, 1.1))
			Haptics.pulse("push")
			_player_pop(tr("KK_SORRY"), Color.WHITE, UI.RED if e.get("major", false) else Color("2f3b52"))
		"wall", "trip":
			AudioManager.play_sfx("bump", -4.0, 0.8)
			Haptics.pulse("push")
			_player_pop("!?", Color.WHITE, Color("2f3b52"))
		"gate_ok":
			AudioManager.play_sfx("ic_ok", -4.0)
		"gate_error":
			AudioManager.play_sfx("ic_error", -2.0)
			Haptics.pulse("danger")
			_player_pop(tr("KK_PINPON"), Color.WHITE, UI.RED)
			_flash_hint(tr("KK_HINT_GATE"), 2.5)
		"wrong":
			AudioManager.play_sfx("warning", -4.0)
			Haptics.pulse("danger")
			_player_pop(tr("KK_WRONG"), Color.WHITE, UI.RED)
		"yellow":
			AudioManager.play_sfx("warning", -8.0, 0.8)
			_flash_hint(tr("KK_YELLOW"), 2.5)
		"slip":
			AudioManager.play_sfx("fall", -10.0, 1.6)
			Haptics.pulse("push")
			_player_pop(tr("KK_SLIP"), Color.WHITE, Color("2f5f9e"))
		"tired":
			_player_pop(tr("KK_TIRED"), Color.WHITE, Color("5f6b76"))
		"hop":
			AudioManager.play_sfx("hop", -6.0)
		"finish":
			_on_finish(str(e.how))


func _contextual_hints() -> void:
	for g in level.segments:
		var ahead: float = g.s0 - sim.s
		match str(g.kind):
			"gate":
				if level.number <= 2 and ahead < 12.0 and ahead > 0.0:
					_hint_once("gate", tr("KK_HINT_GATE"))
			"stairs":
				if g.ok.size() < 3 and ahead < 14.0 and ahead > 0.0:
					_hint_once("stairs", tr("KK_HINT_STAIRS"))
			"escalator":
				if ahead < 16.0 and ahead > 0.0:
					_hint_once("esc", tr("KK_HINT_STAND"))
			"branch":
				if ahead < 24.0 and ahead > 0.0:
					var side: String = tr("KK_LEFT") if int(g.correct) < 0 else tr("KK_RIGHT")
					_hint_once("branch", tr("KK_HINT_BRANCH") % [tr(level.train_key), side])
			"platform":
				if ahead < 2.0 and level.number <= 2:
					_hint_once("platform", tr("KK_HINT_PLATFORM"))
	for o in sim.obs:
		if KakekomiSim.KINDS.get(o.kind, {}).get("low", false) and o.cs - sim.s < 14.0 and o.cs > sim.s:
			_hint_once("hop", tr("KK_HINT_HOP"))
	if level.number == 1 and sim.t > 3.5 and sim.t < 4.0:
		_hint_once("swipe", tr("KK_HINT_SWIPE"))


func _hint_once(key: String, text: String) -> void:
	if _hints_shown.has(key):
		return
	_hints_shown[key] = true
	_flash_hint(text, 3.0)


func _on_finish(how: String) -> void:
	state = State.ENDING
	_touching = false
	touch_ring.active = false
	(vignette.material as ShaderMaterial).set_shader_parameter("amount", 0.0)
	AudioManager.stop_loop("main")
	world.start_ending(how)
	var gap := sim.door_gap()
	world.door_override = gap
	var tw := create_tween()
	match how:
		"early", "closing":
			_player_pop(tr("KK_MADE_IT"), Color.WHITE, UI.GREEN)
			AudioManager.play_sfx("chime", -6.0)
			tw.tween_interval(1.1)
			if how == "early":
				tw.tween_callback(func(): AudioManager.play_sfx("door_close", -4.0))
			tw.tween_method(func(g2: float): world.door_override = g2, gap, 0.0, 1.2)
			tw.tween_callback(func(): AudioManager.play_sfx("door", -4.0))
			tw.tween_interval(0.6)
		"pinched":
			AudioManager.play_sfx("bump", 0.0, 0.7)
			Haptics.pulse("fall")
			_player_pop(tr("KK_PINCHED"), Color.WHITE, UI.RED)
			tw.tween_method(func(g2: float): world.door_override = g2, gap, 0.12, 0.2)
			tw.tween_interval(0.3)
			tw.tween_callback(func(): AudioManager.play_sfx("door", -4.0))
			tw.tween_method(func(g2: float): world.door_override = g2, 0.12, 0.9, 0.5)
			tw.tween_callback(func(): _flash_hint(tr("KK_PINCHED_ANN"), 2.5))
			tw.tween_interval(1.0)
			tw.tween_method(func(g2: float): world.door_override = g2, 0.9, 0.0, 1.0)
			tw.tween_interval(0.4)
		"missed":
			world.door_override = 0.0
			AudioManager.play_sfx("door", -4.0)
			_flash_hint(tr("KK_NEXT_TRAIN"), 3.0)
			tw.tween_interval(0.5)
			tw.tween_callback(func(): AudioManager.play_sfx("whoosh", -2.0))
			tw.tween_interval(2.2)
	tw.tween_callback(_show_result)


func _show_result() -> void:
	state = State.RESULT
	var stars := sim.stars()
	var new_best := GameState.set_stars(GAME_ID, level.number, stars)
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var titles := {"early": "KK_RESULT_EARLY", "closing": "KK_RESULT_CLOSING", "pinched": "KK_RESULT_PINCHED", "missed": "KK_RESULT_MISSED"}
	if sim.boarded:
		AudioManager.play_sfx("clear")
	v.add_child(UI.label(tr(titles.get(sim.arrival, "KK_RESULT_MISSED")), 50,
		UI.GREEN_DARK if sim.boarded else UI.RED, true, HORIZONTAL_ALIGNMENT_CENTER))
	var star_label := UI.label(UI.stars_text(0), 80, UI.YELLOW.darkened(0.15), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(star_label)
	var left := maxf(0.0, level.time_limit - sim.arrival_t) if sim.boarded else 0.0
	v.add_child(UI.label(tr("KK_STATS") % [sim.bumps, left], 28, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	var got := [sim.boarded, sim.boarded and sim.manners_ok(), sim.boarded and sim.arrival == "early"]
	var keys := ["KK_STAR1", "KK_STAR2", "KK_STAR3"]
	for i in 3:
		v.add_child(UI.label(("★ " if got[i] else "☆ ") + tr(keys[i]), 22,
			UI.INK if got[i] else UI.INK_SOFT, got[i], HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr("RESULT_NEW_BEST") if new_best else " ", 28, UI.GREEN, true, HORIZONTAL_ALIGNMENT_CENTER))
	if sim.boarded and level.number < KakekomiLevels.COUNT:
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
	SceneRouter.go("res://minigames/kakekomi/KakekomiGame.tscn", {"level": n})


func _go_levels() -> void:
	AudioManager.stop_loop()
	get_tree().paused = false
	SceneRouter.go("res://minigames/kakekomi/LevelSelect.tscn")


# ================================================================== pause

func _toggle_pause() -> void:
	if state != State.PLAYING:
		return
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		_touching = false
		touch_ring.active = false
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
		AudioManager.set_loop_volume(-40.0, 1.0)
	else:
		_clear_overlay()
		AudioManager.set_loop_volume(-6.0 if _hurry else -8.0, 1.12 if _hurry else 1.0)


## Android back button: pause / resume while playing, otherwise back to the level list.
func on_back() -> void:
	if state == State.PLAYING:
		_toggle_pause()
	elif state != State.ENDING:
		_go_levels()


## The pause card appears under the thumb that tapped the pause button:
## ignore taps for a moment so the same tap cannot hit "exit".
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


# ================================================================== input: one thumb

func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAYING or _paused:
		return
	var w := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.index != 0:
			return
		_touching = event.pressed
		_anchor = event.position
		_up_anchor = event.position
		_up_t = Time.get_ticks_msec() / 1000.0
		touch_ring.active = event.pressed
		touch_ring.center = event.position
	elif event is InputEventScreenDrag and _touching and event.index == 0:
		touch_ring.center = event.position
		var dx: float = event.position.x - _anchor.x
		if absf(dx) >= w.x * LANE_SWIPE:
			sim.request_lane(int(signf(dx)))
			_anchor.x = event.position.x
		var now := Time.get_ticks_msec() / 1000.0
		if event.position.y > _up_anchor.y or now - _up_t > HOP_WINDOW:
			_up_anchor = event.position
			_up_t = now
		elif _up_anchor.y - event.position.y >= w.y * HOP_SWIPE:
			sim.request_hop()
			_up_anchor = event.position
			_up_t = now
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_A, KEY_LEFT:
				sim.request_lane(-1)
			KEY_D, KEY_RIGHT:
				sim.request_lane(1)
			KEY_W, KEY_UP:
				sim.request_hop()


# ================================================================== LED + hints + pops

func _update_led(delta: float) -> void:
	if state == State.INTRO:
		return
	_led_timer -= delta
	if _led_timer <= 0.0:
		_led_timer = 2.5
		_led_index += 1
	var lang := "ja" if _led_index % 2 == 0 else "en"
	var left := sim.time_left()
	if state == State.ENDING or state == State.RESULT:
		left = maxf(0.0, level.time_limit - sim.arrival_t)
	if left > 0.0:
		var sec := int(ceil(left))
		led_label.text = _tr_lang("KK_DEPARTS_IN", lang) % ("%d:%02d" % [sec / 60, sec % 60])
		var blink := left < 5.0 and int(Time.get_ticks_msec() / 250) % 2 == 0
		led_label.add_theme_color_override("font_color", Color("ff5a3c") if blink else (UI.LED_ORANGE if left < 10.0 else UI.LED_GREEN))
	else:
		led_label.text = _tr_lang("KK_DOORS_CLOSING", lang)
		led_label.add_theme_color_override("font_color", Color("ff5a3c"))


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


## Speech balloon above your head (すみません！, ピンポーン！...).
func _player_pop(text: String, fg: Color, bg: Color) -> void:
	var head := world.player.global_position + Vector3(0, 2.0, 0)
	var at := world.camera.unproject_position(head)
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
	p.position = Vector2(clampf(at.x - p.size.x * 0.5, 12.0, vw - p.size.x - 12.0), at.y - p.size.y)
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2.ONE * 0.5
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(p, "position:y", p.position.y - 50, 0.9)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)


func _big_pop(text: String, color: Color) -> void:
	var l := UI.led_label(text, 150, color)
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
	tw.tween_interval(0.35)
	tw.tween_property(l, "modulate:a", 0.0, 0.2)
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
	## Course map in the LED board: gates, stairs/escalators, branch, platform, the door.
	var level: KakekomiLevel
	var progress := 0.0

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var y := size.y * 0.5
		var x0 := w * 0.06
		var x1 := w * 0.94
		draw_line(Vector2(x0, y), Vector2(x1, y), Color("3d4750"), 6.0)
		draw_line(Vector2(x0, y), Vector2(lerpf(x0, x1, progress), y), UI.GREEN, 6.0)
		for g in level.segments:
			var gx := lerpf(x0, x1, clampf(float(g.s0) / level.length, 0.0, 1.0))
			match str(g.kind):
				"gate":
					for k in 3:
						draw_rect(Rect2(gx - 8 + k * 6, y - 11, 3, 22), UI.YELLOW)
				"stairs", "escalator":
					var gx1 := lerpf(x0, x1, clampf(float(g.s1) / level.length, 0.0, 1.0))
					draw_line(Vector2(gx, y + 8), Vector2(gx1, y - 8), Color("4fb3ff"), 5.0)
				"branch":
					draw_line(Vector2(gx, y), Vector2(gx + 14, y - 10), Color("c79bff"), 4.0)
					draw_line(Vector2(gx, y), Vector2(gx + 14, y + 10), Color("c79bff"), 4.0)
				"platform":
					draw_rect(Rect2(gx, y - 4, x1 - gx, 8), Color(0.3, 0.75, 0.45, 0.5))
		# the train door
		draw_rect(Rect2(x1 - 10, y - 13, 20, 26), Color("dfe3e6"))
		draw_rect(Rect2(x1 - 1, y - 13, 2, 26), UI.LED_BG)
		var px := lerpf(x0, x1, progress)
		draw_circle(Vector2(px, y), 11.0, UI.LED_ORANGE)
		draw_circle(Vector2(px, y), 5.0, UI.LED_BG)


class StaminaBar extends Control:
	var stamina := 1.0
	var exhausted := false
	var running := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := 16.0
		var y := (size.y - h) * 0.5
		draw_rect(Rect2(0, y, w, h), Color("2b3138"))
		var c := Color("8a8f98") if exhausted else (UI.LED_ORANGE if running else UI.YELLOW)
		draw_rect(Rect2(0, y, w * stamina, h), c)
		draw_rect(Rect2(w * KakekomiSim.RESUME - 1, y - 3, 2, h + 6), Color(1, 1, 1, 0.35))


class TouchRing extends Control:
	## Ring under your thumb: shows you are running and how much breath is left.
	var active := false
	var center := Vector2.ZERO
	var stamina := 1.0
	var exhausted := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not active:
			return
		var r := 62.0
		draw_arc(center, r, 0, TAU, 48, Color(0, 0, 0, 0.35), 14.0, true)
		var c := Color("8a8f98") if exhausted else UI.YELLOW
		draw_arc(center, r, -PI / 2, -PI / 2 + TAU * stamina, 48, c, 10.0, true)
