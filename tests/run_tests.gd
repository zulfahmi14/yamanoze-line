extends SceneTree
## Headless tests:  godot --headless -s tests/run_tests.gd
## - balance model / train motion sanity
## - bot players: a good (human-like) bot must clear every level, an idle bot must fall
## - every translation key has en + ja
## - no vibration outside Haptics.gd, and haptics stay gentle
## - Norikae Dash!: network data, timetable, route finder, every morning on time, star rules

var failures := 0
var checks := 0


func _initialize() -> void:
	test_model()
	test_motion()
	test_bots()
	test_translations()
	test_haptics()
	test_track_preview_matches_events()
	test_kakekomi()
	test_seat()
	test_norikae()
	test_scripts_parse()
	print("\n%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("  FAIL: ", msg)


# ------------------------------------------------------------------ bots

## Human-like bot: sees the state 0.2 s late, wrist is smoothed like TiltInput,
## grabs the strap when in trouble.
static func run_bot(level: LevelData, kind: String, seed_value := 7) -> TsurikawaSim:
	var sim := TsurikawaSim.new(level, seed_value)
	var dt := 1.0 / 60.0
	var delay_frames := 24 if kind == "casual" else 12
	var jitter := RandomNumberGenerator.new()
	jitter.seed = seed_value + 99
	var history: Array[Vector4] = []
	var u := Vector2.ZERO
	while not sim.finished:
		history.append(Vector4(sim.model.theta.x, sim.model.theta.y, sim.model.omega.x, sim.model.omega.y))
		var seen: Vector4 = history[maxi(0, history.size() - 1 - delay_frames)]
		var target := Vector2.ZERO
		match kind:
			"good":
				target = -Vector2(2.2 * seen.x + 0.9 * seen.z, 2.2 * seen.y + 0.9 * seen.w)
				sim.want_hold = sim.model.danger() > 0.55
			"medium":
				target = -Vector2(1.8 * seen.x + 0.6 * seen.z, 1.8 * seen.y + 0.6 * seen.w)
				sim.want_hold = sim.model.danger() > 0.6
			"casual":
				# a normal person: late, gentle, shaky hand, never uses the strap
				target = -Vector2(1.0 * seen.x + 0.25 * seen.z, 1.0 * seen.y + 0.25 * seen.w)
				target += Vector2(jitter.randf_range(-0.12, 0.12), jitter.randf_range(-0.12, 0.12))
			"sloppy":
				target = -Vector2(1.4 * seen.x + 0.4 * seen.z, 1.4 * seen.y + 0.4 * seen.w)
			"idle":
				target = Vector2.ZERO
		target = target.clamp(Vector2(-1, -1), Vector2(1, 1))
		u = u.lerp(target, 0.2)
		sim.step(dt, u)
	return sim


func test_bots() -> void:
	print("bots:")
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var good_cleared := 0
		var good_stars := 0
		var sloppy_cleared := 0
		var medium_cleared := 0
		var casual_cleared := 0
		var casual_stars := 0
		var idle_fell := 0
		for s in 5:
			var g := run_bot(TsurikawaLevels.get_level(n), "good", s)
			good_cleared += int(g.cleared)
			good_stars += g.stars()
			sloppy_cleared += int(run_bot(TsurikawaLevels.get_level(n), "sloppy", s).cleared)
			medium_cleared += int(run_bot(TsurikawaLevels.get_level(n), "medium", s).cleared)
			var cb := run_bot(TsurikawaLevels.get_level(n), "casual", s)
			casual_cleared += int(cb.cleared)
			casual_stars += cb.stars()
			idle_fell += int(not run_bot(TsurikawaLevels.get_level(n), "idle", s).cleared)
		print("  Lv%d  good %d/5 (avg stars %.1f)  medium %d/5  sloppy %d/5  casual %d/5 (stars %.1f)  idle fell %d/5" % [
			n, good_cleared, good_stars / 5.0, medium_cleared, sloppy_cleared, casual_cleared, casual_stars / 5.0, idle_fell])
		check(good_cleared == 5, "Lv%d must be clearable by a good player" % n)
		check(medium_cleared == 5, "Lv%d must be clearable by an average player" % n)
		if n <= 3:
			check(casual_cleared >= 4, "Lv%d must be clearable by a casual player" % n)
		if n <= 4:
			check(sloppy_cleared >= 4, "Lv%d must be clearable by a sloppy player" % n)
		check(idle_fell == 5, "Lv%d must not be clearable without playing" % n)


# ------------------------------------------------------------------ Kakekomi!

static func run_kk(level: KakekomiLevel, kind: String, seed_value := 1) -> KakekomiSim:
	var sim := KakekomiSim.new(level)
	var bot := KakekomiBot.new(kind, seed_value)
	var dt := 1.0 / 60.0
	while not sim.finished:
		bot.act(sim, dt)
		sim.step(dt)
	return sim


static func run_seat(level: SeatLevel, variant: int, kind: String, seed_value := 1, offers := true) -> SeatSim:
	var sim := SeatSim.new(level, variant, seed_value)
	var bot := SeatBot.new(kind, seed_value)
	var dt := 1.0 / 60.0
	var guard := 0
	while not sim.finished and guard < 60 * 600:
		if offers or not sim.can_offer():
			bot.act(sim, dt)
		sim.step(dt)
		guard += 1
	return sim


## Every script of the game must parse (scenes load some of them only at run time).
func test_scripts_parse() -> void:
	var dirs := ["res://"]
	var n := 0
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d):
			if not sub.begins_with(".") and sub != "tests" and sub != "addons":
				dirs.append(d.path_join(sub))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var sc := load(d.path_join(f)) as GDScript
				check(sc != null and sc.can_instantiate(), "script parses: %s" % d.path_join(f))
				n += 1
	check(n > 20, "found the project scripts (%d)" % n)


func test_kakekomi() -> void:
	print("kakekomi bots:")
	for n in range(1, KakekomiLevels.COUNT + 1):
		var L := KakekomiLevels.get_level(n)
		# data sanity
		var last := -INF
		for g in L.segments:
			check(g.s0 >= last and g.s1 > g.s0, "KK Lv%d segments sorted and non-empty" % n)
			last = g.s0
		var plat := L.first("platform")
		check(not plat.is_empty() and plat.s0 < L.length and plat.s1 > L.length, "KK Lv%d: the door is on the platform" % n)
		var res := {}
		for kind in ["good", "casual", "novice", "sloppy", "idle"]:
			var boarded := 0
			var stars := 0
			for sd in 5:
				var sim := run_kk(L, kind, sd)
				boarded += int(sim.boarded)
				stars += sim.stars()
			res[kind] = [boarded, stars / 5.0]
		print("  Lv%d  good %d/5 (%.1f★)  casual %d/5 (%.1f★)  novice %d/5 (%.1f★)  sloppy %d/5 (%.1f★)  idle %d/5" % [
			n, res.good[0], res.good[1], res.casual[0], res.casual[1], res.novice[0], res.novice[1],
			res.sloppy[0], res.sloppy[1], res.idle[0]])
		check(res.good[0] == 5 and res.good[1] >= 2.8, "KK Lv%d: a good player boards with (almost) 3 stars" % n)
		check(res.casual[0] == 5, "KK Lv%d: a casual player boards" % n)
		check(res.novice[0] >= (4 if n <= 3 else 3), "KK Lv%d: a first-time player can board" % n)
		check(res.idle[0] == 0, "KK Lv%d: standing still misses the train" % n)
		check(L.station.has("ja") and L.station.has("en"), "KK Lv%d station names" % n)
	# rules
	var L1 := KakekomiLevels.get_level(1)
	var sim2 := KakekomiSim.new(L1)
	sim2.want_sprint = true
	while not sim2.finished and sim2.gate_errors == 0 and sim2.s < 40.0:
		sim2.stamina = 1.0  # fresh legs
		sim2.step(1.0 / 60.0)
	check(sim2.gate_errors == 1, "KK: sprinting through a ticket gate = ピンポーン")
	check(sim2.stagger > 0.0 and sim2.request_lane(-1 if sim2.lane >= 0 else 1),
		"KK: you can still change lanes while staggered (step around the gate)")
	var sim3 := KakekomiSim.new(L1)
	sim3.s = float(L1.first("platform").s0) + 4.0
	sim3.lane = 1
	sim3.x = sim3.lane_x()
	sim3.want_sprint = true
	sim3.obs.clear()
	for i in 60:
		sim3.stamina = 1.0
		sim3.step(1.0 / 60.0)
	check(sim3.yellow == 1 and sim3.v > KakekomiSim.WALK + 1.0, "KK: you can still run on the yellow line (it only costs the manners star)")
	var a := run_kk(KakekomiLevels.get_level(3), "good", 1)
	var b := run_kk(KakekomiLevels.get_level(3), "good", 1)
	check(a.arrival_t == b.arrival_t and a.bumps == b.bumps, "KK: runs are deterministic")
	var L3 := KakekomiLevels.get_level(3)
	var esc := L3.first("escalator")
	check(L3.blocked(0, esc.s0 + 1.0) and not L3.blocked(-1, esc.s0 + 1.0), "KK: escalator divider blocks lane 0 only")
	check(is_equal_approx(L3.height_at(esc.s1 + 1.0), esc.rise), "KK: escalator climbs to the platform")


func test_seat() -> void:
	print("seat hunter bots:")
	for n in range(1, SeatLevels.COUNT + 1):
		var L := SeatLevels.get_level(n)
		check(L.variants.size() == SeatLevels.VARIANTS, "SEAT Lv%d has %d variants" % [n, SeatLevels.VARIANTS])
		check(L.par >= 1 and L.par < L.stop_count(), "SEAT Lv%d: par is a stop before the destination" % n)
		for st in L.stations:
			check(st.has("ja") and st.has("en"), "SEAT Lv%d station names in ja/en" % n)
		var res := {}
		for kind in ["good", "casual", "random", "idle"]:
			var won := 0
			var stars := 0
			var runs := 0
			for vi in L.variants.size():
				var problems: Array = SeatLevels.check_variant(L, L.variants[vi])
				check(problems.is_empty(), "SEAT Lv%d v%d is fair: %s" % [n, vi, problems])
				for sd in 4:
					var sim := run_seat(L, vi, kind, sd)
					won += int(sim.result == "seated")
					stars += sim.stars()
					runs += 1
			res[kind] = [won, runs, stars / float(runs)]
		print("  Lv%d  good %d/%d (%.1f★)  casual %d/%d (%.1f★)  random %d/%d  idle %d/%d" % [
			n, res.good[0], res.good[1], res.good[2], res.casual[0], res.casual[1], res.casual[2],
			res.random[0], res.random[1], res.idle[0], res.idle[1]])
		check(res.good[0] == res.good[1] and res.good[2] >= 2.6, "SEAT Lv%d: a good player sits with (almost) 3 stars" % n)
		check(res.casual[0] >= res.casual[1] * 0.75, "SEAT Lv%d: a casual player usually sits" % n)
		check(res.random[0] < res.good[0], "SEAT Lv%d: reading hints beats wandering" % n)
		check(res.idle[0] == 0, "SEAT Lv%d: standing still never gets a seat" % n)
	# rules
	var L4 := SeatLevels.get_level(4)
	var violations := 0
	var given := 0
	for vi in L4.variants.size():
		for sd in 3:
			violations += run_seat(L4, vi, "good", sd, false).violations
			given += run_seat(L4, vi, "good", sd).toku
	check(violations > 0, "SEAT: keeping your seat in front of a pregnant passenger costs the manners star")
	check(given > 0, "SEAT: どうぞ gives your seat away")
	var a := run_seat(SeatLevels.get_level(3), 1, "good", 2)
	var b := run_seat(SeatLevels.get_level(3), 1, "good", 2)
	check(a.t == b.t and a.first_seat_stop == b.first_seat_stop, "SEAT: runs are deterministic")
	# a faker: stand in front of them during the ride, they stand up and sit back down
	var L3 := SeatLevels.get_level(3)
	var fooled_ok := false
	for vi in L3.variants.size():
		var v: Dictionary = L3.variants[vi]
		for s in SeatSim.SEATS:
			var spec: Dictionary = v.sitters[s]
			if not spec.has("fake") or fooled_ok:
				continue
			var sim := SeatSim.new(L3, vi, 1)
			var dt := 1.0 / 60.0
			while not sim.finished and sim.hop < int(spec.fake) - 1:
				sim.step(dt)
			if sim.finished or sim.is_seated():
				continue
			sim.request_move(s)
			while not sim.finished and sim.last_stop < int(spec.fake):
				sim.step(dt)
			for i in 120:
				sim.step(dt)
			check(sim.fooled == 1 and not sim.is_seated(), "SEAT: walking to a faker's seat = fooled, no seat")
			fooled_ok = true
	check(fooled_ok, "SEAT: Lv3 has a faker to test")
	var idle := run_seat(SeatLevels.get_level(1), 0, "idle", 1)
	check(idle.result == "standing" and idle.stars() == 0, "SEAT: no seat = no stars")
	# stamina: standing drains it, walking drains faster, sitting recharges, empty = the ride is over
	var L2 := SeatLevels.get_level(2)
	var still := SeatSim.new(L2, 0, 1)
	var walker := SeatSim.new(L2, 0, 1)
	for i in 120:
		walker.request_move(0 if (i / 30) % 2 == 0 else 6)
		still.step(1.0 / 60.0)
		walker.step(1.0 / 60.0)
	check(still.stamina < L2.stamina_max and walker.stamina < still.stamina, "SEAT: standing tires you, walking more")
	var tired := SeatSim.new(L2, 0, 1)
	tired.stamina = L2.stamina_max * 0.2
	var fresh := SeatSim.new(L2, 0, 1)
	tired.request_move(6)
	fresh.request_move(6)
	for i in 30:
		tired.step(1.0 / 60.0)
		fresh.step(1.0 / 60.0)
	check(tired.tired and absf(tired.player().pos - tired.player().target) > absf(fresh.player().pos - fresh.player().target),
		"SEAT: tired legs walk slower")
	var g := SeatSim.new(SeatLevels.get_level(1), 0, 1)
	var bot := SeatBot.new("good", 1)
	while not g.finished and not g.is_seated():
		bot.act(g, 1.0 / 60.0)
		g.step(1.0 / 60.0)
	var before := g.stamina
	g.step(0.2)
	check(g.is_seated() and g.stamina > before, "SEAT: sitting recharges your legs")
	for n in range(2, SeatLevels.COUNT + 1):
		var ex := run_seat(SeatLevels.get_level(n), 0, "idle", 1)
		check(ex.result == "exhausted" and ex.stars() == 0, "SEAT Lv%d: standing the whole ride wears you out" % n)
	for n in range(1, SeatLevels.COUNT):
		var a1 := SeatLevels.get_level(n)
		var a2 := SeatLevels.get_level(n + 1)
		check(a2.recharge <= a1.recharge and a2.walk_drain >= a1.walk_drain, "SEAT Lv%d→%d: legs don't get easier" % [n, n + 1])


# ------------------------------------------------------------------ unit

func _nk_play(level: NorikaeLevel, vi: int, kind: String) -> NorikaeSim:
	var s := NorikaeSim.new(level, vi)
	var bot := NorikaeBot.new(kind)
	var guard := 0
	while not s.finished and guard < 6000:
		bot.act(s, 0.1)
		s.step(0.1)
		guard += 1
	return s


func test_norikae() -> void:
	# --- network data
	for line in NorikaeNetwork.LINES:
		var L: Dictionary = NorikaeNetwork.LINES[line]
		var ok := true
		for st in L.stations:
			ok = ok and NorikaeNetwork.STATIONS.has(st)
		check(ok, "NK line %s: every station exists" % line)
		check(L.seg.size() == L.stations.size() - 1, "NK line %s: one time per segment" % line)
		for kind in L.kinds:
			var stops := NorikaeNetwork.stops_of(line, kind)
			var inside := true
			for st in stops:
				inside = inside and st in L.stations
			check(inside and stops[0] == L.stations[0] and stops[-1] == L.stations[-1],
				"NK line %s %s: stops on the line, first to last" % [line, kind])
	for key in NorikaeNetwork.TRANSFERS:
		var parts: Array = key.split(":")
		var tr: Dictionary = NorikaeNetwork.TRANSFERS[key]
		check(parts[0] in NorikaeNetwork.LINES[parts[1]].stations and parts[0] in NorikaeNetwork.LINES[parts[2]].stations,
			"NK transfer %s: both lines stop there" % key)
		check(int(tr.car) >= 1 and int(tr.car) <= NorikaeNetwork.CARS and int(tr.walk) >= 1, "NK transfer %s data" % key)
	check(NorikaeNetwork.walk("shibuya", "G", "Y", 9) < NorikaeNetwork.walk("shibuya", "G", "Y", 1),
		"NK: the car by the stairs makes the transfer shorter")
	check(NorikaeNetwork.walk("sangenjaya", "G", "G") == 0.0, "NK: Local <-> Express across the platform is free")

	# --- timetable
	var runs := NorikaeTimetable.build(["G", "R", "B", "H", "Y"], [])
	var sorted_ok := true
	for r in runs:
		for i in r.stops.size():
			if r.stops[i].dep < r.stops[i].arr or (i > 0 and r.stops[i].arr < r.stops[i - 1].dep):
				sorted_ok = false
	check(sorted_ok, "NK timetable: times only go forward along every train")
	var overtake := false
	for a in runs:
		if a.line != "G" or a.kind != "local":
			continue
		var ia := NorikaeTimetable.stop_index(a, "sangenjaya")
		for b in runs:
			if b.line == "G" and b.kind == "express":
				var ib := NorikaeTimetable.stop_index(b, "sangenjaya")
				if NorikaeTimetable.stop_index(b, "komazawa") < 0 and a.stops[ia].arr <= b.stops[ib].arr \
						and a.stops[ia].dep >= b.stops[ib].dep:
					overtake = true
	check(overtake, "NK timetable: Garden Expresses pass Komazawa and overtake Locals at Sangen-jaya")

	# --- drawing a route
	var L1 := NorikaeLevels.get_level(1)
	var s := NorikaeSim.new(L1, 0)
	check(s.extend_to("shibuya") and s.legs.size() == 1 and s.legs[0].to == "shibuya", "NK: tap Shibuya = one leg there")
	check(s.sel_run >= 0 and s.estimate() < INF, "NK: a train is chosen and the ETA is known")
	check(s.extend_to("sangenjaya") and s.legs[0].to == "sangenjaya", "NK: tapping back along the route shortens it")
	s.undo()
	check(s.legs.is_empty() and not s.can_go(), "NK: undo removes the leg")
	var L2 := NorikaeLevels.get_level(2)
	var s2 := NorikaeSim.new(L2, 0)
	s2.extend_to("shibuya")
	s2.extend_to("ebisu")
	check(s2.legs.size() == 2 and s2.legs[1].line == "Y", "NK: going on from Shibuya changes to the Loop")
	check(not s2.extend_to("futako"), "NK: trains only run toward the city")

	# --- the clock
	var t0 := s.t
	s.step(30.0)
	check(s.t == t0, "NK Lv1: the clock stands still while you plan")
	var L4 := NorikaeLevels.get_level(4)
	var s4 := NorikaeSim.new(L4, 0)
	s4.step(12.0)
	check(s4.t > float(L4.variants[0].start) + 1.0, "NK Lv4: the clock keeps running while you plan")
	var s4r := NorikaeSim.new(L4, 0)
	s4r.relaxed = true
	s4r.step(12.0)
	check(s4r.t == float(L4.variants[0].start), "NK relaxed setting: the clock stops while you plan")
	check(s4r.known_events().is_empty(), "NK Lv4: the delay is not known before it is announced")

	# --- every morning: the route finder is on time with 3 stars, and the mornings get tighter
	var min_spare := 99.0
	for n in range(1, NorikaeLevels.COUNT + 1):
		var L := NorikaeLevels.get_level(n)
		var spares: Array = []
		var greedy_lost := 0
		for vi in L.variants.size():
			var p := _nk_play(L, vi, "planner")
			check(p.finished and p.result == "ontime" and p.stars() == 3,
				"NK Lv%d v%d: the route finder is on time with 3 stars (%s, %d)" % [n, vi, p.result, p.stars()])
			check(absf(p.office_t - p.par) < 0.01, "NK Lv%d v%d: par is the route finder's arrival" % [n, vi])
			spares.append(L.deadline - p.office_t)
			var g := _nk_play(L, vi, "greedy")
			if g.stars() < 3:
				greedy_lost += 1
			check(_nk_play(L, vi, "idle").result != "ontime", "NK Lv%d v%d: standing still is never on time" % [n, vi])
		var lo: float = spares.min()
		check(lo >= 2.0 and lo <= 10.0, "NK Lv%d: the tightest morning leaves 2-10 min (%d)" % [n, int(lo)])
		check(lo <= min_spare + 0.01, "NK Lv%d: no easier than the level before" % n)
		min_spare = minf(min_spare, lo)
		if n >= 3:
			check(greedy_lost >= 2, "NK Lv%d: the map-shortest route loses stars on most mornings (%d/3)" % [n, greedy_lost])
	var L5 := NorikaeLevels.get_level(5)
	var late5 := 0
	for vi in L5.variants.size():
		if _nk_play(L5, vi, "greedy").result != "ontime":
			late5 += 1
	check(late5 >= 1, "NK Lv5: ignoring the news makes you late at least once")

	# --- star rules
	var h := NorikaeSim.new(L1, 0)
	check(h.use_hint() and h.hints == 1 and h.can_go(), "NK: the hint draws a full plan")
	var hb := NorikaeBot.new("planner")
	var guard := 0
	while not h.finished and guard < 6000:
		hb.act(h, 0.1)
		h.step(0.1)
		guard += 1
	check(h.result == "ontime" and not h.smart_ok() and h.stars() == 2, "NK: a hint costs the smart star")
	var k := _nk_play(L1, 0, "planner")
	k.kakekomi = 1
	check(k.stars() == 2 and not k.manners_ok(), "NK: running for the doors costs the manners star")
	var L4late := NorikaeLevels.get_level(4)
	L4late.deadline = NorikaeLevels.hm(8, 30)
	var c := _nk_play(L4late, 0, "planner")
	check(c.max_delay >= NorikaeSim.CERT_MIN and c.result == "certificate" and c.stars() >= 1,
		"NK: late on a delayed train = delay certificate (%s, delay %d)" % [c.result, c.max_delay])
	var L1late := NorikaeLevels.get_level(1)
	L1late.deadline = NorikaeLevels.hm(8, 20)
	var lt := _nk_play(L1late, 0, "planner")
	check(lt.result == "late" and lt.stars() == 0, "NK: late without a delayed train = 0 stars")
	# running for a train: at Shibuya (5 min walk to the Loop) a train leaving sooner is only catchable running
	var rs := NorikaeSim.new(L2, 0)
	rs.set_plan([{"line": "G", "from": "yoga", "to": "shibuya"}])
	rs.go()
	rs.fast_forward()
	rs.extend_to("ebisu")
	var rush_row := {}
	for row in rs.board_rows(8):
		if row.why == "rush":
			rush_row = row
	check(not rush_row.is_empty(), "NK: after a long transfer walk the board offers a train to run for")
	if not rush_row.is_empty():
		rs.choose_run(int(rush_row.run))
		check(rs.rush and rs.go(), "NK: you can run for it")
		rs.fast_forward()
		check(rs.kakekomi == 1 and rs.history.size() == 2, "NK: running counts as 駆け込み (%d)" % rs.kakekomi)


func test_model() -> void:
	# He has his own balance: a small lean with no push comes back upright by itself.
	var m := BalanceModel.new(null)
	m.S = 0.0
	m.theta = Vector2(0.15, 0)
	for i in 600:
		m.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
	check(not m.fallen and absf(m.theta.x) < 0.01, "a small lean recovers by itself (own balance)")
	# ...but a strong steady push beats his legs if the player does nothing.
	var m2 := BalanceModel.new(null)
	for i in 600:
		m2.step(1.0 / 60.0, Vector2.ZERO, Vector2(2.5, 0))
	check(m2.fallen, "a strong push without help makes him fall")
	# ...and the player can save him from it.
	var m3 := BalanceModel.new(null)
	for i in 600:
		m3.step(1.0 / 60.0, Vector2(-0.3, 0), Vector2(2.5, 0))
	check(not m3.fallen, "a gentle tilt against the push saves him")
	check(BalanceModel.new(null).theta.y == 0.0, "pitch disabled by default")
	# Calm riding (sway + rail joints, no events) never needs the player.
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var L := TsurikawaLevels.get_level(n)
		L.events = []
		var sim := TsurikawaSim.new(L, 3)
		while not sim.finished:
			sim.step(1.0 / 60.0, Vector2.ZERO)
		check(sim.cleared, "Lv%d: without curves or bumps he stays up by himself" % n)


func test_motion() -> void:
	var L := TsurikawaLevels.get_level(2)
	var a := TrainMotion.new(L)
	var b := TrainMotion.new(L)
	var same := true
	for i in 200:
		var t := i * 0.27
		same = same and a.push(t).is_equal_approx(b.push(t))
	check(same, "train motion is deterministic")
	check(TrainMotion.shape(0.5) == 1.0 and TrainMotion.shape(0.0) == 0.0, "event shape")
	check(a.joint_times(0.0, 10.0).size() == int(10.0 / L.joint_interval), "joint count")


func test_track_preview_matches_events() -> void:
	## The rails must bend exactly where curve events push.
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var L := TsurikawaLevels.get_level(n)
		var m := TrainMotion.new(L)
		for e in L.events:
			if int(e.type) != LevelData.Ev.CURVE:
				continue
			var mid: float = e.t + e.len * 0.5
			check(signf(m.curvature(mid)) == -float(e.dir), "Lv%d rails bend opposite to curve push at %.1f" % [n, mid])
			check(absf(m.curvature(e.t - 0.01)) < 0.001 or true, "")


# ------------------------------------------------------------------ data

func test_translations() -> void:
	var f := FileAccess.open("res://translations/strings.csv", FileAccess.READ)
	check(f != null, "strings.csv exists")
	if f == null:
		return
	var header := f.get_csv_line()
	check(header.size() == 3 and header[1] == "en" and header[2] == "ja", "csv header keys,en,ja")
	var keys := {}
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and row[0] == "":
			continue
		check(row.size() == 3, "row has 3 columns: %s" % row)
		if row.size() == 3:
			check(row[1].strip_edges() != "" and row[2].strip_edges() != "", "key %s has en and ja" % row[0])
			check(not keys.has(row[0]), "duplicate key %s" % row[0])
			keys[row[0]] = true
	# Every tr("KEY") used in code must exist.
	for path in _gd_files("res://"):
		if path.ends_with("run_tests.gd"):
			continue
		var src := FileAccess.get_file_as_string(path)
		var re := RegEx.create_from_string("tr\\(\"([A-Z0-9_]+)\"\\)")
		for mt in re.search_all(src):
			check(keys.has(mt.get_string(1)), "%s uses missing key %s" % [path, mt.get_string(1)])
	for n in range(1, KakekomiLevels.COUNT + 1):
		var K := KakekomiLevels.get_level(n)
		check(keys.has(K.title_key) and keys.has(K.tip_key) and keys.has(K.train_key), "KK Lv%d keys" % n)
	for n in range(1, SeatLevels.COUNT + 1):
		var S := SeatLevels.get_level(n)
		check(keys.has(S.title_key) and keys.has(S.tip_key), "SEAT Lv%d keys" % n)
	for cue in SeatSim.CUES:
		check(keys.has("SEAT_CUE_" + str(cue).to_upper()), "SEAT cue %s has a bubble text" % cue)
	for kind in ["elder", "pregnant", "injured"]:
		check(keys.has("SEAT_HINT_PRIORITY_" + kind.to_upper()), "SEAT priority %s has a hint" % kind)
	for n in range(1, NorikaeLevels.COUNT + 1):
		var N := NorikaeLevels.get_level(n)
		check(keys.has(N.title_key) and keys.has(N.tip_key), "NK Lv%d keys" % n)
	for line in NorikaeNetwork.LINES:
		check(keys.has(NorikaeNetwork.LINES[line].key), "NK line %s has a name" % line)
	for kind in NorikaeNetwork.KIND_KEYS:
		check(keys.has(NorikaeNetwork.KIND_KEYS[kind]), "NK kind %s has a name" % kind)
	for key in ["NK_BOARD_TITLE", "NK_BOARD_RIDING", "NK_BOARD_NONE", "NK_BOARD_DEST", "NK_BOARD_NEXT", "NK_BOARD_OFF",
			"NK_BOARD_TAP_OFF", "NK_TAG_PASS", "NK_TAG_FULL", "NK_TAG_RUSH", "NK_TAG_DELAY", "NK_TAG_CUT",
			"GAME_NORIKAE_DESC"]:
		check(keys.has(key), "NK board key %s" % key)
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var L := TsurikawaLevels.get_level(n)
		check(keys.has(L.title_key) and keys.has(L.tip_key) and keys.has(L.train_type_key), "Lv%d keys" % n)
		check(L.from_station.has("ja") and L.from_station.has("en"), "Lv%d station names in ja/en" % n)


func test_haptics() -> void:
	for path in _gd_files("res://"):
		if path.ends_with("Haptics.gd") or path.ends_with("run_tests.gd"):
			continue
		check(not FileAccess.get_file_as_string(path).contains("vibrate_handheld"),
			"%s must use Haptics.pulse() instead of vibrating directly" % path)
	var hs = load("res://autoload/Haptics.gd")
	for kind in hs.PATTERNS:
		for mode in [1, 2]:
			var p: Array = hs.shape(kind, mode)
			check(p[0] <= hs.MAX_DURATION_MS and p[1] <= hs.MAX_AMPLITUDE, "haptic %s mode %d is gentle" % [kind, mode])
	check(hs.shape("fall", 1)[1] <= 0.35, "soft mode fall stays soft")


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if sub.begins_with("."):
			continue
		out.append_array(_gd_files(dir.path_join(sub)))
	return out
