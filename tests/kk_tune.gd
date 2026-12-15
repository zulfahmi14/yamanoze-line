extends SceneTree
## Quick tuning table for Kakekomi! (not part of CI):  godot --headless -s tests/kk_tune.gd

func _initialize() -> void:
	for n in range(1, KakekomiLevels.COUNT + 1):
		var line := "Lv%d " % n
		for kind in ["good", "casual", "novice", "sloppy", "idle"]:
			var cleared := 0
			var stars := 0
			var tl := 0.0
			var bumps := 0
			var info := ""
			for sd in 5:
				var sim := run_bot(KakekomiLevels.get_level(n), kind, sd)
				cleared += int(sim.boarded)
				stars += sim.stars()
				tl += sim.time_left()
				bumps += sim.bumps
				info = "%s/%s" % [sim.arrival, sim.gate_errors]
			line += " %s %d/5 st%.1f left%.1f b%.1f |" % [kind, cleared, stars / 5.0, tl / 5.0, bumps / 5.0]
		print(line)
	quit(0)


static func run_bot(level: KakekomiLevel, kind: String, sd: int) -> KakekomiSim:
	var sim := KakekomiSim.new(level)
	var bot := KakekomiBot.new(kind, sd)
	var dt := 1.0 / 60.0
	while not sim.finished:
		bot.act(sim, dt)
		sim.step(dt)
	return sim
