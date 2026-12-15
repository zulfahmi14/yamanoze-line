extends Node
## Tsurikawa! - keep your balance on a swaying train. Portrait, one hand.
## Layout (top to bottom): rails ahead (25%) | LED board | 3D car | balance HUD + HOLD (thumb zone)

enum State { INTRO, CALIBRATE, PLAYING, FALLING, RESULT }

const GAME_ID := "tsurikawa"
const TOP_VIEW := 0.25
const LED_H := 0.075
const BOTTOM_H := 0.2

var level_number := 1
var level: LevelData
var sim: TsurikawaSim
var state := State.INTRO

var world: TrainWorld
var hud: CanvasLayer
var track: TrackView
var led_label: Label
var route_bar: RouteBar
var meter: Meter
var hold_button: Button
var hint_label: Label
var vignette: ColorRect
var overlay: Control
var sorry_label: Label

var _hold_pressed := false
var _led_timer := 0.0
var _led_index := 0
var _heartbeat_timer := 0.0
var _last_joint_t := -1.0
var _started_events := {}
var _shown_track_hint := false
var _hint_time := 0.0
var _drag_start := Vector2.ZERO
var _dragging := false
var _paused := false
var _vis_t := 0.0
var _hud_root: Control


func _ready() -> void:
	level_number = int(SceneRouter.params.get("level", 1))
	level = TsurikawaLevels.get_level(level_number)
	sim = TsurikawaSim.new(level, randi())
	AudioManager.stop_music()
	world = TrainWorld.new()
	add_child(world)
	world.build(level, GameState.avatar_colors(), sim.motion)
	_build_hud()
	track.attach(world)
	world.set_next_station("次は %s\nNext  %s" % [level.to_station.get("ja", ""), level.to_station.get("en", "")])
	_show_intro()


# ================================================================== HUD

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = get_tree().root.theme  # CanvasLayer does not pass the window theme down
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
	float d = length(uv * vec2(1.0, 0.75));
	COLOR = vec4(0.85, 0.08, 0.08, smoothstep(0.25, 0.62, d) * amount);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	vignette.material = mat
	root.add_child(vignette)

	# --- top: rails ahead through the driver's window
	track = TrackView.new()
	track.anchor_right = 1.0
	track.anchor_bottom = TOP_VIEW
	track.motion = sim.motion
	track.preview_sec = level.track_preview_sec
	track.scenery = level.scenery
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(track)

	# --- LED board under it
	var led := ColorRect.new()
	led.color = UI.LED_BG
	led.anchor_top = TOP_VIEW
	led.anchor_right = 1.0
	led.anchor_bottom = TOP_VIEW + LED_H
	led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(led)
	led_label = UI.led_label("", 34)
	led_label.anchor_right = 1.0
	led_label.anchor_bottom = 0.62
	led_label.offset_left = 24
	led_label.offset_right = -24
	led_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	led_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	led.add_child(led_label)
	route_bar = RouteBar.new()
	route_bar.anchor_top = 0.62
	route_bar.anchor_right = 1.0
	route_bar.anchor_bottom = 1.0
	route_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	led.add_child(route_bar)

	# --- hint text in the middle (fades)
	hint_label = UI.label("", 30, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	hint_label.anchor_top = TOP_VIEW + LED_H + 0.02
	hint_label.anchor_right = 1.0
	hint_label.anchor_bottom = TOP_VIEW + LED_H + 0.12
	hint_label.offset_left = 30
	hint_label.offset_right = -30
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint_label.add_theme_constant_override("outline_size", 10)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)

	sorry_label = UI.label(tr("RESULT_SORRY"), 64, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	sorry_label.anchor_top = 0.45
	sorry_label.anchor_right = 1.0
	sorry_label.anchor_bottom = 0.55
	sorry_label.add_theme_color_override("font_outline_color", UI.RED)
	sorry_label.add_theme_constant_override("outline_size", 16)
	sorry_label.visible = false
	sorry_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sorry_label)

	# --- bottom: thumb zone
	var bottom := PanelContainer.new()
	bottom.anchor_top = 1.0 - BOTTOM_H
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	var sb := UI.box(Color(0.06, 0.08, 0.1, 0.88), 0)
	sb.corner_radius_top_left = 28
	sb.corner_radius_top_right = 28
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 26
	bottom.add_theme_stylebox_override("panel", sb)
	root.add_child(bottom)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	bottom.add_child(col)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	col.add_child(top_row)
	meter = Meter.new()
	meter.custom_minimum_size = Vector2(0, 74)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.pitch_enabled = level.pitch_enabled
	meter.strap_enabled = level.strap_enabled
	top_row.add_child(meter)
	var pause := UI.button("II", _toggle_pause, "secondary", 74)
	pause.custom_minimum_size.x = 84
	pause.process_mode = Node.PROCESS_MODE_ALWAYS
	top_row.add_child(pause)
	hold_button = Button.new()
	hold_button.text = tr("HOLD")
	hold_button.custom_minimum_size = Vector2(0, 118)
	hold_button.focus_mode = Control.FOCUS_NONE
	hold_button.add_theme_stylebox_override("normal", UI.box(UI.GREEN, 26))
	hold_button.add_theme_stylebox_override("hover", UI.box(UI.GREEN, 26))
	hold_button.add_theme_stylebox_override("pressed", UI.box(UI.YELLOW.darkened(0.1), 26))
	hold_button.add_theme_stylebox_override("disabled", UI.box(Color("3a4148"), 26))
	hold_button.add_theme_font_size_override("font_size", 40)
	hold_button.button_down.connect(func(): _hold_pressed = true)
	hold_button.button_up.connect(func(): _hold_pressed = false)
	if not level.strap_enabled:
		hold_button.disabled = true
		hold_button.text = ""
		hold_button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	col.add_child(hold_button)


# ================================================================== flow

func _show_intro() -> void:
	state = State.INTRO
	var from := level.station_name(level.from_station)
	var to := level.station_name(level.to_station)
	led_label.text = "%s → %s  %s" % [from, to, tr(level.train_type_key)]
	route_bar.from_name = from
	route_bar.to_name = to
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var badge := UI.led_label("%s → %s" % [from, to], 34, UI.LED_ORANGE)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.clip_text = false
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var led_bg := PanelContainer.new()
	led_bg.add_theme_stylebox_override("panel", UI.box(UI.LED_BG, 14))
	led_bg.add_child(badge)
	v.add_child(led_bg)
	v.add_child(UI.label("%s  ·  %s  ·  %s" % [tr("LEVEL_FMT") % level.number, tr(level.train_type_key),
		tr("SEC_FMT") % int(level.duration)], 26, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.title_key), 44, UI.GREEN_DARK, true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(tr(level.tip_key), 28, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	var best := GameState.get_stars(GAME_ID, level.number)
	var stars := UI.label(UI.stars_text(best), 40, UI.YELLOW.darkened(0.15), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(stars)
	for k in ["STAR1_DESC", "STAR2_DESC", "STAR3_DESC"]:
		v.add_child(UI.label("★ " + tr(k), 22, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.button(tr("INTRO_START"), _start_calibration, "primary", 110))
	v.add_child(UI.button(tr("BACK"), _go_levels, "ghost", 70))


func _start_calibration() -> void:
	_clear_overlay()
	state = State.CALIBRATE
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	var icon := DrawIcon.make("train", 140, UI.GREEN, UI.YELLOW)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	v.add_child(UI.label(tr("CALIB_TITLE"), 36, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 24)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UI.box(Color("d5dbe0"), 12))
	bar.add_theme_stylebox_override("fill", UI.box(UI.GREEN, 12))
	v.add_child(bar)
	v.add_child(UI.label(tr("CALIB_DESC"), 26, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	TiltInput.start_calibration()
	TiltInput.reset_filter()
	var tw := create_tween()
	tw.tween_property(bar, "value", 100.0, TiltInput.CALIBRATION_SEC + 0.1)
	await tw.finished
	_clear_overlay()
	_depart()


func _depart() -> void:
	AudioManager.play_sfx("depart")
	AudioManager.play_loop("train", -30.0)
	Haptics.pulse("ui")
	_flash_hint(tr("DEPART"), 1.5)
	state = State.PLAYING
	if level.number == 1:
		await get_tree().create_timer(1.6).timeout
		var how := tr("HINT_TILT")
		match TiltInput.mode_name():
			"keyboard":
				how = tr("HINT_KEYBOARD")
			"touch":
				how = tr("HINT_TOUCH")
		_flash_hint(how, 4.0)


func _process(delta: float) -> void:
	_update_hint(delta)
	if state == State.PLAYING and not _paused:
		_play_step(delta)
	elif state in [State.INTRO, State.CALIBRATE]:
		world.update_world(delta, Vector2.ZERO, 0.0, 0.0)
		world.player.update_arms(0.0, false, delta)
		world.player.set_lean(Vector2.ZERO)
	elif state == State.FALLING:
		_vis_t += delta * 0.6
		world.update_world(delta, sim.last_push * 0.3, _vis_t, 0.0)
	_update_led(delta)


func _play_step(delta: float) -> void:
	var input := TiltInput.get_value(delta)
	sim.want_hold = _hold_pressed or Input.is_physical_key_pressed(KEY_SPACE)
	var prev_t := sim.t
	sim.step(delta, input)
	var push := sim.last_push
	var speed := world.speed_factor(sim.t, level.duration)
	var joint := sim.motion.joint_push(sim.t)
	_vis_t = sim.t
	world.update_world(delta, push, sim.t, joint)
	world.player.set_lean(sim.model.theta)
	world.player.update_arms(sim.model.danger(), sim.is_holding(), delta)
	track.t = sim.t
	track.sway = push.x
	route_bar.progress = sim.progress()
	meter.theta = sim.model.theta
	meter.fall_angle = sim.model.fall_angle
	meter.stamina = sim.stamina
	meter.exhausted = sim.exhausted
	meter.holding = sim.is_holding()
	hold_button.disabled = not level.strap_enabled
	(vignette.material as ShaderMaterial).set_shader_parameter("amount",
		smoothstep(0.55, 1.0, sim.model.danger()) * 0.9)
	AudioManager.set_loop_volume(lerpf(-24.0, -8.0, speed), lerpf(0.8, 1.05, speed))

	# rail joints: sound + gentle haptics
	for tj in sim.motion.joint_times(prev_t, sim.t):
		AudioManager.play_sfx("joint", -6.0, randf_range(0.95, 1.05))
		Haptics.pulse("joint")
	# events starting / approaching
	for i in level.events.size():
		var e: Dictionary = level.events[i]
		var warn_key := "w%d" % i
		if not _started_events.has(warn_key) and sim.t >= e.t - level.track_preview_sec:
			_started_events[warn_key] = true
			if int(e.type) in [LevelData.Ev.CURVE, LevelData.Ev.EMERGENCY]:
				AudioManager.play_sfx("warning", -8.0)
			if int(e.type) == LevelData.Ev.CURVE and level.number <= 2 and not _shown_track_hint:
				_shown_track_hint = true
				_flash_hint(tr("HINT_TRACK"), 3.0)
		if not _started_events.has(i) and sim.t >= e.t:
			_started_events[i] = true
			match int(e.type):
				LevelData.Ev.EXPRESS:
					AudioManager.play_sfx("whoosh")
				LevelData.Ev.PUSH:
					AudioManager.play_sfx("bump")
					Haptics.pulse("push")
				LevelData.Ev.EMERGENCY:
					AudioManager.play_sfx("fall", -6.0, 0.6)
					Haptics.pulse("push")
	# neighbour who bumps into you
	var push_dir := 0.0
	var push_amount := 0.0
	for e in level.events:
		if int(e.type) == LevelData.Ev.PUSH and sim.t > e.t - 3.0 and sim.t < e.t + e.len + 1.0:
			push_dir = e.dir
			var u: float = (sim.t - e.t) / e.len
			push_amount = sin(PI * clampf(u, 0.0, 1.0)) if u > 0.0 and u < 1.0 else 0.0
	world.update_pusher(push_dir, push_amount, delta)

	# danger: heartbeat + soft pulse
	if sim.model.danger() > TsurikawaSim.DANGER_ZONE:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			_heartbeat_timer = 0.7
			AudioManager.play_sfx("heartbeat", -2.0)
			Haptics.pulse("danger")
	else:
		_heartbeat_timer = 0.0

	if sim.finished:
		if sim.cleared:
			_on_clear()
		else:
			_on_fall()


func _on_fall() -> void:
	state = State.FALLING
	AudioManager.play_sfx("fall")
	Haptics.pulse("fall")
	world.player.fall(sim.model.theta)
	sorry_label.visible = true
	sorry_label.scale = Vector2.ONE * 0.6
	sorry_label.pivot_offset = sorry_label.size * 0.5
	create_tween().tween_property(sorry_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	# short slow motion
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.35, true, false, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.1).timeout
	AudioManager.set_loop_volume(-30.0, 0.7)
	_show_result()


func _on_clear() -> void:
	state = State.RESULT
	AudioManager.play_sfx("chime")
	await get_tree().create_timer(1.0).timeout
	AudioManager.play_sfx("door")
	AudioManager.stop_loop()
	_show_result()


func _show_result() -> void:
	state = State.RESULT
	(vignette.material as ShaderMaterial).set_shader_parameter("amount", 0.0)
	sorry_label.visible = false
	AudioManager.stop_loop()
	var stars := sim.stars()
	var new_best := GameState.set_stars(GAME_ID, level.number, stars)
	var card := _overlay_card()
	var v: VBoxContainer = card.get_meta("col")
	if sim.cleared:
		AudioManager.play_sfx("clear")
	v.add_child(UI.label(tr("RESULT_CLEAR") if sim.cleared else tr("RESULT_FAIL"), 56,
		UI.GREEN_DARK if sim.cleared else UI.RED, true, HORIZONTAL_ALIGNMENT_CENTER))
	var star_label := UI.label(UI.stars_text(0), 80, UI.YELLOW.darkened(0.15), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(star_label)
	v.add_child(UI.label(tr("RESULT_STABILITY") % int(round(sim.average_stability() * 100.0)), 30,
		UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER))
	if not sim.cleared:
		v.add_child(UI.label("%d%%" % int(sim.progress() * 100.0) + "  " +
			"%s → %s" % [route_bar.from_name, route_bar.to_name], 24, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	var best_label := UI.label(tr("RESULT_NEW_BEST") if new_best else " ", 30, UI.GREEN, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(best_label)
	if sim.cleared and level.number < TsurikawaLevels.COUNT:
		v.add_child(UI.button(tr("RESULT_NEXT"), func(): _goto_level(level.number + 1), "primary", 108))
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "secondary", 96))
	else:
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "primary", 108))
	v.add_child(UI.button(tr("RESULT_LEVELS"), _go_levels, "ghost", 80))
	for i in stars:
		await get_tree().create_timer(0.35).timeout
		star_label.text = UI.stars_text(i + 1)
		AudioManager.play_sfx("star", 0.0, 1.0 + i * 0.12)
		Haptics.pulse("ui")


func _goto_level(n: int) -> void:
	SceneRouter.go("res://minigames/tsurikawa/TsurikawaGame.tscn", {"level": n})


func _go_levels() -> void:
	AudioManager.stop_loop()
	SceneRouter.go("res://minigames/tsurikawa/LevelSelect.tscn")


# ================================================================== pause

func _toggle_pause() -> void:
	if state != State.PLAYING:
		return
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		_hold_pressed = false
		var card := _overlay_card()
		var v: VBoxContainer = card.get_meta("col")
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(UI.label(tr("PAUSE"), 48, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.button(tr("RESUME"), _toggle_pause, "primary", 108))
		v.add_child(UI.button(tr("RECALIBRATE"), func():
			TiltInput.start_calibration()
			_toggle_pause(), "secondary", 96))
		v.add_child(UI.button(tr("RETRY"), func(): _goto_level(level.number), "secondary", 96))
		v.add_child(UI.button(tr("EXIT_TO_MENU"), _go_levels, "secondary", 96))
		_guard_buttons(v)
		AudioManager.set_loop_volume(-40.0)
	else:
		_clear_overlay()


## Android back button: pause / resume while playing, otherwise back to the level list.
func on_back() -> void:
	if state == State.PLAYING:
		_toggle_pause()
	elif state != State.FALLING:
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


# ================================================================== input (touch fallback)

func _unhandled_input(event: InputEvent) -> void:
	if TiltInput.has_sensor or state != State.PLAYING:
		return
	if event is InputEventScreenTouch:
		_dragging = event.pressed
		_drag_start = event.position
		TiltInput.touch_active = event.pressed
		if not event.pressed:
			TiltInput.touch_value = 0.0
	elif event is InputEventScreenDrag and _dragging:
		TiltInput.touch_value = clampf((event.position.x - _drag_start.x) / 180.0, -1.0, 1.0)


# ================================================================== LED + hints

func _update_led(delta: float) -> void:
	if state != State.PLAYING:
		return
	var e := sim.motion.upcoming_event(sim.t, level.track_preview_sec)
	if not e.is_empty() and int(e.type) != LevelData.Ev.PUSH:
		var key := "LED_EXPRESS"
		match int(e.type):
			LevelData.Ev.CURVE:
				key = "LED_CURVE_R" if -float(e.dir) > 0 else "LED_CURVE_L"
			LevelData.Ev.BRAKE:
				key = "LED_BRAKE"
			LevelData.Ev.EMERGENCY:
				key = "LED_EMERGENCY"
			LevelData.Ev.WIND:
				key = ""
		if key != "":
			var blink := int(Time.get_ticks_msec() / 350) % 2 == 0
			led_label.text = _led_text(key, "")
			led_label.add_theme_color_override("font_color", UI.LED_ORANGE if blink else Color("ff5a3c"))
			return
	led_label.add_theme_color_override("font_color", UI.LED_GREEN if _led_index % 2 == 0 else UI.LED_ORANGE)
	_led_timer -= delta
	if _led_timer <= 0.0:
		_led_timer = 3.0
		_led_index += 1
	var arriving := level.duration - sim.t < TrainMotion.ARRIVE_SEC + 2.0
	var key2 := "LED_ARRIVING" if arriving else ("LED_NEXT" if _led_index % 2 == 0 else "LED_FOR")
	var st := level.to_station
	led_label.text = _led_text(key2, "", st)


## LED boards alternate Japanese and English, like the real ones.
func _led_text(key: String, _arg: String, station := {}) -> String:
	var lang := "ja" if (_led_index % 2 == 0) else "en"
	var tobj := TranslationServer.get_translation_object(lang)
	var text := String(tobj.get_message(key)) if tobj else tr(key)
	if text == "":
		text = tr(key)
	if text.contains("%s"):
		var st_name := str(station.get(lang, station.get("en", ""))) if not station.is_empty() else ""
		text = text % st_name
	return text


func _flash_hint(text: String, seconds: float) -> void:
	hint_label.text = text
	_hint_time = seconds
	hint_label.modulate.a = 1.0


func _update_hint(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		hint_label.modulate.a = clampf(_hint_time / 0.5, 0.0, 1.0)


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
	card.anchor_top = 0.2
	card.anchor_bottom = 0.97
	var sb := UI.box(UI.BG, 32)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 36
	sb.content_margin_bottom = 30
	card.add_theme_stylebox_override("panel", sb)
	overlay.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_END
	card.add_child(v)
	card.set_meta("col", v)
	return card


func _clear_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null


# ================================================================== small drawn widgets

class Meter extends Control:
	## Balance meter: dot slides with your lean; red ends = danger. Stamina bar for the strap.
	var theta := Vector2.ZERO
	var fall_angle := 0.6
	var stamina := 1.0
	var exhausted := false
	var holding := false
	var pitch_enabled := false
	var strap_enabled := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var bar_h := 26.0
		var y := 8.0
		var r := Rect2(0, y, w, bar_h)
		draw_rect(r, Color("2b3138"))
		var dz := w * 0.5 * TsurikawaSim.DANGER_ZONE
		draw_rect(Rect2(0, y, w * 0.5 - dz, bar_h), Color("7a2a26"))
		draw_rect(Rect2(w * 0.5 + dz, y, w * 0.5 - dz, bar_h), Color("7a2a26"))
		draw_rect(Rect2(w * 0.5 - 2, y - 4, 4, bar_h + 8), Color.WHITE)
		var fx := clampf(theta.x / fall_angle, -1.0, 1.0)
		var danger := theta.length() / fall_angle
		var col := UI.LED_GREEN if danger < TsurikawaSim.DANGER_ZONE else Color("ff5a3c")
		var dot := Vector2(w * 0.5 + fx * w * 0.5, y + bar_h * 0.5)
		if pitch_enabled:
			dot.y -= clampf(theta.y / fall_angle, -1.0, 1.0) * 14.0
		draw_circle(dot, 17.0, col)
		draw_circle(dot, 7.0, Color("101418"))
		if strap_enabled:
			var sy := y + bar_h + 14.0
			draw_rect(Rect2(0, sy, w, 12), Color("2b3138"))
			var sc := UI.YELLOW if not exhausted else Color("8a8f98")
			if holding:
				sc = UI.LED_GREEN
			draw_rect(Rect2(0, sy, w * stamina, 12), sc)


class RouteBar extends Control:
	## Mini route map in the LED board: from → to with the train moving along.
	var progress := 0.0
	var from_name := ""
	var to_name := ""

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var y := size.y * 0.5
		var x0 := w * 0.1
		var x1 := w * 0.9
		draw_line(Vector2(x0, y), Vector2(x1, y), Color("3d4750"), 6.0)
		draw_line(Vector2(x0, y), Vector2(lerpf(x0, x1, progress), y), UI.GREEN, 6.0)
		draw_circle(Vector2(x0, y), 9.0, Color.WHITE)
		draw_circle(Vector2(x1, y), 9.0, Color.WHITE)
		var tx := lerpf(x0, x1, progress)
		draw_rect(Rect2(tx - 16, y - 9, 32, 18), UI.LED_ORANGE)
		draw_rect(Rect2(tx + 6, y - 6, 8, 6), UI.LED_BG)
