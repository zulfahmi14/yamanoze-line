class_name TrackView
extends Control
## Top of the screen: the real 3D route ahead, seen from the driver's cab through the front window.
## Renders the same World3D as the car (SubViewport + its own camera), with the cab frame,
## a beginner arrow before curves and a red signal before emergency stops drawn on top.
## Visibility (haze) depends on the level's track_preview_sec: later levels show less ahead.

var motion: TrainMotion
var t := 0.0
var preview_sec := 3.0
var sway := 0.0
var scenery := "city"

var _container: SubViewportContainer
var _viewport: SubViewport
var _overlay: Overlay


func _ready() -> void:
	clip_contents = true
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_viewport)
	_overlay = Overlay.new()
	_overlay.view = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)


## Plug in the world's front camera. The SubViewport shares the main World3D.
func attach(world: TrainWorld) -> void:
	_viewport.world_3d = world.get_viewport().world_3d
	var cam := world.front_camera
	if cam.get_parent():
		cam.get_parent().remove_child(cam)
	_viewport.add_child(cam)
	cam.current = true
	# Own environment: same sky, plus haze at the preview distance.
	var we := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	for c in world.get_children():
		if c is WorldEnvironment:
			we = c
	if we:
		var env: Environment = we.environment.duplicate()
		var visible_m := preview_sec * TrackPath.SPEED * 2.2
		env.fog_enabled = true
		env.fog_density = 0.9 / visible_m
		env.fog_sky_affect = 0.3
		cam.environment = env


func _process(_delta: float) -> void:
	_overlay.queue_redraw()


class Overlay extends Control:
	var view: TrackView

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if view.motion:
			_draw_curve_arrow(w, h)
			_draw_emergency(w, h)
		_draw_cab_frame(w, h)

	func _draw_curve_arrow(w: float, h: float) -> void:
		## Big friendly arrow when a curve is coming (the rails already show it; this helps beginners).
		var e := view.motion.upcoming_event(view.t, view.preview_sec)
		if e.is_empty() or int(e.type) != LevelData.Ev.CURVE or view.motion.level.number > 3:
			return
		var bend := -float(e.dir)  # rails bend opposite to the push
		var c := Vector2(w * 0.5 + bend * w * 0.3, h * 0.3)
		var s := h * 0.1
		var col := Color(1, 0.65, 0.2, 0.85)
		draw_line(c + Vector2(-bend * s, s), c + Vector2(-bend * s, 0), col, s * 0.35, true)
		draw_line(c + Vector2(-bend * s, 0), c + Vector2(bend * s * 0.4, 0), col, s * 0.35, true)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(bend * s * 1.1, 0), c + Vector2(bend * s * 0.3, -s * 0.5), c + Vector2(bend * s * 0.3, s * 0.5)]), col)

	func _draw_emergency(w: float, h: float) -> void:
		for e in view.motion.level.events:
			if int(e.type) == LevelData.Ev.EMERGENCY and e.t - view.t < 2.0 and e.t > view.t - e.len:
				var blink := int(Time.get_ticks_msec() / 200) % 2 == 0
				draw_rect(Rect2(w * 0.78, h * 0.12, h * 0.16, h * 0.32), Color("1b1f24"))
				draw_circle(Vector2(w * 0.78 + h * 0.08, h * 0.2), h * 0.05, Color("ff3b30") if blink else Color("5a1a16"))
				draw_circle(Vector2(w * 0.78 + h * 0.08, h * 0.36), h * 0.05, Color("2a3a2a"))

	func _draw_cab_frame(w: float, h: float) -> void:
		## Frame of the driver's window, so it reads as part of the train, not a UI sticker.
		var frame := Color("2b3138")
		var t_px := h * 0.06
		draw_rect(Rect2(0, 0, w, t_px), frame)
		draw_rect(Rect2(0, h - t_px * 0.6, w, t_px * 0.6), frame)
		draw_rect(Rect2(0, 0, t_px, h), frame)
		draw_rect(Rect2(w - t_px, 0, t_px, h), frame)
		draw_rect(Rect2(w * 0.5 - t_px * 0.25, 0, t_px * 0.5, h), frame)
		for corner in [Vector2(t_px, t_px), Vector2(w - t_px, t_px)]:
			draw_circle(corner, t_px * 0.6, frame)
		# wiper resting at the bottom of the left pane
		draw_line(Vector2(w * 0.1, h * 0.93), Vector2(w * 0.3, h * 0.86), Color("1b1f24"), 3.0, true)
		# glass glare
		draw_line(Vector2(w * 0.62, h * 0.12), Vector2(w * 0.72, h * 0.42), Color(1, 1, 1, 0.1), w * 0.03)
