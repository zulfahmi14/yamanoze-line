extends Control
## HUB: every mini game is a "box" (like a station coin locker). 2 columns, scrolls vertically.


func _ready() -> void:
	AudioManager.play_music("menu")
	var col := UI.screen(self)
	UI.header_stripe(col)

	# Header: avatar + greeting
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var c := GameState.avatar_colors()
	head.add_child(DrawIcon.make("stickman", 110, c.shirt, c.tie))
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UI.label(tr("APP_TITLE"), 44, UI.GREEN_DARK, true))
	titles.add_child(UI.label(tr("HUB_GREETING") % GameState.profile.name, 26, UI.INK_SOFT))
	head.add_child(titles)
	col.add_child(head)

	col.add_child(UI.label(tr("HUB_PICK"), 28, UI.INK_SOFT, true))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	scroll.add_child(grid)
	for info in GameState.minigames:
		grid.add_child(_make_box(info))

	# Bottom row (thumb zone)
	col.add_child(UI.button(tr("HUB_SETTINGS"), func(): SceneRouter.go("res://scenes/settings/Settings.tscn"), "secondary", 96))


func _make_box(info: MiniGameInfo) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 330)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	var base := Color("d9a86c") if not info.locked else Color("c3c7cc")  # cardboard / grey
	var normal := UI.box(base, 20, 4, base.darkened(0.25))
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", UI.box(base.lightened(0.05), 20, 4, base.darkened(0.25)))
	b.add_theme_stylebox_override("pressed", UI.box(base.darkened(0.1), 20, 4, base.darkened(0.35)))
	b.add_theme_stylebox_override("disabled", normal)

	# Packing tape across the top of the box
	var tape := ColorRect.new()
	tape.color = Color(1, 1, 1, 0.35) if info.locked else Color("e8c58f")
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.anchor_left = 0.42
	tape.anchor_right = 0.58
	tape.anchor_bottom = 0.22
	b.add_child(tape)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 40
	v.offset_bottom = -16
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	b.add_child(v)

	var icon_kind := "lock" if info.locked else info.icon
	var icon := DrawIcon.make(icon_kind, 130, info.color if not info.locked else Color("7d848c"))
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var title := UI.label(tr(info.title_key), 32, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(title)
	var sub_text := tr(info.desc_key) if info.locked else \
			tr("STARS_FMT") % [GameState.total_stars(info.id), info.level_count * 3]
	var sub := UI.label(sub_text, 24, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sub)

	if info.locked:
		b.disabled = true
	else:
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			Haptics.pulse("ui")
			SceneRouter.go(info.scene_path, {"game": info.id}))
	return b
