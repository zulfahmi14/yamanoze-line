extends SceneTree
## Smoke test: opens every screen and plays a few seconds of each level with a bot.
## Run:  godot --headless -s tests/smoke.gd     (exit code 0 = ok)
## With a display it also saves screenshots to user://shots/ when SHOTS=1.

var shots := OS.get_environment("SHOTS") == "1"
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(shot_name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://shots")
	img.save_png("user://shots/%s.png" % shot_name)
	print("shot ", shot_name)


var _router


func _open(path: String, params := {}) -> Node:
	_router.params = params
	change_scene_to_file(path)
	await _wait(0.6)
	return current_scene


func _run() -> void:
	await process_frame
	var GameState = root.get_node("GameState")
	var TiltInput = root.get_node("TiltInput")
	var SceneRouter = root.get_node("SceneRouter")
	_router = SceneRouter
	GameState.profile.name = "Yama"
	if OS.get_environment("SMOKE_ONLY") == "kk":
		await _kakekomi()
		print("SMOKE OK" if errors == 0 else "SMOKE FAILED")
		quit(0 if errors == 0 else 1)
		return
	if OS.get_environment("SMOKE_ONLY") == "seat":
		await _seat()
		print("SMOKE OK" if errors == 0 else "SMOKE FAILED")
		quit(0 if errors == 0 else 1)
		return
	if OS.get_environment("SMOKE_ONLY") == "norikae":
		await _norikae()
		print("SMOKE OK" if errors == 0 else "SMOKE FAILED")
		quit(0 if errors == 0 else 1)
		return
	for lang in ["ja", "en"]:
		GameState.set_language(lang)
		await _open("res://scenes/login/Login.tscn")
		await _shot("login_" + lang)
		await _open("res://scenes/hub/Hub.tscn")
		await _shot("hub_" + lang)
	await _open("res://scenes/settings/Settings.tscn")
	await _shot("settings")
	await _open("res://scenes/credits/Credits.tscn")
	await _open("res://minigames/tsurikawa/LevelSelect.tscn")
	await _shot("levels")
	for n in [1, 3, 5]:
		var game = await _open("res://minigames/tsurikawa/TsurikawaGame.tscn", {"level": n})
		await _shot("intro_%d" % n)
		game._start_calibration()
		await _wait(1.6)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < (9000 if n == 1 else 4000):
			var th: Vector2 = game.sim.model.theta
			TiltInput.touch_active = true
			TiltInput.touch_value = clampf(-(2.5 * th.x + game.sim.model.omega.x), -1, 1)
			await process_frame
		await _shot("play_%d" % n)
		game.sim.model.fallen = true
		await _wait(2.6)
		await _shot("result_%d" % n)
		TiltInput.touch_active = false
	await _kakekomi()
	await _seat()
	await _norikae()
	print("SMOKE OK" if errors == 0 else "SMOKE FAILED")
	quit(0 if errors == 0 else 1)


func _seat() -> void:
	# Seat Hunter!: every level played to the end by a bot (fast-forwarded)
	await _open("res://minigames/seat/LevelSelect.tscn")
	await _shot("seat_levels")
	for n in range(1, 6):
		var game = await _open("res://minigames/seat/SeatGame.tscn", {"level": n, "variant": 0})
		await _shot("seat_intro_%d" % n)
		game.bot = SeatBot.new("good", 1)
		game._start()
		var marks := [3.0, game.level.run_time - 3.0, game.level.run_time + 1.0]
		var k := 0
		var t0 := Time.get_ticks_msec()
		var sat_shot := false
		Engine.time_scale = 4.0
		while game.state != 3 and Time.get_ticks_msec() - t0 < 90000:  # 3 = RESULT
			if k < marks.size() and game.sim.t >= marks[k]:
				Engine.time_scale = 1.0
				await _shot("seat_play_%d_%d" % [n, k])
				Engine.time_scale = 4.0
				k += 1
			if not sat_shot and game.sim.is_seated():
				sat_shot = true
				Engine.time_scale = 1.0
				await _wait(0.3)
				await _shot("seat_sat_%d" % n)
				Engine.time_scale = 4.0
			await process_frame
		Engine.time_scale = 1.0
		await _wait(1.6)
		await _shot("seat_result_%d" % n)
		if game.state != 3:
			print("  FAIL: Seat Hunter Lv%d never reached the result screen" % n)
			errors += 1
		elif game.sim.result != "seated":
			print("  FAIL: Seat Hunter Lv%d: the good bot did not get a seat" % n)
			errors += 1
	root.get_node("AudioManager").stop_loop()
	await _wait(1.5)  # let the last sound effects finish


func _norikae() -> void:
	# Norikae Dash!: every level played to the office by the route-finder bot
	await _open("res://minigames/transfer/LevelSelect.tscn")
	await _shot("nk_levels")
	for n in range(1, 6):
		root.get_node("GameState").set_language("ja" if n % 2 == 0 else "en")  # both languages on screen
		var game = await _open("res://minigames/transfer/NorikaeGame.tscn", {"level": n, "variant": 0})
		await _shot("nk_intro_%d" % n)
		game._start()
		# a drawn plan before leaving (shown as the player would draw it)
		var best: Dictionary = game.sim.best_route()
		game.sim.set_plan(best.legs, int(best.legs[0].run))
		if game.level.cars and best.legs.size() > 1:
			game.sim.choose_car(NorikaeNetwork.best_car(best.legs[1].from, best.legs[0].line, best.legs[1].line))
		await _wait(0.4)
		await _shot("nk_plan_%d" % n)
		game.bot = NorikaeBot.new("planner")
		var t0 := Time.get_ticks_msec()
		var ride_shot := false
		var news_shot := false
		var news_n: int = game.sim.known_events().size()
		Engine.time_scale = 3.0
		while game.state != 3 and Time.get_ticks_msec() - t0 < 90000:  # 3 = RESULT
			if not ride_shot and game.sim.state == "ride" and game.sim.run_i > 0:
				ride_shot = true
				Engine.time_scale = 1.0
				await _shot("nk_ride_%d" % n)
				Engine.time_scale = 3.0
			if not news_shot and game.sim.known_events().size() > news_n:
				news_shot = true
				Engine.time_scale = 1.0
				await _wait(0.4)
				await _shot("nk_news_%d" % n)
				Engine.time_scale = 3.0
			await process_frame
		Engine.time_scale = 1.0
		await _wait(1.6)
		await _shot("nk_result_%d" % n)
		if game.state != 3:
			print("  FAIL: Norikae Dash Lv%d never reached the result screen" % n)
			errors += 1
		elif game.sim.result != "ontime":
			print("  FAIL: Norikae Dash Lv%d: the route finder was not on time (%s)" % [n, game.sim.result])
			errors += 1
	root.get_node("AudioManager").stop_loop()
	await _wait(1.5)  # let the last sound effects finish


func _kakekomi() -> void:
	# Kakekomi!: every level played to the end by a bot
	await _open("res://scenes/hub/Hub.tscn")
	await _shot("hub_kk")
	await _open("res://minigames/kakekomi/LevelSelect.tscn")
	await _shot("kk_levels")
	for n in range(1, 6):
		var game = await _open("res://minigames/kakekomi/KakekomiGame.tscn", {"level": n})
		await _shot("kk_intro_%d" % n)
		game.bot = KakekomiBot.new("good", 1)
		game._countdown()
		await _wait(3.3)
		Engine.time_scale = 2.0
		var marks := [8.0]
		for g in game.level.segments:
			if g.kind in ["gate", "branch"]:
				marks.append(g.s0 - 5.0)
			elif g.kind in ["stairs", "escalator"]:
				marks.append(g.s0 + 3.0)
			elif g.kind == "platform":
				marks.append(g.s0 + 10.0)
		marks.append(game.level.length - 6.0)
		marks.sort()
		var k := 0
		var t0 := Time.get_ticks_msec()
		while game.state != 4 and Time.get_ticks_msec() - t0 < 60000:  # 4 = RESULT
			if k < marks.size() and game.sim.s >= marks[k]:
				await _shot("kk_play_%d_%d" % [n, k])
				k += 1
			if game.state == 3 and k <= marks.size():  # ENDING
				await _wait(0.5)
				await _shot("kk_end_%d" % n)
				k = marks.size() + 1
			await process_frame
		Engine.time_scale = 1.0
		await _wait(1.6)
		await _shot("kk_result_%d" % n)
		if game.state != 4:
			print("  FAIL: Kakekomi Lv%d never reached the result screen" % n)
			errors += 1
