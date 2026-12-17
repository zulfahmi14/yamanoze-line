extends SceneTree
## Tuning table for Norikae Dash! (not part of CI):  godot --headless -s tests/norikae_tune.gd
## Per morning and variant: the par (route finder), then each bot's arrival, spare minutes,
## result and stars, and the route it took.

const KINDS := ["planner", "greedy", "naive"]


func _initialize() -> void:
	for n in range(1, NorikaeLevels.COUNT + 1):
		var L := NorikaeLevels.get_level(n)
		print("Lv%d  %s → %s  deadline %s" % [n, L.home, L.office, NorikaeNetwork.clock(L.deadline)])
		for vi in L.variants.size():
			var par := NorikaeSim.compute_par(L, vi)
			print("  v%d start %s  par %s (spare %d)" % [vi, NorikaeNetwork.clock(L.variants[vi].start),
				NorikaeNetwork.clock(par), int(L.deadline - par)])
			for kind in KINDS:
				var s := run_bot(L, vi, kind)
				var route := []
				for h in s.history:
					route.append("%s:%s %s→%s" % [h.line, h.kind, h.from, h.to])
				print("    %-8s %s %-11s %d★  %s" % [kind, NorikaeNetwork.clock(s.office_t) if s.finished else "--:--",
					s.result, s.stars(), ", ".join(route)])
	quit(0)


static func run_bot(level: NorikaeLevel, vi: int, kind: String) -> NorikaeSim:
	var s := NorikaeSim.new(level, vi)
	var bot := NorikaeBot.new(kind)
	var guard := 0
	while not s.finished and guard < 20000:
		bot.act(s, 0.1)
		s.step(0.1)
		guard += 1
	return s
