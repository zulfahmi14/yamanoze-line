extends Control
## Settings: language, tilt, vibration (soft by default), volume, profile, credits.

var _reset_armed := false


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var col := UI.screen(self)
	UI.header_stripe(col)
	col.add_child(UI.label(tr("SETTINGS_TITLE"), 48, UI.GREEN_DARK, true))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 18)
	scroll.add_child(list)

	# Language
	list.add_child(UI.label(tr("SET_LANGUAGE"), 28, UI.INK_SOFT, true))
	list.add_child(_choice_row([["ja", "日本語"], ["en", "English"]], GameState.settings.language,
		func(v): GameState.set_language(v); _build()))

	# Tilt
	list.add_child(UI.label(tr("SET_SENSITIVITY"), 28, UI.INK_SOFT, true))
	list.add_child(_slider(0.5, 2.0, float(GameState.settings.sensitivity), func(v):
		GameState.settings.sensitivity = v))
	list.add_child(UI.label(tr("SET_INVERT"), 28, UI.INK_SOFT, true))
	list.add_child(_choice_row([[false, tr("HAPTICS_OFF")], [true, tr("SET_ON")]], bool(GameState.settings.invert),
		func(v): GameState.settings.invert = v; GameState.save_game(); _build()))

	# Vibration (soft by default)
	list.add_child(UI.label(tr("SET_HAPTICS"), 28, UI.INK_SOFT, true))
	var hrow := _choice_row([[0, tr("HAPTICS_OFF")], [1, tr("HAPTICS_SOFT")], [2, tr("HAPTICS_NORMAL")]],
		int(GameState.settings.haptics), func(v): GameState.settings.haptics = v; GameState.save_game(); _build())
	var test := UI.button(tr("HAPTICS_TEST"), func(): Haptics.pulse("danger"), "secondary", 84)
	test.custom_minimum_size.x = 150
	hrow.add_child(test)
	list.add_child(hrow)

	# Norikae Dash!: relaxed planning (the clock never runs while you look at the map)
	list.add_child(UI.label(tr("SET_NORIKAE_RELAX"), 28, UI.INK_SOFT, true))
	list.add_child(_choice_row([[false, tr("HAPTICS_OFF")], [true, tr("SET_ON")]], bool(GameState.settings.norikae_relax),
		func(v): GameState.settings.norikae_relax = v; GameState.save_game(); _build()))

	# Volume
	list.add_child(UI.label(tr("SET_MUSIC"), 28, UI.INK_SOFT, true))
	list.add_child(_slider(0.0, 1.0, float(GameState.settings.music_volume), func(v):
		GameState.settings.music_volume = v; AudioManager.apply_volumes()))
	list.add_child(UI.label(tr("SET_SFX"), 28, UI.INK_SOFT, true))
	list.add_child(_slider(0.0, 1.0, float(GameState.settings.sfx_volume), func(v):
		GameState.settings.sfx_volume = v; AudioManager.apply_volumes()))

	list.add_child(UI.spacer(10, false))
	list.add_child(UI.button(tr("SET_PROFILE"), func(): SceneRouter.go("res://scenes/login/Login.tscn"), "secondary", 88))
	list.add_child(UI.button(tr("SET_CREDITS"), func(): SceneRouter.go("res://scenes/credits/Credits.tscn"), "secondary", 88))
	var reset := UI.button(tr("SET_RESET"), func(): pass, "ghost", 80)
	reset.pressed.connect(func():
		if _reset_armed:
			GameState.reset_all()
			SceneRouter.go("res://scenes/login/Login.tscn")
		else:
			_reset_armed = true
			reset.text = tr("SET_RESET_CONFIRM")
			reset.add_theme_color_override("font_color", UI.RED))
	list.add_child(reset)

	col.add_child(UI.button(tr("BACK"), func():
		GameState.save_game()
		SceneRouter.go("res://scenes/hub/Hub.tscn"), "primary", 100))


func _choice_row(options: Array, current, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for opt in options:
		var value = opt[0]
		var b := UI.button(str(opt[1]), func(): on_pick.call(value),
			"primary" if value == current else "secondary", 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	return row


func _slider(lo: float, hi: float, value: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(0, 56)
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(on_change)
	s.drag_ended.connect(func(_c): GameState.save_game())
	return s
