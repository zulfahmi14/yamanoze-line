extends Node
## Reads phone tilt (portrait), filters and calibrates it, and returns a value in -1..1.
##   x = left/right (roll), positive = tilt right
##   y = forward/back (pitch), positive = tilt top edge away (forward)
## Fallbacks: keyboard (A/D, arrows, W/S) for desktop, and touch-drag for phones without sensors.

const FULL_TILT_DEG := 25.0  # small wrist turn = full input, comfortable with one hand
const DEADZONE_DEG := 2.0
const SMOOTHING := 0.2  # low-pass per 60 fps frame
const CALIBRATION_SEC := 1.0

var has_sensor := false
var neutral := Vector2.ZERO  # degrees
var raw_deg := Vector2.ZERO
var touch_value := 0.0  # set by the game while in touch mode
var touch_active := false

var _filtered := Vector2.ZERO
var _keyboard := Vector2.ZERO
var _calibrating := false
var _calib_sum := Vector2.ZERO
var _calib_n := 0
var _calib_time := 0.0


func _process(delta: float) -> void:
	var g := Input.get_gravity()
	if g.length() < 0.5:
		g = Input.get_accelerometer()
	if g.length() > 0.5:
		has_sensor = true
		raw_deg = gravity_to_angles(g)
	if _calibrating:
		_calib_sum += raw_deg
		_calib_n += 1
		_calib_time += delta
		if _calib_time >= CALIBRATION_SEC:
			_calibrating = false
			if _calib_n > 0:
				neutral = _calib_sum / _calib_n
	_update_keyboard(delta)


## Angle of the gravity vector relative to the device axes, independent of how upright
## the phone is held (so it also works lying down after calibration).
static func gravity_to_angles(g: Vector3) -> Vector2:
	var roll := rad_to_deg(atan2(g.x, sqrt(g.y * g.y + g.z * g.z)))
	var pitch := rad_to_deg(atan2(g.y, sqrt(g.x * g.x + g.z * g.z)))
	return Vector2(roll, pitch)


## Maps degrees away from neutral to -1..1 with deadzone and a soft curve.
static func shape_axis(deg: float, full_deg: float, deadzone: float) -> float:
	var a := absf(deg)
	if a <= deadzone:
		return 0.0
	var t := clampf((a - deadzone) / (full_deg - deadzone), 0.0, 1.0)
	t = pow(t, 1.25)  # gentle in the middle, strong at the edges
	return signf(deg) * t


func start_calibration() -> void:
	_calibrating = true
	_calib_sum = Vector2.ZERO
	_calib_n = 0
	_calib_time = 0.0
	if not has_sensor:
		_calibrating = false


func is_calibrating() -> bool:
	return _calibrating


func mode_name() -> String:
	if has_sensor:
		return "sensor"
	if OS.has_feature("mobile"):
		return "touch"
	return "keyboard"


func _update_keyboard(delta: float) -> void:
	var target := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		target.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		target.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		target.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		target.y -= 1.0
	# Ramp like a real wrist tilt instead of snapping.
	_keyboard = _keyboard.move_toward(target, delta * 3.5)


## Final input used by games.
func get_value(delta: float) -> Vector2:
	var target := Vector2.ZERO
	if has_sensor:
		var d := raw_deg - neutral
		target = Vector2(shape_axis(d.x, FULL_TILT_DEG, DEADZONE_DEG),
				shape_axis(d.y, FULL_TILT_DEG, DEADZONE_DEG))
	elif touch_active:
		target = Vector2(touch_value, 0.0)
	target += _keyboard
	var s := float(GameState.settings.sensitivity)
	target = (target * s).clamp(Vector2(-1, -1), Vector2(1, 1))
	if GameState.settings.invert:
		target.x = -target.x
	var k := 1.0 - pow(1.0 - SMOOTHING, delta * 60.0)
	_filtered = _filtered.lerp(target, k)
	return _filtered


func reset_filter() -> void:
	_filtered = Vector2.ZERO
	_keyboard = Vector2.ZERO
