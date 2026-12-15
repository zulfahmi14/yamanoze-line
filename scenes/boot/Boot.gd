extends Control
## Splash: logo for a moment, then login (first time) or straight to the HUB.


func _ready() -> void:
	var col := UI.screen(self, UI.GREEN)
	col.add_child(UI.spacer())
	var icon := DrawIcon.make("strap", 220, UI.YELLOW)
	icon.line_color = UI.GREEN_DARK
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(icon)
	col.add_child(UI.label(tr("APP_TITLE"), 64, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UI.label(tr("APP_SUBTITLE"), 30, Color("d8efe1"), false, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UI.spacer())
	await get_tree().create_timer(0.9).timeout
	if GameState.has_profile():
		SceneRouter.go("res://scenes/hub/Hub.tscn")
	else:
		SceneRouter.go("res://scenes/login/Login.tscn")
