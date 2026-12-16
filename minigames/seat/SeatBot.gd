class_name SeatBot
extends RefCounted
## Computer players for Seat Hunter!, used by the tests (difficulty tuning) and the smoke test.
## They only use what a player can see: the hint events (`cue`, `stand`...), never the script.
##   good   : sees subtle hints, reacts in 0.35 s, knows couples free the partner's seat, adds up
##            hints (one LCD glance or fidget is not enough), ignores people who stand up without
##            any hint (fakers), waits near the middle, gives the seat at once
##   casual : misses subtle hints, reacts in 1 s, walks at most 4 seats, gives the seat a bit late
##   chaser : sees everything but goes to the latest hint of any kind, and to anyone standing up
##   random : wanders to a random seat every few seconds, gives the seat half the time
##   idle   : never moves, never gives the seat

var kind := "good"
var rng := RandomNumberGenerator.new()
var read := 0.9
var reaction := 0.35
var reach := 6.0
var threshold := 0.4
var evidence := {}
var _pending: Array = []
var _think := 0.0
var _offer_wait := 0.0
var _hop := -1
var _plan := -1


func _init(p_kind := "good", seed_value := 1) -> void:
	kind = p_kind
	rng.seed = seed_value * 7907 + 3
	match kind:
		"casual":
			read = 0.55
			reaction = 1.0
			reach = 4.0
			threshold = 0.6
		"chaser":
			read = 1.0
			reaction = 0.4
			threshold = 0.05
		"random", "idle":
			read = 0.0


func act(sim: SeatSim, dt: float) -> void:
	if sim.finished or kind == "idle":
		return
	_think -= dt
	if sim.hop != _hop:
		_hop = sim.hop
		evidence = {}
		_pending.clear()
		_plan = -1
	_observe(sim)
	if sim.can_offer():
		_offer_wait += dt
		var wait := 0.3 if kind in ["good", "chaser"] else 1.5
		if kind == "random":
			wait = 2.0 if rng.randf() < 0.5 else 99.0
		if _offer_wait >= wait:
			sim.request_offer()
			_offer_wait = 0.0
	else:
		_offer_wait = 0.0
	if sim.is_seated():
		return
	var you := sim.player()
	if kind == "random":
		if _think <= 0.0:
			_think = rng.randf_range(2.0, 4.0)
			sim.request_move(rng.randi_range(0, SeatSim.SEATS - 1))
		return
	# a seat that is free right now and close enough
	for s in SeatSim.SEATS:
		if sim.seat_occ[s] == -1 and absf(you.pos - s) <= 2.0:
			sim.request_move(s)
			return
	var best := -1
	var best_v := threshold
	for s in evidence:
		var v: float = evidence[s]
		if v < best_v or absf(float(s) - you.pos) > reach:
			continue
		if sim.seat_occ[s] >= 0 and sim.people[sim.seat_occ[s]].role != "sitter":
			continue
		if kind == "chaser":
			continue  # chooses by recency below
		if sim._standing_at(s, 0):
			continue  # somebody is already waiting in front of that seat
		best_v = v
		best = s
	if kind == "chaser":
		best = _plan
	if best >= 0 and best != int(you.target):
		sim.request_move(best)
	elif best < 0 and kind == "good" and _think <= 0.0:
		# nothing to go for yet: wait near the middle, so every seat is a short walk away
		_think = 1.0
		var spot := -1
		for d in [0, -1, 1, -2, 2]:
			var s2: int = 3 + d
			if not sim._standing_at(s2, 0):
				spot = s2
				break
		if spot >= 0 and absf(you.target - 3.0) > 1.01:
			sim.request_move(spot)


func _observe(sim: SeatSim) -> void:
	var now := sim.t
	for e in sim.events:
		match str(e.type):
			"cue":
				if float(e.strength) >= 1.0 - read:
					var seat: int = int(e.frees) if kind == "good" else int(e.seat)
					_pending.append([now + reaction, seat, float(e.value)])
			"stand":
				var v := 1.0
				if kind == "good" and float(evidence.get(int(e.frees), 0.0)) < 0.2:
					v = 0.0  # standing up without any hint before: probably just stretching
				_pending.append([now + reaction * 0.5, int(e.frees), v])
	var i := 0
	while i < _pending.size():
		var p: Array = _pending[i]
		if p[0] <= now:
			evidence[p[1]] = float(evidence.get(p[1], 0.0)) + float(p[2])
			if kind == "chaser" and float(p[2]) > 0.0:
				_plan = int(p[1])
			_pending.remove_at(i)
		else:
			i += 1


