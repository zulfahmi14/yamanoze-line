class_name KakekomiLevels
extends RefCounted
## The 5 first stations of Kakekomi!. Station names are real place names on the line;
## the layouts are invented. People are placed where you MEET them when running at REF m/s,
## so their spot on screen does not depend on how fast they walk.

const COUNT := 5
const REF := 4.2  # reference running speed used to place people


static func get_level(n: int) -> KakekomiLevel:
	match n:
		1: return _lv1()
		2: return _lv2()
		3: return _lv3()
		4: return _lv4()
		5: return _lv5()
	return _lv1()


## Someone you meet at distance `at`, in `lane`, walking at v m/s (+ same way as you, - toward you).
static func p(kind: String, at: float, lane: float, v := 1.2, extra := {}) -> Dictionary:
	var d := {"kind": kind, "s": at - v * (at / REF), "lane": lane, "v": v}
	d.merge(extra)
	return d


## People standing (or walking) on an escalator: a looping stream.
static func riders(seg: Dictionary, lane: int, v: float, spacing: float, offset := 0.0) -> Array:
	var out := []
	var a: float = seg.s0 + 0.6
	var b: float = seg.s1 + 0.6
	var n := int((b - a) / spacing)
	for i in n:
		out.append({"kind": "rider", "s": a + offset + i * spacing, "lane": lane, "v": v,
			"from": a, "until": b, "loop": true})
	return out


## A stream of people coming against you in the wrong lanes of a staircase.
static func counterflow(seg: Dictionary, lanes: Array, spacing: float) -> Array:
	var out := []
	var at: float = seg.s0 - 2.0
	var i := 0
	while at < seg.s1 + 2.0:
		var ln: int = lanes[i % lanes.size()]
		out.append(p("walker", at, ln, -1.3, {"until": seg.s1 + 6.0, "from": seg.s0 - 14.0}))
		at += spacing
		i += 1
	return out


static func _lv1() -> KakekomiLevel:
	var L := KakekomiLevel.new()
	L.number = 1
	L.title_key = "KK_LV1_TITLE"
	L.tip_key = "KK_LV1_TIP"
	L.station = {"ja": "原宿", "en": "Harajuku"}
	L.difficulty = 1
	L.theme = "morning"
	L.length = 96.0
	L.time_limit = 32.0
	L.crowd = 0.2
	L.segments = [
		{"kind": "gate", "s0": 30.0, "s1": 31.2, "broken": []},
		{"kind": "stairs", "s0": 46.0, "s1": 58.0, "rise": -2.4, "ok": [-1, 0, 1]},
		{"kind": "platform", "s0": 62.0, "s1": 108.0},
	]
	L.obstacles = [
		p("walker", 12, 0, 1.2), p("walker", 20, -1, 1.1), p("walker", 24, 1, 1.0),
		p("walker", 38, 1, 1.2), p("walker", 52, 0, 1.0),
		p("walker", 70, -1, 1.2), p("walker", 80, 0, 1.0), p("walker", 88, -1, 0.9),
	]
	return L


static func _lv2() -> KakekomiLevel:
	var L := KakekomiLevel.new()
	L.number = 2
	L.title_key = "KK_LV2_TITLE"
	L.tip_key = "KK_LV2_TIP"
	L.station = {"ja": "新宿", "en": "Shinjuku"}
	L.difficulty = 2
	L.theme = "underground"
	L.length = 108.0
	L.time_limit = 34.0
	L.crowd = 0.35
	var stairs := {"kind": "stairs", "s0": 50.0, "s1": 64.0, "rise": -2.8, "ok": [-1, 0]}
	L.segments = [
		{"kind": "gate", "s0": 34.0, "s1": 35.2, "broken": [1]},
		stairs,
		{"kind": "platform", "s0": 68.0, "s1": 120.0},
	]
	L.obstacles = [
		p("walker", 10, 0, 1.2), p("phone", 18, -1, 0.8, {"drift_to": 0, "drift_gap": 6.0}),
		p("walker", 24, 1, 1.1), p("walker", 28, -1, -1.2),
		p("walker", 42, 0, 1.0), p("phone", 46, -1, 0.8),
		p("phone", 76, 0, 0.8, {"drift_to": -1, "drift_gap": 7.0}), p("walker", 84, -1, 0.9),
		p("walker", 92, 0, 1.1), p("phone", 100, -1, 0.7, {"drift_to": 0, "drift_gap": 6.0}),
	]
	L.obstacles.append_array(counterflow(stairs, [1], 2.6))
	return L


static func _lv3() -> KakekomiLevel:
	var L := KakekomiLevel.new()
	L.number = 3
	L.title_key = "KK_LV3_TITLE"
	L.tip_key = "KK_LV3_TIP"
	L.station = {"ja": "神田", "en": "Kanda"}
	L.difficulty = 3
	L.theme = "river"
	L.length = 120.0
	L.time_limit = 37.0
	L.crowd = 0.45
	var esc := {"kind": "escalator", "s0": 56.0, "s1": 72.0, "rise": 5.0}
	L.segments = [
		{"kind": "gate", "s0": 28.0, "s1": 29.2, "broken": [-1]},
		esc,
		{"kind": "platform", "s0": 76.0, "s1": 134.0},
	]
	L.obstacles = [
		p("walker", 10, 0, 1.2), p("phone", 18, 1, 0.8, {"drift_to": 0, "drift_gap": 6.0}),
		p("walker", 22, -1, 1.0),
		p("group", 38, 0.5, 1.0), p("suitcase", 48, -1, 0.9),
		p("stroller", 86, 0, 0.7), p("bag", 92, -1, 0.0), p("group", 100, 0.5, 1.0),
		p("walker", 108, -1, -1.1), p("elder", 116, 0, 0.6),
	]
	L.obstacles.append_array(riders(esc, -1, KakekomiSim.ESC_SPEED, 2.2))
	L.obstacles.append_array(riders(esc, 1, 3.0, 8.0, 3.0))
	return L


static func _lv4() -> KakekomiLevel:
	var L := KakekomiLevel.new()
	L.number = 4
	L.title_key = "KK_LV4_TITLE"
	L.tip_key = "KK_LV4_TIP"
	L.station = {"ja": "池袋", "en": "Ikebukuro"}
	L.difficulty = 4
	L.theme = "rain"
	L.wet = true
	L.length = 124.0
	L.time_limit = 38.0
	L.crowd = 0.5
	var stairs := {"kind": "stairs", "s0": 56.0, "s1": 70.0, "rise": 3.0, "ok": [0, 1]}
	L.segments = [
		{"kind": "outdoor", "s0": -10.0, "s1": 26.0},
		{"kind": "gate", "s0": 32.0, "s1": 33.2, "broken": [0]},
		stairs,
		{"kind": "platform", "s0": 74.0, "s1": 136.0},
	]
	L.obstacles = [
		p("umbrella", 6, 1, 1.0), p("puddle", 10, 0, 0.0), p("umbrella", 14, 0, 1.0),
		p("puddle", 18, -1, 0.0), p("umbrella", 22, 1, -1.1),
		p("trolley", 44, -1, 0.0, {"cross_gap": 13.0}), p("puddle", 50, 1, 0.0),
		p("walker", 64, 0, 0.8),
		p("umbrella", 84, 0, 1.0), p("puddle", 92, -1, 0.0),
		p("phone", 98, -1, 0.8, {"drift_to": 0, "drift_gap": 6.0}),
		p("trolley", 106, 1, 0.0, {"cross_gap": 12.0}), p("suitcase", 114, 0, 0.9),
	]
	L.obstacles.append_array(counterflow(stairs, [-1], 2.4))
	return L


static func _lv5() -> KakekomiLevel:
	var L := KakekomiLevel.new()
	L.number = 5
	L.title_key = "KK_LV5_TITLE"
	L.tip_key = "KK_LV5_TIP"
	L.station = {"ja": "渋谷", "en": "Shibuya"}
	L.train_key = "TRAIN_EXPRESS"
	L.difficulty = 5
	L.theme = "rush"
	L.length = 136.0
	L.time_limit = 40.0
	L.crowd = 0.85
	var esc := {"kind": "escalator", "s0": 60.0, "s1": 76.0, "rise": -6.0}
	L.segments = [
		{"kind": "gate", "s0": 32.0, "s1": 33.2, "broken": [1]},
		{"kind": "branch", "s0": 52.0, "s1": 57.0, "correct": -1,
			"left": {"ja": "急行", "en": "Express"}, "right": {"ja": "各停", "en": "Local"}},
		esc,
		{"kind": "platform", "s0": 80.0, "s1": 150.0},
	]
	L.obstacles = [
		p("walker", 8, 0, 1.2), p("walker", 12, -1, 1.0), p("group", 16, 0.5, 1.0),
		p("phone", 22, -1, 0.8, {"drift_to": 0, "drift_gap": 6.0}), p("walker", 26, 1, -1.2),
		p("walker", 36, 1, -1.2), p("group", 42, 0.5, 1.0), p("walker", 48, 0, 1.0),
		p("group", 88, 0.5, 1.0), p("phone", 95, -1, 0.8, {"drift_to": 0, "drift_gap": 6.0}),
		p("stroller", 102, 0, 0.7), p("walker", 110, 0, -1.1), p("group", 116, 0.5, 1.0),
		p("elder", 122, -1, 0.6), p("suitcase", 129, 0, 0.9),
	]
	L.obstacles.append_array(riders(esc, -1, KakekomiSim.ESC_SPEED, 2.0))
	L.obstacles.append_array(riders(esc, 1, 3.0, 7.0, 2.0))
	return L
