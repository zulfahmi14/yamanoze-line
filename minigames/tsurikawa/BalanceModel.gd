class_name BalanceModel
extends RefCounted
## The standing passenger: an inverted pendulum WITH his own sense of balance.
##   theta.x = sideways lean (+ = right), theta.y = forward lean (+ = forward), radians
##   alpha = G*sin(theta)            gravity pulls a lean further over
##         - M*tanh(theta / W)       his own legs pull him back upright (but only up to strength M)
##         - D*omega                 damping
##         + K*input + C*push + body_sway(t)
## With no push he always comes back upright by himself. A big push (curve, bump, brake)
## can be stronger than his legs: that is when the player has to help by tilting the phone.

const SUBSTEP := 1.0 / 120.0

var G := 1.4
var D := 2.6
var K := 6.0
var C := 1.0
var S := 0.12
var M := 1.6  # own balance strength (max restoring push of his legs)
var W := 0.12  # how quickly his legs react to a lean (radians)
var fall_angle := deg_to_rad(40.0)
var pitch_enabled := false

var theta := Vector2.ZERO
var omega := Vector2.ZERO
var holding := false
var fallen := false
var time := 0.0
var _phase := Vector4.ZERO


func _init(level: LevelData = null, seed_value := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_phase = Vector4(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	if level:
		G = level.gravity
		D = level.damping
		K = level.control
		C = level.push_gain
		S = level.body_sway
		M = level.balance_strength
		W = level.balance_width
		fall_angle = deg_to_rad(level.fall_angle_deg)
		pitch_enabled = level.pitch_enabled


func body_sway(t: float) -> Vector2:
	return S * Vector2(
		0.6 * sin(1.3 * t + _phase.x) + 0.4 * sin(2.9 * t + _phase.y),
		0.6 * sin(1.1 * t + _phase.z) + 0.4 * sin(2.3 * t + _phase.w))


func step(dt: float, input: Vector2, push: Vector2) -> void:
	if fallen:
		return
	var remaining := dt
	while remaining > 0.0:
		var h := minf(SUBSTEP, remaining)
		_substep(h, input, push)
		remaining -= h


func _substep(h: float, input: Vector2, push: Vector2) -> void:
	time += h
	var g := G
	var d := D
	var c := C
	var m := M
	if holding:
		# Holding a strap: much steadier.
		g *= 0.4
		d *= 1.5
		c *= 0.4
		m *= 1.5
	var sway := body_sway(time)
	var alpha := Vector2(
		g * sin(theta.x) - m * tanh(theta.x / W) - d * omega.x + K * input.x + c * push.x + sway.x,
		g * sin(theta.y) - m * tanh(theta.y / W) - d * omega.y + K * input.y + c * push.y + sway.y)
	if not pitch_enabled:
		alpha.y = 0.0
		omega.y = 0.0
		theta.y = 0.0
	omega += alpha * h
	theta += omega * h
	if theta.length() > fall_angle:
		fallen = true


func danger() -> float:
	## 0 = upright, 1 = falling.
	return clampf(theta.length() / fall_angle, 0.0, 1.0)


func stability() -> float:
	return 1.0 - danger()
