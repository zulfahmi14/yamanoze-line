extends SceneTree
## Quick tuning table for Seat Hunter! (not part of CI):  godot --headless -s tests/seat_tune.gd
## Per level: each bot plays every variant with 5 seeds. w = wins, st = average stars,
## f = average times fooled, l = seats lost to someone else, v = manners violations,
## ex = exhausted (stamina ran out), min = lowest stamina on average.

const KINDS := ["good", "casual", "chaser", "random", "idle"]


func _initialize() -> void:
	for n in range(1, SeatLevels.COUNT + 1):
		var L := SeatLevels.get_level(n)
		print("Lv%d  (%d variants, seeds %s)" % [n, L.variants.size(), L.variants.map(func(v): return v.seed)])
		for kind in KINDS:
			var line := "  %-7s" % kind
			var tot := 0
			var tot_w := 0
			for vi in L.variants.size():
				var w := 0
				var st := 0
				var f := 0
				var l := 0
				var vio := 0
				var ex := 0
				var low := 0.0
				for sd in 5:
					var sim := run_bot(L, vi, kind, sd)
					w += int(sim.result == "seated")
					st += sim.stars()
					f += sim.fooled
					l += sim.lost
					vio += sim.violations
					ex += int(sim.result == "exhausted")
					low += sim.min_stamina
				tot += 5
				tot_w += w
				line += "  v%d w%d/5 st%.1f f%.1f l%.1f v%d ex%d min%d%% |" % [vi, w, st / 5.0, f / 5.0, l / 5.0, vio, ex, int(low / 5.0 * 100.0)]
			print(line, "  total %d%%" % int(100.0 * tot_w / tot))
	quit(0)


static func run_bot(level: SeatLevel, variant: int, kind: String, sd: int) -> SeatSim:
	var sim := SeatSim.new(level, variant, sd)
	var bot := SeatBot.new(kind, sd)
	var dt := 1.0 / 60.0
	var guard := 0
	while not sim.finished and guard < 60 * 600:
		bot.act(sim, dt)
		sim.step(dt)
		guard += 1
	return sim
