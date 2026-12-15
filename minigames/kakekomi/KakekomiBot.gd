class_name KakekomiBot
extends RefCounted
## Computer players for Kakekomi!, used by the tests (difficulty tuning) and the smoke test.
##   good   : looks 1.4 s ahead, lets go at gates, follows arrows, stays off the yellow line, hops
##   casual : reacts late (every 0.3 s), looks less far ahead, sometimes forgets a rule
##   novice : first-time player: reacts every 0.45 s, short sight, forgets rules more often
##   sloppy : always sprinting, short sight, ignores gates/yellow line, guesses at the branch
##   idle   : does nothing (walks straight in the middle lane)

var kind := "good"
var rng := RandomNumberGenerator.new()
var _think := 0.0
var _plan_lane := 0
var _forget := {}  # per-rule random slips for the casual bot


func _init(p_kind := "good", seed_value := 1) -> void:
	kind = p_kind
	rng.seed = seed_value * 7919 + 17


func act(sim: KakekomiSim, dt: float) -> void:
	if kind == "idle" or sim.finished:
		sim.want_sprint = false
		return
	var horizon := 1.4
	var react := 0.0
	match kind:
		"casual":
			horizon = 1.0
			react = 0.3
		"novice":
			horizon = 0.8
			react = 0.45
		"sloppy":
			horizon = 0.75
			react = 0.15
	# --- sprint
	var sprint := true
	if kind != "sloppy" and _gate_ahead(sim) and not _slip("gate%d" % int(_next_gate_s(sim)), 0.2):
		sprint = false
	sim.want_sprint = sprint
	# --- hop over low things in our way
	var low := _low_ahead(sim)
	if low and (kind == "good" or not _slip("hop%d" % int(sim.s / 5.0), 0.3)):
		sim.request_hop()
	# --- lane choice
	_think -= dt
	if _think > 0.0:
		_step_toward(sim)
		return
	_think = react
	var best := sim.lane
	var best_score := -INF
	var scores := {}
	for ln in [-1, 0, 1]:
		scores[ln] = _lane_score(sim, ln, horizon)
	for ln in [-1, 0, 1]:
		var sc: float = scores[ln]
		if absi(ln - sim.lane) == 2:
			sc = minf(sc, scores[0])  # we have to cross the middle lane to get there
		sc -= absf(ln - sim.lane) * 0.12  # prefer staying
		if sc > best_score + 0.001:
			best_score = sc
			best = ln
	_plan_lane = best
	_step_toward(sim)


func _step_toward(sim: KakekomiSim) -> void:
	if _plan_lane != sim.lane and absf(sim.x - sim.lane_x()) < 0.05:
		sim.request_lane(signi(_plan_lane - sim.lane))


func _slip(key: String, chance: float) -> bool:
	if kind not in ["casual", "novice"]:
		return false
	if not _forget.has(key):
		_forget[key] = rng.randf() < chance * (1.6 if kind == "novice" else 1.0)
	return _forget[key]


func _next_gate_s(sim: KakekomiSim) -> float:
	for g in sim.level.segments:
		if g.kind == "gate" and g.s0 > sim.s - 0.1:
			return g.s0
	return INF


func _gate_ahead(sim: KakekomiSim) -> bool:
	var gs := _next_gate_s(sim)
	if gs == INF:
		return false
	var v := maxf(sim.v, KakekomiSim.WALK)
	var need := (v * v - 3.1 * 3.1) / (2.0 * KakekomiSim.DECEL) + v * 0.12 + 0.6
	return gs - sim.s < maxf(need, 0.8)


func _low_ahead(sim: KakekomiSim) -> bool:
	for o in sim.obs:
		if not o.active or o.hit:
			continue
		var k: Dictionary = KakekomiSim.KINDS.get(o.kind, {})
		if not k.get("low", false):
			continue
		if absf(o.x - sim.x) >= (o.w + KakekomiSim.PLAYER_W) * 0.5:
			continue
		var gap: float = o.cs - sim.s - (o.d + KakekomiSim.PLAYER_D) * 0.5
		if gap > 0.0 and gap < maxf(sim.v, 1.0) * 0.1:
			return true
	return false


## Higher = better. Roughly "seconds until I hit something in this lane", minus rule penalties.
func _lane_score(sim: KakekomiSim, ln: int, horizon: float) -> float:
	var L := sim.level
	var lx := ln * KakekomiLevel.LANE_W
	var vp := maxf(sim.v, KakekomiSim.WALK)
	var pen := 0.0
	# rules the good player follows
	for g in L.segments:
		var ahead: float = g.s0 - sim.s
		match str(g.kind):
			"stairs":
				if ahead < 10.0 and sim.s < g.s1 and not (ln in g.ok) and not _slip("arrow%d" % int(g.s0), 0.3):
					pen += 3.0
			"escalator":
				if ahead < 18.0 and ahead > -0.5:
					var want := 1 if sim.stamina > 0.45 else -1
					if ln == 0 and ahead < 4.0 + vp * 0.4:
						pen += 10.0
					elif ln != want and ln != 0:
						pen += 0.5
			"branch":
				if ahead < 26.0 and ahead > -0.5 and ln != int(g.correct):
					if kind == "sloppy":
						if not _forget.has("branch"):
							_forget["branch"] = rng.randf() < 0.5
						if _forget["branch"]:
							pen += 4.0 if ln == -int(g.correct) else 0.0
						else:
							pen += 6.0
					elif not _slip("branch", 0.2):
						pen += 6.0
			"platform":
				if ln == 1 and sim.s > g.s0 - 3.0 and sim.s < L.length - KakekomiSim.DOOR_ZONE - 1.0 \
						and kind != "sloppy" and not _slip("yellow", 0.3):
					pen += 2.5
	# walls
	var first_hit := horizon + 0.5
	var tau := 0.0
	while tau <= horizon:
		var ps := sim.s + vp * tau + KakekomiSim.PLAYER_D
		if L.blocked(ln, ps):
			first_hit = minf(first_hit, tau)
			break
		tau += 0.1
	# people and things
	for o in sim.obs:
		if not o.active or o.hit or o.kind == "rider":
			continue
		var k: Dictionary = KakekomiSim.KINDS.get(o.kind, {})
		if k.get("low", false) and kind == "good":
			continue  # we hop over those
		var ox: float = o.x
		if o.has("drift_to") and int(o.drift) in [1, 2]:
			ox = float(o.drift_to) * KakekomiLevel.LANE_W
		if o.kind == "trolley":
			ox = o.x  # crossing: treat where it is now, look again soon
		var reach_x: float = (o.w + KakekomiSim.PLAYER_W) * 0.5 + 0.12
		var reach_s: float = (o.d + KakekomiSim.PLAYER_D) * 0.5 + 0.25
		tau = 0.0
		while tau <= horizon:
			var ps := sim.s + vp * tau
			var os: float = o.cs + float(o.v) * tau
			var ox_t := ox
			if o.kind == "trolley" and o.crossing:
				ox_t = o.x + (1.25 if float(o.lane) < 0.0 else -1.25) * tau
			if absf(ox_t - lx) < reach_x and absf(os - ps) < reach_s:
				first_hit = minf(first_hit, tau)
				break
			tau += 0.1
	return first_hit - pen
