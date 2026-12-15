extends Control
## Choose a ride (level 1-5). Each card looks like a station sign: from → to.

const GAME_ID := "tsurikawa"


func _ready() -> void:
	AudioManager.play_music("menu")
	var col := UI.screen(self)
	UI.header_stripe(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(DrawIcon.make("strap", 96, UI.GREEN))
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UI.label(tr("GAME_TSURIKAWA"), 44, UI.GREEN_DARK, true))
	titles.add_child(UI.label(tr("STARS_FMT") % [GameState.total_stars(GAME_ID), TsurikawaLevels.COUNT * 3], 26, UI.INK_SOFT))
	head.add_child(titles)
	col.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 16)
	scroll.add_child(list)
	for n in range(1, TsurikawaLevels.COUNT + 1):
		list.add_child(_card(TsurikawaLevels.get_level(n)))

	col.add_child(UI.button(tr("BACK"), func(): SceneRouter.go("res://scenes/hub/Hub.tscn"), "secondary", 96))


func _card(L: LevelData) -> Control:
	var unlocked := GameState.is_level_unlocked(GAME_ID, L.number)
	var stars := GameState.get_stars(GAME_ID, L.number)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 176)
	b.focus_mode = Control.FOCUS_NONE
	var bg := UI.CARD if unlocked else Color("e1e4e7")
	b.add_theme_stylebox_override("normal", UI.box(bg, 20, 3, Color("d5dbe0")))
	b.add_theme_stylebox_override("hover", UI.box(bg, 20, 3, UI.GREEN))
	b.add_theme_stylebox_override("pressed", UI.box(Color("e7f5ec"), 20, 4, UI.GREEN))
	b.add_theme_stylebox_override("disabled", UI.box(bg, 20, 3, Color("d5dbe0")))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 20
	h.offset_right = -20
	h.offset_top = 14
	h.offset_bottom = -14
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	# Level number badge (LED style)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.LED_BG if unlocked else Color("8a8f98"), 16))
	badge.custom_minimum_size = Vector2(110, 0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var num := UI.led_label(str(L.number), 64, UI.LED_ORANGE if unlocked else Color("d5dbe0"))
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(num)
	h.add_child(badge)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var route := UI.label("%s → %s" % [L.station_name(L.from_station), L.station_name(L.to_station)], 28, UI.INK, true)
	v.add_child(route)
	v.add_child(UI.label("%s · %s" % [tr(L.title_key), tr(L.train_type_key)], 24, UI.INK_SOFT))
	if unlocked:
		v.add_child(UI.label("%s   %s %s" % [UI.stars_text(stars), tr("DIFFICULTY"), "■".repeat(L.difficulty) + "□".repeat(5 - L.difficulty)],
			26, UI.YELLOW.darkened(0.25), true))
	else:
		v.add_child(UI.label(tr("LEVEL_LOCKED"), 22, UI.INK_SOFT))
		b.disabled = true
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if unlocked:
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			Haptics.pulse("ui")
			SceneRouter.go("res://minigames/tsurikawa/TsurikawaGame.tscn", {"level": L.number}))
	return b
