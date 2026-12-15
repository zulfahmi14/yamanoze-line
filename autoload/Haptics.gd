extends Node
## All vibration goes through here, and it is always gentle.
## Never call Input.vibrate_handheld anywhere else (a test checks this).

enum Mode { OFF, SOFT, NORMAL }

const MAX_AMPLITUDE := 0.4
const MAX_DURATION_MS := 60
const MIN_INTERVAL_MS := 300

## kind -> [duration_ms, amplitude] for SOFT mode.
const PATTERNS := {
	"ui": [8, 0.12],
	"joint": [12, 0.15],
	"danger": [20, 0.25],
	"push": [25, 0.28],
	"fall": [40, 0.35],
}

var _last_ms := -100000


func pulse(kind: String) -> void:
	var mode: int = int(GameState.settings.haptics)
	if mode == Mode.OFF or not PATTERNS.has(kind):
		return
	var now := Time.get_ticks_msec()
	if now - _last_ms < MIN_INTERVAL_MS:
		return
	_last_ms = now
	var p: Array = shape(kind, mode)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(p[0], p[1])


## Returns [duration_ms, amplitude] after applying the mode and the gentle limits.
static func shape(kind: String, mode: int) -> Array:
	var base: Array = PATTERNS[kind]
	var ms := float(base[0])
	var amp := float(base[1])
	if mode == Mode.NORMAL:
		ms *= 1.3
		amp *= 1.5
	# iOS cannot control amplitude: keep it extra short so it still feels soft.
	if OS.get_name() == "iOS":
		ms = minf(ms, 10.0)
	return [int(minf(ms, MAX_DURATION_MS)), minf(amp, MAX_AMPLITUDE)]
