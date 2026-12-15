extends Control
## Login: choose language (日本語 / English), name and look. Saved locally on the phone.

var _name_edit: LineEdit
var _avatar := 0
var _avatar_buttons: Array[Button] = []
var _pending_name := ""


func _ready() -> void:
	_avatar = int(GameState.profile.avatar)
	_pending_name = str(GameState.profile.name)
	AudioManager.play_music("menu")
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_avatar_buttons.clear()
	var col := UI.screen(self)
	UI.header_stripe(col)
	var title := UI.label(tr("APP_TITLE"), 60, UI.GREEN_DARK, true, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(title)
	col.add_child(UI.label(tr("APP_SUBTITLE"), 28, UI.INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UI.spacer(10, true))

	# --- Language: switching re-builds the screen at once.
	col.add_child(UI.label("言語 / Language", 28, UI.INK_SOFT, true))
	var langs := HBoxContainer.new()
	langs.add_theme_constant_override("separation", 16)
	for pair in [["ja", "日本語"], ["en", "English"]]:
		var code: String = pair[0]
		var selected: bool = GameState.settings.language == code
		var b := UI.button(pair[1], func(): _set_language(code), "primary" if selected else "secondary", 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		langs.add_child(b)
	col.add_child(langs)

	# --- Name
	col.add_child(UI.label(tr("LOGIN_NAME"), 28, UI.INK_SOFT, true))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 12
	_name_edit.placeholder_text = tr("LOGIN_NAME_HINT")
	_name_edit.text = _pending_name
	_name_edit.custom_minimum_size = Vector2(0, 92)
	_name_edit.text_changed.connect(func(t): _pending_name = t)
	col.add_child(_name_edit)

	# --- Avatar (stick man colors)
	col.add_child(UI.label(tr("LOGIN_AVATAR"), 28, UI.INK_SOFT, true))
	var avatars := HBoxContainer.new()
	avatars.add_theme_constant_override("separation", 14)
	for i in GameState.AVATARS.size():
		var idx := i
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = i == _avatar
		var normal := UI.box(UI.CARD, 18, 3, Color("d5dbe0"))
		var chosen := UI.box(Color("e7f5ec"), 18, 5, UI.GREEN)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", normal)
		b.add_theme_stylebox_override("pressed", chosen)
		b.add_theme_stylebox_override("hover_pressed", chosen)
		var c: Dictionary = GameState.AVATARS[i]
		var icon := DrawIcon.make("stickman", 120, c.shirt, c.tie)
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(icon)
		b.pressed.connect(func(): _pick_avatar(idx))
		avatars.add_child(b)
		_avatar_buttons.append(b)
	col.add_child(avatars)

	col.add_child(UI.spacer(10, true))
	# Big button at the bottom, in reach of the thumb.
	col.add_child(UI.button(tr("LOGIN_BOARD"), _board, "primary", 120))


func _set_language(code: String) -> void:
	_pending_name = _name_edit.text
	GameState.set_language(code)
	_build()


func _pick_avatar(i: int) -> void:
	_avatar = i
	AudioManager.play_sfx("click")
	for j in _avatar_buttons.size():
		_avatar_buttons[j].set_pressed_no_signal(j == i)


func _board() -> void:
	var n := _name_edit.text.strip_edges()
	if n == "":
		n = tr("LOGIN_GUEST")
	GameState.profile.name = n
	GameState.profile.avatar = _avatar
	GameState.save_game()
	SceneRouter.go("res://scenes/hub/Hub.tscn")
