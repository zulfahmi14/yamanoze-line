class_name KakekomiLevel
extends RefCounted
## One run of Kakekomi!: from the station entrance to the train door.
## Distance `s` runs forward along the course (m). Three lanes: -1 (left), 0, +1 (right).
##
## segments (sorted by s0), Dictionaries:
##   {kind:"outdoor",  s0, s1}                         street in front of the station (rain falls here)
##   {kind:"gate",     s0, s1, broken:[lanes]}         ticket gates at s0, walk through!
##   {kind:"stairs",   s0, s1, rise, ok:[lanes]}       arrows: walk in `ok` lanes, others come against you
##   {kind:"escalator",s0, s1, rise}                   lane -1 stand (rest), lane +1 walk, lane 0 divider
##   {kind:"branch",   s0, s1, correct:lane, sign:{}}  platform split: take the `correct` side
##   {kind:"platform", s0, s1}                         train on the right, yellow tactile line on lane +1
##
## obstacles, Dictionaries (see KakekomiLevels for the helpers that make them):
##   kind: walker | phone | group | suitcase | stroller | elder | trolley | bag | puddle | rider | staff
##   s: position at t = 0   lane: float lane   v: m/s (+ = same way as you, - = coming at you)
##   from/until: only exists between these distances   loop: wraps between from/until (escalators)
##   drift_to + drift_gap: phone walkers step into another lane when you are drift_gap metres behind
##   cross_gap: trolleys start crossing when you are cross_gap metres away

const LANE_W := 1.3

var number := 1
var station := {"ja": "", "en": ""}
var train_key := "TRAIN_LOCAL"
var title_key := ""
var tip_key := ""
var difficulty := 1
var theme := "morning"  # morning | underground | river | rain | rush
var time_limit := 30.0  # seconds until the doors start to close
var length := 100.0  # distance to the train door
var wet := false  # rain: slippery floor, slower lane changes
var crowd := 0.3  # visual crowd on the platform/train (0..1)
var segments: Array = []
var obstacles: Array = []


func station_name() -> String:
	var lang: String = TranslationServer.get_locale().substr(0, 2)
	return str(station.get(lang, station.get("en", "")))


func segment_at(s: float) -> Dictionary:
	for g in segments:
		if s >= g.s0 and s < g.s1:
			return g
	return {}


func kind_at(s: float) -> String:
	var g := segment_at(s)
	return str(g.get("kind", "corridor"))


## Floor height at distance s (stairs and escalators go up or down).
func height_at(s: float) -> float:
	var y := 0.0
	for g in segments:
		if not g.has("rise"):
			continue
		if s >= g.s1:
			y += g.rise
		elif s > g.s0:
			y += g.rise * (s - g.s0) / (g.s1 - g.s0)
	return y


## Walls you cannot run through: escalator divider, the pillar of a branch, broken gates.
func blocked(lane: int, s: float) -> bool:
	for g in segments:
		match str(g.kind):
			"escalator":
				if lane == 0 and s >= g.s0 - 0.6 and s < g.s1:
					return true
			"branch":
				if lane == 0 and s >= g.s0 and s < g.s1:
					return true
			"gate":
				if lane in g.get("broken", []) and s >= g.s0 - 0.3 and s < g.s0 + 1.2:
					return true
	return false


func first(kind: String) -> Dictionary:
	for g in segments:
		if g.kind == kind:
			return g
	return {}


func has_kind(kind: String) -> bool:
	return not first(kind).is_empty()
