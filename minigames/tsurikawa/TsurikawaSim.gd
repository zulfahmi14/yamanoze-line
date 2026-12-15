class_name TsurikawaSim
extends RefCounted
## One ride: balance model + train motion + strap stamina + scoring.
## No nodes, so the game and the headless tests run exactly the same rules.

const DANGER_ZONE := 0.7
const STAMINA_DRAIN := 0.22  # per second while holding
const STAMINA_RECOVER := 0.12
const STAMINA_RESUME := 0.3  # after running out, must recover this much

var level: LevelData
var motion: TrainMotion
var model: BalanceModel
var t := 0.0
var stamina := 1.0
var exhausted := false
var want_hold := false
var finished := false
var cleared := false

var _stab_sum := 0.0
var _stab_time := 0.0
var ever_danger := false
var ever_exhausted := false
var last_push := Vector2.ZERO


func _init(p_level: LevelData, seed_value := 7) -> void:
	level = p_level
	motion = TrainMotion.new(level)
	model = BalanceModel.new(level, seed_value)


func is_holding() -> bool:
	return level.strap_enabled and want_hold and not exhausted and stamina > 0.0


func step(dt: float, input: Vector2) -> void:
	if finished:
		return
	var holding := is_holding()
	if holding:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * dt)
		if stamina <= 0.0:
			exhausted = true
			ever_exhausted = true
	else:
		stamina = minf(1.0, stamina + STAMINA_RECOVER * dt)
		if exhausted and stamina >= STAMINA_RESUME:
			exhausted = false
	model.holding = holding
	last_push = motion.push(t)
	model.step(dt, input, last_push)
	t += dt
	_stab_sum += model.stability() * dt
	_stab_time += dt
	if model.danger() >= DANGER_ZONE:
		ever_danger = true
	if model.fallen:
		finished = true
		cleared = false
	elif t >= level.duration:
		finished = true
		cleared = true


func progress() -> float:
	return clampf(t / level.duration, 0.0, 1.0)


func average_stability() -> float:
	return _stab_sum / _stab_time if _stab_time > 0.0 else 1.0


func stars() -> int:
	if not cleared:
		return 0
	var s := 1
	if average_stability() >= 0.7:
		s += 1
	if not ever_danger and not ever_exhausted:
		s += 1
	return s
