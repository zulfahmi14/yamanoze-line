class_name UI
extends RefCounted
## Shared look: colors, theme and small builders so every screen feels like the same station.

const BG := Color("f4f1ea")
const INK := Color("1f2933")
const INK_SOFT := Color("5f6b76")
const GREEN := Color("1b9a5a")
const GREEN_DARK := Color("12703f")
const YELLOW := Color("f2c230")
const RED := Color("d94a4a")
const LED_BG := Color("101418")
const LED_ORANGE := Color("ffa630")
const LED_GREEN := Color("5df29b")
const CARD := Color("ffffff")

const FONT_BOLD_PATH := "res://assets/fonts/MPLUSRounded1c-ExtraBold.ttf"
const FONT_LED_PATH := "res://assets/fonts/DotGothic16-Regular.ttf"

static var _bold: Font
static var _led: Font


static func bold_font() -> Font:
	if _bold == null:
		_bold = load(FONT_BOLD_PATH)
	return _bold


static func led_font() -> Font:
	if _led == null:
		_led = load(FONT_LED_PATH)
	return _led


static func box(color: Color, radius := 18, border := 0, border_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_color
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.anti_aliasing = true
	return sb


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 30
	t.set_color("font_color", "Label", INK)
	# Buttons: green, rounded, big enough for a thumb.
	t.set_stylebox("normal", "Button", box(GREEN))
	t.set_stylebox("hover", "Button", box(GREEN.lightened(0.08)))
	t.set_stylebox("pressed", "Button", box(GREEN_DARK))
	t.set_stylebox("disabled", "Button", box(Color("b8bec4")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", Color.WHITE)
	t.set_font("font", "Button", bold_font())
	t.set_font_size("font_size", "Button", 32)
	# Text input
	t.set_stylebox("normal", "LineEdit", box(CARD, 14, 3, Color("c9d1d9")))
	t.set_stylebox("focus", "LineEdit", box(CARD, 14, 3, GREEN))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color("9aa5b1"))
	t.set_font_size("font_size", "LineEdit", 34)
	# Slider
	var track := box(Color("d5dbe0"), 8)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	var fill := box(GREEN, 8)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _circle_texture(36, GREEN_DARK))
	t.set_icon("grabber_highlight", "HSlider", _circle_texture(40, GREEN_DARK))
	# CheckButton text
	t.set_color("font_color", "CheckButton", INK)
	t.set_color("font_pressed_color", "CheckButton", INK)
	t.set_color("font_hover_color", "CheckButton", INK)
	t.set_color("font_hover_pressed_color", "CheckButton", INK)
	t.set_color("font_focus_color", "CheckButton", INK)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(st, "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box(CARD, 24))
	return t


static func _circle_texture(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(size * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(color, a))
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ builders

static func label(text: String, size := 30, color := INK, bold := false,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func led_label(text: String, size := 30, color := LED_ORANGE) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", led_font())
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	return l


static func button(text: String, on_pressed: Callable, kind := "primary", height := 96) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_NONE
	match kind:
		"secondary":
			b.add_theme_stylebox_override("normal", box(CARD, 18, 3, GREEN))
			b.add_theme_stylebox_override("hover", box(Color("eef7f1"), 18, 3, GREEN))
			b.add_theme_stylebox_override("pressed", box(Color("d8efe1"), 18, 3, GREEN_DARK))
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(c, GREEN_DARK)
		"ghost":
			var e := box(Color(0, 0, 0, 0))
			b.add_theme_stylebox_override("normal", e)
			b.add_theme_stylebox_override("hover", e)
			b.add_theme_stylebox_override("pressed", box(Color(0, 0, 0, 0.06)))
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(c, INK_SOFT)
		"danger":
			b.add_theme_stylebox_override("normal", box(RED))
			b.add_theme_stylebox_override("hover", box(RED.lightened(0.1)))
			b.add_theme_stylebox_override("pressed", box(RED.darkened(0.2)))
	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		Haptics.pulse("ui")
		on_pressed.call())
	return b


static func screen(parent: Control, bg := BG) -> VBoxContainer:
	## Full-screen background + padded vertical column. Returns the column.
	parent.set_anchors_preset(Control.PRESET_FULL_RECT)
	var rect := ColorRect.new()
	rect.color = bg
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(rect)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 48)
	parent.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	margin.add_child(col)
	return col


static func spacer(min_height := 0, expand := true) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, min_height)
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func header_stripe(parent: Control) -> void:
	## Green + yellow line, like the side of the train.
	var s := ColorRect.new()
	s.color = GREEN
	s.custom_minimum_size = Vector2(0, 10)
	parent.add_child(s)
	var y := ColorRect.new()
	y.color = YELLOW
	y.custom_minimum_size = Vector2(0, 4)
	parent.add_child(y)


static func stars_text(n: int, total := 3) -> String:
	return "★".repeat(n) + "☆".repeat(maxi(total - n, 0))
