class_name NorikaeLevels
extends RefCounted
## The 5 mornings of Norikae Dash!. Station names are real places, lines are made up
## (NorikaeNetwork). Each morning has 3 variants: start time and the day's events.
## tests/run_tests.gd checks every variant: the route finder gets there on time, and the
## difficulty targets in docs/PLAN_NORIKAE.md §4 hold.

const COUNT := 5


static func get_level(n: int) -> NorikaeLevel:
	match n:
		1: return _lv1()
		2: return _lv2()
		3: return _lv3()
		4: return _lv4()
		5: return _lv5()
	return _lv1()


static func hm(h: int, m: int) -> int:
	return h * 60 + m


static func _lv1() -> NorikaeLevel:
	var L := NorikaeLevel.new()
	L.number = 1
	L.title_key = "NK_LV1_TITLE"
	L.tip_key = "NK_LV1_TIP"
	L.difficulty = 1
	L.theme = "city"
	L.home = "komazawa"
	L.office = "shibuya"
	L.office_walk = 6
	L.deadline = hm(8, 45)
	L.lines = ["G"]
	L.variants = [
		{"start": hm(8, 20), "events": []},
		{"start": hm(8, 21), "events": []},
		{"start": hm(8, 23), "events": []},
	]
	return L


static func _lv2() -> NorikaeLevel:
	var L := NorikaeLevel.new()
	L.number = 2
	L.title_key = "NK_LV2_TITLE"
	L.tip_key = "NK_LV2_TIP"
	L.difficulty = 2
	L.theme = "city"
	L.home = "yoga"
	L.office = "ebisu"
	L.office_walk = 4
	L.deadline = hm(8, 45)
	L.lines = ["G", "Y"]
	L.variants = [
		{"start": hm(8, 15), "events": []},
		{"start": hm(8, 16), "events": []},
		{"start": hm(8, 17), "events": []},
	]
	return L


static func _lv3() -> NorikaeLevel:
	var L := NorikaeLevel.new()
	L.number = 3
	L.title_key = "NK_LV3_TITLE"
	L.tip_key = "NK_LV3_TIP"
	L.difficulty = 3
	L.theme = "river"
	L.home = "mizonokuchi"
	L.office = "shinagawa"
	L.office_walk = 5
	L.deadline = hm(8, 50)
	L.lines = ["G", "R", "B", "Y"]
	L.cars = true
	var full := {"type": "full", "line": "G", "kind": "express", "at": "mizonokuchi", "from": hm(7, 50), "to": hm(8, 40)}
	L.variants = [
		{"start": hm(8, 16), "events": [full]},
		{"start": hm(8, 18), "events": [full]},
		{"start": hm(8, 21), "events": [full]},
	]
	return L


static func _lv4() -> NorikaeLevel:
	var L := NorikaeLevel.new()
	L.number = 4
	L.title_key = "NK_LV4_TITLE"
	L.tip_key = "NK_LV4_TIP"
	L.difficulty = 4
	L.theme = "rain"
	L.home = "saginuma"
	L.office = "tamachi"
	L.office_walk = 4
	L.deadline = hm(8, 50)
	L.lines = ["G", "R", "B", "Y"]
	L.cars = true
	L.clock_running = true
	L.variants = [
		{"start": hm(8, 10), "events": [
			{"type": "delay", "line": "R", "at": "futako", "from": hm(8, 10), "to": hm(8, 50), "min": 8, "announce": hm(8, 14)}]},
		{"start": hm(8, 8), "events": [
			{"type": "delay", "line": "B", "at": "oimachi", "from": hm(8, 5), "to": hm(8, 55), "min": 7, "announce": hm(8, 17)}]},
		{"start": hm(8, 8), "events": [
			{"type": "delay", "line": "R", "at": "jiyugaoka", "from": hm(8, 6), "to": hm(8, 51), "min": 6, "announce": hm(8, 15)},
			{"type": "full", "line": "G", "kind": "express", "at": "futako", "from": hm(7, 50), "to": hm(8, 40)}]},
	]
	return L


static func _lv5() -> NorikaeLevel:
	var L := NorikaeLevel.new()
	L.number = 5
	L.title_key = "NK_LV5_TITLE"
	L.tip_key = "NK_LV5_TIP"
	L.difficulty = 5
	L.theme = "rush"
	L.home = "kosugi"
	L.office = "shimbashi"
	L.office_walk = 3
	L.deadline = hm(8, 55)
	L.lines = ["G", "R", "B", "H", "Y"]
	L.cars = true
	L.clock_running = true
	var full := {"type": "full", "line": "H", "kind": "express", "at": "kosugi", "from": hm(7, 50), "to": hm(8, 30)}
	L.variants = [
		{"start": hm(8, 11), "events": [full,
			{"type": "suspend", "line": "R", "at": "jiyugaoka", "from": hm(7, 36), "to": hm(9, 6), "announce": hm(8, 14)}]},
		{"start": hm(8, 21), "events": [full,
			{"type": "delay", "line": "B", "at": "oimachi", "from": hm(8, 19), "to": hm(9, 9), "min": 8, "announce": hm(8, 28)}]},
		{"start": hm(8, 17), "events": [full,
			{"type": "delay", "line": "R", "at": "jiyugaoka", "from": hm(8, 10), "to": hm(8, 55), "min": 8, "announce": hm(8, 17)},
			{"type": "delay", "line": "Y", "at": "gotanda", "from": hm(8, 30), "to": hm(9, 5), "min": 5, "announce": hm(8, 30)}]},
	]
	return L
