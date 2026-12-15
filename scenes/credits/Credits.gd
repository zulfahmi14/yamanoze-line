extends Control
## Credits: shows assets/LICENSES.md so every open-source asset is credited in the game.


func _ready() -> void:
	var col := UI.screen(self)
	UI.header_stripe(col)
	col.add_child(UI.label(tr("CREDITS_TITLE"), 48, UI.GREEN_DARK, true))
	var text := RichTextLabel.new()
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 24)
	text.add_theme_color_override("default_color", UI.INK)
	text.text = _credits_text()
	col.add_child(text)
	col.add_child(UI.button(tr("BACK"), func(): SceneRouter.go("res://scenes/settings/Settings.tscn"), "primary", 100))


func _credits_text() -> String:
	return """yamanoze-line
Game design, code, 3D (built from primitives), sounds and music:
the yamanoze-line team (all sounds are synthesized from scratch, see tools/gen_audio.py).

Engine
Godot Engine (MIT License) - godotengine.org

Fonts (SIL Open Font License 1.1)
M PLUS Rounded 1c - The M+ Project Authors
DotGothic16 - The DotGothic16 Project Authors (Fontworks)

Inspired by rides on the Yamanote Line.
This is a fan-made game and is not affiliated with any railway company.
"""
