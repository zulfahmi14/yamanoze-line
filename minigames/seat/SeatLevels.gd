class_name SeatLevels
extends RefCounted
## The 5 rides of Seat Hunter!. Station names are real Yamanote loop stations; people are made up.
## Each ride has VARIANTS scripts of who gets off where, built from fixed seeds (so they can be
## tested) by `_make_variant`, and one is picked at random per play.

const COUNT := 5
const VARIANTS := 3


static func get_level(n: int) -> SeatLevel:
	match n:
		1: return _lv1()
		2: return _lv2()
		3: return _lv3()
		4: return _lv4()
		5: return _lv5()
	return _lv1()


static func _st(ja: String, en: String) -> Dictionary:
	return {"ja": ja, "en": en}


static func _lv1() -> SeatLevel:
	var L := SeatLevel.new()
	L.number = 1
	L.title_key = "SEAT_LV1_TITLE"
	L.tip_key = "SEAT_LV1_TIP"
	L.difficulty = 1
	L.theme = "city"
	L.stations = [_st("田町", "Tamachi"), _st("浜松町", "Hamamatsucho"), _st("新橋", "Shimbashi"),
		_st("有楽町", "Yurakucho"), _st("東京", "Tokyo")]
	L.par = 2
	L.run_time = 15.0
	L.cue_scale = 1.0
	L.lead_scale = 1.15
	L.bubbles = 1.0
	L.noise = 0.0
	L.crowd = 0.2
	L.stamina_max = 100.0
	L.drain = 1.0
	L.walk_drain = 1.0
	L.brake_cost = 0.0
	L.recharge = 6
	_variants(L, 100, {
		"leavers": [0, 1, 1, 1],
		"styles": ["phone", "jacket", "bag"],
		"rivals": ["lazy"],
		"spread": true,
	})
	return L


static func _lv2() -> SeatLevel:
	var L := SeatLevel.new()
	L.number = 2
	L.title_key = "SEAT_LV2_TITLE"
	L.tip_key = "SEAT_LV2_TIP"
	L.difficulty = 2
	L.theme = "city"
	L.stations = [_st("日暮里", "Nippori"), _st("西日暮里", "Nishi-Nippori"), _st("田端", "Tabata"),
		_st("駒込", "Komagome"), _st("巣鴨", "Sugamo"), _st("大塚", "Otsuka"), _st("池袋", "Ikebukuro")]
	L.par = 3
	L.run_time = 14.0
	L.cue_scale = 0.85
	L.lead_scale = 1.0
	L.bubbles = 0.5
	L.noise = 0.5
	L.crowd = 0.35
	L.stamina_max = 100.0
	L.drain = 1.2
	L.walk_drain = 1.2
	L.brake_cost = 1.0
	L.recharge = 5
	_variants(L, 200, {
		"leavers": [0, 1, 1, 0, 1, 1],
		"styles": ["phone", "jacket", "bag", "book", "earphones"],
		"rivals": ["normal", "lazy"],
		"spread": true,
	})
	return L


static func _lv3() -> SeatLevel:
	var L := SeatLevel.new()
	L.number = 3
	L.title_key = "SEAT_LV3_TITLE"
	L.tip_key = "SEAT_LV3_TIP"
	L.difficulty = 3
	L.theme = "river"
	L.stations = [_st("品川", "Shinagawa"), _st("大崎", "Osaki"), _st("五反田", "Gotanda"),
		_st("目黒", "Meguro"), _st("恵比寿", "Ebisu"), _st("渋谷", "Shibuya")]
	L.par = 3
	L.run_time = 14.0
	L.cue_scale = 0.75
	L.lead_scale = 0.9
	L.bubbles = 0.0
	L.noise = 0.7
	L.crowd = 0.45
	L.stamina_max = 90.0
	L.drain = 1.2
	L.walk_drain = 1.2
	L.brake_cost = 2.0
	L.recharge = 4
	_variants(L, 300, {
		"leavers": [0, 1, 1, 1, 1],
		"fakers": [0, 1, 0, 1, 0],
		"sleepers": [2],
		"styles": ["phone", "jacket", "bag", "book", "earphones"],
		"rivals": ["normal", "normal"],
		"board": [{"stop": 2, "kind": "elder"}],
	})
	return L


static func _lv4() -> SeatLevel:
	var L := SeatLevel.new()
	L.number = 4
	L.title_key = "SEAT_LV4_TITLE"
	L.tip_key = "SEAT_LV4_TIP"
	L.difficulty = 4
	L.theme = "rain"
	L.stations = [_st("秋葉原", "Akihabara"), _st("御徒町", "Okachimachi"), _st("上野", "Ueno"),
		_st("鶯谷", "Uguisudani"), _st("日暮里", "Nippori")]
	L.par = 2
	L.run_time = 13.0
	L.cue_scale = 0.7
	L.lead_scale = 0.85
	L.bubbles = 0.0
	L.noise = 0.8
	L.crowd = 0.6
	L.stamina_max = 80.0
	L.drain = 1.3
	L.walk_drain = 1.3
	L.brake_cost = 2.0
	L.recharge = 3.5
	_variants(L, 400, {
		"leavers": [0, 1, 3, 1],
		"fakers": [0, 1, 0, 0],
		"partners": [2],
		"styles": ["phone", "jacket", "bag", "book", "earphones"],
		"rivals": ["normal", "sharp"],
		"board": [{"stop": 1, "kind": "pregnant"},
			{"stop": 2, "kind": "rival", "preset": "sharp", "door": 1},
			{"stop": 2, "kind": "rival", "preset": "normal", "door": -1}],
	})
	return L


static func _lv5() -> SeatLevel:
	var L := SeatLevel.new()
	L.number = 5
	L.title_key = "SEAT_LV5_TITLE"
	L.tip_key = "SEAT_LV5_TIP"
	L.difficulty = 5
	L.theme = "rush"
	L.stations = [_st("新宿", "Shinjuku"), _st("代々木", "Yoyogi"), _st("原宿", "Harajuku"),
		_st("渋谷", "Shibuya"), _st("恵比寿", "Ebisu"), _st("目黒", "Meguro"), _st("五反田", "Gotanda"),
		_st("大崎", "Osaki"), _st("品川", "Shinagawa")]
	L.par = 4
	L.run_time = 11.5
	L.cue_scale = 0.6
	L.lead_scale = 0.8
	L.bubbles = 0.0
	L.noise = 1.0
	L.crowd = 0.85
	L.stamina_max = 100.0
	L.drain = 1.0
	L.walk_drain = 1.3
	L.brake_cost = 2.5
	L.recharge = 3.0
	_variants(L, 500, {
		"leavers": [0, 1, 0, 2, 0, 1, 1, 1],
		"fakers": [0, 0, 1, 0, 1, 0, 0, 1],
		"sleepers": [6],
		"shivers": [2],
		"styles": ["phone", "jacket", "bag", "book", "earphones", "subtle"],
		"rivals": ["veteran", "sharp", "normal"],
		"board": [{"stop": 3, "kind": "rival", "preset": "sharp", "door": -1},
			{"stop": 3, "kind": "rival", "preset": "normal", "door": 1},
			{"stop": 4, "kind": "injured"},
			{"stop": 6, "kind": "rival", "preset": "normal", "door": 1}],
	})
	return L


# ------------------------------------------------------------------ variant builder

static func _variants(L: SeatLevel, base_seed: int, plan: Dictionary) -> void:
	L.variants = []
	var s := base_seed
	while L.variants.size() < VARIANTS and s < base_seed + 2000:
		var v := _make_variant(L, plan, s)
		s += 1
		if not v.is_empty():
			L.variants.append(v)


## One script of the ride from `seed`, or {} if the dice made something unfair (then the next seed
## is tried). Rules: nobody gets off from the seat you start at (standing still must not win),
## a partner's seat (the one that frees) is not your start seat either, Lv1-2 never have
## neighbours leaving at the same stop, and rivals never start in front of someone leaving at the
## first stop.
static func _make_variant(L: SeatLevel, plan: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var stops := L.stop_count()  # chances are 1 .. stops - 1
	var start := rng.randi_range(1, 5)
	var sitters: Array = []
	for i in SeatSim.SEATS:
		sitters.append({"look": rng.randi_range(0, 9999)})
	var leavers: Array = plan.get("leavers", [])
	var styles: Array = plan.get("styles", ["bag"])
	var used_styles := {}
	for k in range(1, stops):
		var n: int = leavers[k] if k < leavers.size() else 0
		var partner_stop: bool = k in plan.get("partners", [])
		for j in n:
			var free := []
			for i in SeatSim.SEATS:
				if i == start or sitters[i].has("leave") or sitters[i].has("partner_of"):
					continue
				if plan.get("spread", false) and _neighbour_leaves(sitters, i, k):
					continue
				free.append(i)
			if free.is_empty():
				return {}
			var seat: int = free[rng.randi() % free.size()]
			var spec: Dictionary = sitters[seat]
			spec["leave"] = k
			if k in plan.get("sleepers", []) and j == 0:
				spec["style"] = "sleeper"
			else:
				# mix the hint scripts so the ride shows different ones
				var pick: String = styles[rng.randi() % styles.size()]
				for tries in 4:
					if not used_styles.has(pick):
						break
					pick = styles[rng.randi() % styles.size()]
				used_styles[pick] = true
				spec["style"] = pick
			if partner_stop and j == 0:
				var opts := []
				for d in [-1, 1]:
					var q: int = seat + d
					if q >= 0 and q < SeatSim.SEATS and q != start and not sitters[q].has("leave") and not sitters[q].has("partner_of"):
						opts.append(d)
				if opts.is_empty():
					return {}
				var d2: int = opts[rng.randi() % opts.size()]
				spec["partner"] = d2
				sitters[seat + d2]["partner_of"] = seat
	# fakers and cold people: not leaving at that stop (they may leave later)
	for key in ["fakers", "shivers"]:
		var arr: Array = plan.get(key, [])
		var field := "fake" if key == "fakers" else "shiver"
		for k in range(1, stops):
			var n: int = 0
			if key == "fakers":
				n = arr[k] if k < arr.size() else 0
			else:
				n = 1 if k in arr else 0
			for j in n:
				var free := []
				for i in SeatSim.SEATS:
					var sp: Dictionary = sitters[i]
					if sp.has("fake") or sp.has("shiver") or sp.has("partner_of") or sp.has("partner"):
						continue
					if int(sp.get("leave", 0)) != 0 and int(sp.leave) <= k:
						continue
					free.append(i)
				if free.is_empty():
					return {}
				sitters[free[rng.randi() % free.size()]][field] = k
	# rivals stand in front of seats, never where you are, never before a first-stop leaver
	var rivals := []
	var taken := {start: true}
	for preset in plan.get("rivals", []):
		var free := []
		for i in SeatSim.SEATS:
			if taken.has(i) or int(sitters[i].get("leave", 0)) == 1:
				continue
			free.append(i)
		if free.is_empty():
			return {}
		var pos: int = free[rng.randi() % free.size()]
		taken[pos] = true
		rivals.append({"pos": pos, "preset": preset})
	var board := []
	for b in plan.get("board", []):
		var bb: Dictionary = b.duplicate()
		if str(bb.kind) == "rival":
			bb["pos"] = rng.randi_range(0, SeatSim.SEATS - 1)
		board.append(bb)
	for sp in sitters:
		sp.erase("partner_of")
	var v := {"start": start, "sitters": sitters, "rivals": rivals, "board": board, "seed": seed_value}
	return v if check_variant(L, v).is_empty() else {}


static func _neighbour_leaves(sitters: Array, i: int, k: int) -> bool:
	for d in [-1, 1]:
		var q: int = i + d
		if q >= 0 and q < sitters.size() and int(sitters[q].get("leave", 0)) == k:
			return true
	return false


## Fairness rules, also checked by the tests. Returns a list of problems (empty = ok).
static func check_variant(L: SeatLevel, v: Dictionary) -> Array:
	var bad := []
	var stops := L.stop_count()
	var start: int = v.start
	var by_stop := {}
	for i in SeatSim.SEATS:
		var sp: Dictionary = v.sitters[i]
		var k := int(sp.get("leave", 0))
		if k == 0:
			continue
		if k < 1 or k >= stops:
			bad.append("seat %d leaves at stop %d (must be 1..%d)" % [i, k, stops - 1])
		if not SeatSim.STYLES.has(str(sp.get("style", ""))):
			bad.append("seat %d has no hint script" % i)
		var frees := i + int(sp.get("partner", 0))
		if frees == start:
			bad.append("seat %d frees the start seat %d" % [i, start])
		if sp.has("partner"):
			var q: Dictionary = v.sitters[frees]
			if int(q.get("leave", 0)) != 0:
				bad.append("partner of seat %d leaves too" % i)
		if not by_stop.has(k):
			by_stop[k] = 0
		by_stop[k] += 1
	for i in SeatSim.SEATS:
		var sp2: Dictionary = v.sitters[i]
		if sp2.has("fake") and int(sp2.get("leave", 0)) != 0 and int(sp2.leave) <= int(sp2.fake):
			bad.append("seat %d fakes after leaving" % i)
	# after every priority passenger boards (you may give them your seat) there must still be
	# at least two seats that free up, so a rival waiting in front of one cannot end the ride
	for b in v.board:
		if str(b.kind) == "rival":
			continue
		var later := 0
		for k in by_stop:
			if int(k) > int(b.stop):
				later += int(by_stop[k])
		if later < 2:
			bad.append("only %d chances left after the %s boards at stop %d" % [later, b.kind, b.stop])
	if by_stop.is_empty():
		bad.append("nobody gets off")
	return bad
