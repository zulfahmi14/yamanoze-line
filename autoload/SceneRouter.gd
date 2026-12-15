extends CanvasLayer
## Scene changes with a "train doors closing / opening" transition.

const DOOR_COLOR := Color("c9d1d9")
const DOOR_EDGE := Color("1b9a5a")
const TIME := 0.22

var _left: ColorRect
var _right: ColorRect
var _busy := false
var params := {}  # data passed to the next scene (e.g. selected level)


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_left = _make_door()
	_right = _make_door()
	_layout(0.0)
	get_viewport().size_changed.connect(func(): _layout(_closed_amount))


var _closed_amount := 0.0


func _make_door() -> ColorRect:
	var door := ColorRect.new()
	door.color = DOOR_COLOR
	door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stripe := ColorRect.new()
	stripe.color = DOOR_EDGE
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.anchor_right = 1.0
	stripe.anchor_top = 0.55
	stripe.anchor_bottom = 0.57
	door.add_child(stripe)
	var window := ColorRect.new()
	window.color = Color("5b6b7c")
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.anchor_left = 0.2
	window.anchor_right = 0.8
	window.anchor_top = 0.18
	window.anchor_bottom = 0.45
	door.add_child(window)
	add_child(door)
	return door


func _layout(amount: float) -> void:
	_closed_amount = amount
	var size := get_viewport().get_visible_rect().size
	var w := size.x * 0.5
	_left.size = Vector2(w, size.y)
	_right.size = Vector2(w, size.y)
	_left.position = Vector2(-w + w * amount, 0)
	_right.position = Vector2(size.x - w * amount, 0)
	_left.visible = amount > 0.001
	_right.visible = amount > 0.001


## Android back button / Esc: the scene decides (pause a game, leave a menu).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


func back() -> void:
	if _busy:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.has_method("on_back"):
		scene.on_back()
		return
	var path := scene.scene_file_path
	if path.ends_with("Hub.tscn") or path.ends_with("Login.tscn") or path.ends_with("Boot.tscn"):
		get_tree().quit()
	else:
		go("res://scenes/hub/Hub.tscn")


func go(path: String, p: Dictionary = {}) -> void:
	if _busy:
		return
	_busy = true
	params = p
	get_tree().paused = false
	AudioManager.play_sfx("door")
	var tw := create_tween()
	tw.tween_method(_layout, 0.0, 1.0, TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().create_timer(0.08).timeout
	var tw2 := create_tween()
	tw2.tween_method(_layout, 1.0, 0.0, TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw2.finished
	_busy = false
