class_name KakekomiWorld
extends Node3D
## 3D side of Kakekomi!: the station, you (running), the people on the way, the chase camera.
## Reads everything from KakekomiSim each frame; never changes the rules.

var level: KakekomiLevel
var sim: KakekomiSim
var station: KakekomiStation
var player: Passenger
var camera: Camera3D
var npcs: Array = []  # parallel to sim.obs: {node, people:[Passenger], phase, mark}
var rain: CPUParticles3D

var door_override := -1.0  # >= 0: the game animates the doors itself (endings)
var _phase := 0.0
var _cam_pos := Vector3.ZERO
var _cam_y := 0.0
var _fov_boost := 0.0
var _lean := 0.0
var _last_x := 0.0
var _ending := ""  # "" | boarding | missed
var _end_t := 0.0
var _train_v := 0.0
var _rng := RandomNumberGenerator.new()
var _step_cb: Callable


func build(p_level: KakekomiLevel, p_sim: KakekomiSim, avatar: Dictionary) -> void:
	level = p_level
	sim = p_sim
	_rng.seed = 31 + level.number
	_environment()
	station = KakekomiStation.new()
	add_child(station)
	station.build(level)
	player = Passenger.new().build({
		"suit": avatar.shirt, "tie": avatar.tie, "backpack": true, "skin": Passenger.SKIN_TONES[0],
		"hair": Passenger.HAIR_TONES[0], "hair_style": "short"})
	add_child(player)
	for o in sim.obs:
		npcs.append(_make_npc(o))
	_platform_crowd()
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 74.0
	camera.near = 0.1
	camera.far = 400.0
	add_child(camera)
	camera.current = true
	if level.theme == "rain":
		_make_rain()
	_cam_y = level.height_at(0.0)
	update_world(0.0)


## Called for each footstep (for the step sound).
func on_step(cb: Callable) -> void:
	_step_cb = cb


# ------------------------------------------------------------------ environment

func _environment() -> void:
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	match level.theme:
		"morning", "river":
			env.background_mode = Environment.BG_SKY
			var sky := Sky.new()
			var mat := ProceduralSkyMaterial.new()
			mat.sky_top_color = Color("4e9be0")
			mat.sky_horizon_color = Color("d9ecfa")
			mat.ground_horizon_color = Color("d9ecfa")
			mat.ground_bottom_color = Color("6b7a5a")
			sky.sky_material = mat
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("eef2f6")
			env.ambient_light_energy = 0.7
			sun.light_energy = 0.9
			sun.light_color = Color("fff1dd")
			sun.rotation_degrees = Vector3(-40, -60, 0)
			env.fog_enabled = true
			env.fog_light_color = Color("d9ecfa")
			env.fog_density = 0.004
		"rain":
			env.background_mode = Environment.BG_SKY
			var sky2 := Sky.new()
			var mat2 := ProceduralSkyMaterial.new()
			mat2.sky_top_color = Color("6d7680")
			mat2.sky_horizon_color = Color("a9b0b7")
			mat2.ground_horizon_color = Color("a9b0b7")
			mat2.ground_bottom_color = Color("4a4f55")
			sky2.sky_material = mat2
			env.sky = sky2
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("dde3ea")
			env.ambient_light_energy = 0.75
			sun.light_energy = 0.35
			sun.rotation_degrees = Vector3(-60, -30, 0)
			env.fog_enabled = true
			env.fog_light_color = Color("9aa2aa")
			env.fog_density = 0.018
		_:
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("20242a")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("fff6e8") if level.theme == "rush" else Color("eef3ff")
			env.ambient_light_energy = 0.75
			sun.light_energy = 0.3
			sun.rotation_degrees = Vector3(-70, -20, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 3.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(sun)


func _make_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 420
	rain.lifetime = 0.7
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(7, 0.2, 12)
	rain.direction = Vector3(0.08, -1, 0)
	rain.spread = 2.0
	rain.gravity = Vector3(0, -12, 0)
	rain.initial_velocity_min = 11.0
	rain.initial_velocity_max = 13.0
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.42, 0.012)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.82, 0.88, 0.95, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = m
	rain.mesh = drop
	add_child(rain)


# ------------------------------------------------------------------ people

func _make_npc(o: Dictionary) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var people: Array = []
	var kind: String = o.kind
	var away: bool = float(o.v) < 0.0
	var opts := Scenery._random_commuter(_rng)
	match kind:
		"walker", "rider":
			opts.pose = "idle" if _rng.randf() < 0.7 or kind == "walker" else "phone"
			if kind == "rider" and float(o.v) <= KakekomiSim.ESC_SPEED + 0.01:
				opts.pose = ["idle", "phone", "phone"][_rng.randi() % 3]
			people.append(_person(root, opts, Vector3.ZERO, away))
		"phone":
			opts.pose = "phone"
			people.append(_person(root, opts, Vector3.ZERO, away))
		"umbrella":
			opts.pose = "idle"
			opts.umbrella = [Color("2f5f9e"), Color("d94a4a"), Color("1f2126"), Color("f2c230"), Color(0.9, 0.95, 1.0)][_rng.randi() % 5]
			people.append(_person(root, opts, Vector3.ZERO, away))
		"group":
			for gx in [-0.8, 0.0, 0.8]:
				var o2 := Scenery._random_commuter(_rng)
				o2.pose = "idle"
				var pp := _person(root, o2, Vector3(gx, 0, _rng.randf_range(-0.15, 0.15)), away)
				pp.neck.rotation.y = -gx * 0.6  # chatting to each other
				people.append(pp)
		"suitcase":
			opts.pose = "idle"
			var pp2 := _person(root, opts, Vector3(0, 0, -0.3), away)
			people.append(pp2)
			var case := MeshKit.add(root, MeshKit.box(Vector3(0.38, 0.6, 0.24)),
				MeshKit.mat([Color("c0392b"), Color("2f5f9e"), Color("e8e4da")][_rng.randi() % 3], 0.4), Vector3(0.12, 0.36, 0.35))
			MeshKit.add(case, MeshKit.cyl(0.012, 0.012, 0.5), MeshKit.mat(Color("2b2f36"), 0.4), Vector3(0, 0.5, -0.08), Vector3(-0.5, 0, 0))
		"stroller":
			opts.body = "woman"
			opts.hair_style = "long"
			opts.pose = "idle"
			var mom := _person(root, opts, Vector3(0, 0, 0.35), away)
			mom.shoulder_l.rotation.x = 0.9
			mom.shoulder_r.rotation.x = 0.9
			people.append(mom)
			var st := Node3D.new()
			st.position = Vector3(0, 0, -0.35)
			root.add_child(st)
			var frame := MeshKit.mat(Color("2b2f36"), 0.4, 0.4)
			MeshKit.add(st, MeshKit.box(Vector3(0.45, 0.3, 0.7)), MeshKit.mat(Color("e98aa0"), 0.6), Vector3(0, 0.55, 0))
			MeshKit.add(st, MeshKit.sphere(0.3, 12), MeshKit.mat(Color("d97a90"), 0.6), Vector3(0, 0.72, 0.18), Vector3.ZERO, Vector3(0.8, 0.7, 0.8))
			for wx in [-0.2, 0.2]:
				for wz in [-0.28, 0.28]:
					MeshKit.add(st, MeshKit.cyl(0.08, 0.08, 0.04, 10), frame, Vector3(wx, 0.08, wz), Vector3(0, 0, PI / 2))
			MeshKit.add(st, MeshKit.box(Vector3(0.45, 0.03, 0.03)), frame, Vector3(0, 0.98, 0.5))
		"elder":
			opts.hair = Color("cfcfcf")
			opts.hair_style = "short"
			opts.pose = "idle"
			opts.stoop = 0.35
			opts.cane = true
			opts.height = 0.92
			opts.suit = [Color("6b5a4e"), Color("7a7f86"), Color("4a5a4a")][_rng.randi() % 3]
			people.append(_person(root, opts, Vector3.ZERO, away))
		"staff", "trolley":
			opts.body = "man"
			opts.suit = Color("23324a")
			opts.cap = Color("23324a")
			opts.pose = "idle"
			var staff := _person(root, opts, Vector3.ZERO, false)
			people.append(staff)
			if kind == "trolley":
				var dir := 1.0 if float(o.lane) < 0.0 else -1.0
				staff.facing = -PI / 2 * dir
				staff.rotation.y = staff.facing
				staff.position = Vector3(-dir * 0.45, 0, 0)
				staff.shoulder_l.rotation.x = 0.8
				staff.shoulder_r.rotation.x = 0.8
				var cart := Node3D.new()
				cart.position = Vector3(dir * 0.3, 0, 0)
				root.add_child(cart)
				MeshKit.add(cart, MeshKit.box(Vector3(0.9, 0.06, 0.6)), MeshKit.mat(Color("7a8088"), 0.5, 0.5), Vector3(0, 0.25, 0))
				for bx in [-0.2, 0.2]:
					MeshKit.add(cart, MeshKit.box(Vector3(0.38, 0.32, 0.5)), MeshKit.mat(Color("c9a26b"), 0.9), Vector3(bx, 0.45, 0))
				MeshKit.add(cart, MeshKit.box(Vector3(0.3, 0.26, 0.4)), MeshKit.mat(Color("b8935e"), 0.9), Vector3(0, 0.74, 0))
				for wx in [-0.38, 0.38]:
					for wz in [-0.24, 0.24]:
						MeshKit.add(cart, MeshKit.cyl(0.06, 0.06, 0.04, 8), MeshKit.mat(Color("1b1f24"), 0.5), Vector3(wx, 0.06, wz), Vector3(PI / 2, 0, 0))
		"bag":
			MeshKit.add(root, MeshKit.box(Vector3(0.42, 0.3, 0.26)), MeshKit.mat(Color("3a2e2a"), 0.6), Vector3(0, 0.15, 0))
			MeshKit.add(root, MeshKit.box(Vector3(0.3, 0.2, 0.2)), MeshKit.mat(Color("5a4a3e"), 0.6), Vector3(0.08, 0.38, 0.02), Vector3(0, 0.4, 0))
		"puddle":
			var water := StandardMaterial3D.new()
			water.albedo_color = Color(0.25, 0.32, 0.4, 0.75)
			water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			water.roughness = 0.03
			water.metallic = 0.5
			MeshKit.add(root, MeshKit.cyl(0.5, 0.5, 0.01, 20), water, Vector3(0, 0.012, 0), Vector3.ZERO, Vector3(o.w, 1, o.d))
	# "!" over phone walkers just before they step into your lane
	var mark: Label3D = null
	if o.has("drift_to"):
		mark = Label3D.new()
		mark.text = "!"
		mark.font = UI.bold_font()
		mark.font_size = 96
		mark.pixel_size = 0.006
		mark.modulate = UI.YELLOW
		mark.outline_size = 18
		mark.outline_modulate = Color(0.5, 0.1, 0.1)
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.position = Vector3(0, 2.15, 0)
		mark.visible = false
		root.add_child(mark)
	return {"node": root, "people": people, "phase": _rng.randf() * TAU, "mark": mark, "bump": 0.0}


func _person(parent: Node3D, opts: Dictionary, pos: Vector3, away: bool) -> Passenger:
	var pp := Passenger.new()
	pp.facing = PI if away else 0.0
	pp.build(opts)
	pp.position = pos
	parent.add_child(pp)
	return pp


## People waiting along the left side of the platform (they never move into the lanes).
func _platform_crowd() -> void:
	var g := level.first("platform")
	if g.is_empty():
		return
	var y := level.height_at(g.s0)
	var n := int(4 + level.crowd * 14)
	for i in n:
		var o := Scenery._random_commuter(_rng)
		var pp := Passenger.new()
		pp.facing = PI / 2 + _rng.randf_range(-0.5, 0.5)  # facing the train
		pp.build(o)
		var s: float = lerpf(g.s0 + 4.0, level.length + 6.0, _rng.randf())
		pp.position = Vector3(-KakekomiStation.HALF_W + 0.5 + _rng.randf() * 0.3, y, -s)
		add_child(pp)


# ------------------------------------------------------------------ frame update

func update_world(delta: float) -> void:
	var s := sim.s
	var y := level.height_at(s)
	station.animate(delta)
	station.set_doors(door_override if door_override >= 0.0 else sim.door_gap())
	# --- you
	var hop_h := 0.0
	if sim.hop > 0.0:
		var u := 1.0 - sim.hop / KakekomiSim.HOP_TIME
		hop_h = 4.0 * 0.42 * u * (1.0 - u)
	var on_stand := level.kind_at(s) == "escalator" and sim.lane == -1
	if _ending == "":
		player.position = Vector3(sim.x, y + hop_h, -s)
		var speed01 := clampf(sim.v / KakekomiSim.SPRINT, 0.0, 1.0)
		var running := sim.v > KakekomiSim.WALK + 0.3
		var moving_self := sim.v > 0.1 and not on_stand
		if moving_self:
			_phase += sim.v * delta * (2.3 if running else 2.9)
			if int(_phase / PI) != int((_phase - sim.v * delta * (2.3 if running else 2.9)) / PI) and _step_cb.is_valid():
				_step_cb.call(running)
		player.walk_cycle(_phase, clampf(speed01 * 1.3, 0.0, 1.0) if moving_self else 0.0, running)
		if sim.exhausted:
			player.spine.rotation.x = -0.4  # out of breath
		# lean into lane changes, jolt back when you bump into something
		var vx := (sim.x - _last_x) / maxf(delta, 0.001)
		_lean = lerpf(_lean, clampf(-vx * 0.05, -0.25, 0.25), clampf(delta * 10.0, 0.0, 1.0))
		player.rotation = Vector3(0.3 if sim.stagger > 0.0 else 0.0, 0.0, _lean)
		var arms_out := 1.1 if sim.stagger > 0.0 else 0.08
		player.shoulder_l.rotation.z = lerpf(player.shoulder_l.rotation.z, -arms_out, clampf(delta * 12.0, 0.0, 1.0))
		player.shoulder_r.rotation.z = lerpf(player.shoulder_r.rotation.z, arms_out, clampf(delta * 12.0, 0.0, 1.0))
	_last_x = sim.x
	_update_ending(delta, y)
	# --- people
	var near0 := s - 10.0
	var near1 := s + 46.0
	for i in npcs.size():
		var o: Dictionary = sim.obs[i]
		var n: Dictionary = npcs[i]
		var node: Node3D = n.node
		var vis: bool = o.active and o.cs > near0 and o.cs < near1
		# never let someone stand between the camera and you (escalator queues)
		if vis and o.cs < s - 0.2 and o.cs > s - 4.2 and absf(o.x - sim.x) < 0.8:
			vis = false
		node.visible = vis
		if not vis:
			continue
		node.position = Vector3(o.x, level.height_at(o.cs), -o.cs)
		var walking: bool = absf(float(o.v)) > 0.05 and not (o.kind == "rider" and float(o.v) <= KakekomiSim.ESC_SPEED + 0.01)
		if o.kind == "trolley":
			walking = o.crossing and absf(o.x) < 3.39
		if walking:
			n.phase += (absf(float(o.v)) if o.kind != "trolley" else 1.25) * delta * 2.9
		for pp in n.people:
			(pp as Passenger).walk_cycle(n.phase, 0.8 if walking else 0.0)
		if n.mark:
			n.mark.visible = KakekomiSim.drifting(o)
		# a little jolt when you bump into them
		if n.bump > 0.0:
			n.bump = maxf(0.0, n.bump - delta)
			node.rotation.z = sin(n.bump * 30.0) * n.bump * 0.3
	# --- rain only falls outside
	if rain:
		var out := level.first("outdoor")
		rain.emitting = not out.is_empty() and s < float(out.s1) + 2.0
		rain.position = Vector3(0, y + 7.5, -s - 7.0)
	_update_camera(delta, y)


func _update_camera(delta: float, y: float) -> void:
	_cam_y = lerpf(_cam_y, y, clampf(delta * 4.0, 0.0, 1.0)) if delta > 0.0 else y
	var sprint01 := clampf((sim.v - KakekomiSim.WALK) / (KakekomiSim.SPRINT - KakekomiSim.WALK), 0.0, 1.0)
	_fov_boost = lerpf(_fov_boost, sprint01 * 7.0, clampf(delta * 3.0, 0.0, 1.0))
	camera.fov = 72.0 + _fov_boost
	var s := sim.s
	var cam_s := s - 3.7
	# stay under the ceiling (stairs and escalators change the height under the camera)
	var top := minf(level.height_at(cam_s), level.height_at(s)) + KakekomiStation.CEIL - 0.3
	# on an escalator sit right behind the player, between the handrails
	var on_esc := level.kind_at(s) == "escalator" or level.kind_at(cam_s) == "escalator"
	var target := Vector3(sim.x * (1.0 if on_esc else 0.55), minf(_cam_y + 2.3, top), -cam_s)
	if _ending == "boarding":
		target = Vector3(1.2, _cam_y + 2.4, -s + 3.2)
	_cam_pos = target if delta <= 0.0 else _cam_pos.lerp(target, clampf(delta * 8.0, 0.0, 1.0))
	camera.position = _cam_pos
	var look := Vector3(sim.x * 0.3, _cam_y + 0.7, -s - 6.5)
	if _ending == "boarding":
		look = Vector3(3.0, _cam_y + 1.0, -s - 1.5)
	camera.look_at(look, Vector3.UP)


# ------------------------------------------------------------------ events & endings

func on_event(e: Dictionary) -> void:
	match str(e.type):
		"gate_error":
			for g in level.segments:
				if g.kind == "gate" and absf(g.s0 - sim.s) < 3.0:
					station.gate_error(g.s0, int(e.lane))
		"bump":
			# jolt the nearest person
			var best := -1
			var bd := 3.0
			for i in sim.obs.size():
				var o: Dictionary = sim.obs[i]
				var d: float = absf(o.cs - sim.s) + absf(o.x - sim.x) * 0.5
				if o.hit and d < bd:
					bd = d
					best = i
			if best >= 0:
				npcs[best].bump = 0.5


func start_ending(how: String) -> void:
	_end_t = 0.0
	_ending = "missed" if how == "missed" else "boarding"


func _update_ending(delta: float, y: float) -> void:
	if _ending == "":
		return
	_end_t += delta
	if _ending == "boarding":
		# turn right and step into the car
		var u := clampf(_end_t / 0.9, 0.0, 1.0)
		player.rotation = Vector3(0, lerp_angle(0.0, -PI / 2, u), 0)
		player.position = Vector3(lerpf(sim.x, KakekomiStation.TRAIN_X0 + 0.6, smoothstep(0.0, 1.0, u)), y, -sim.s)
		_phase += delta * 9.0 * (1.0 - u)
		player.walk_cycle(_phase, 0.6 * (1.0 - u))
	else:
		# too late: stand there while the train leaves
		player.walk_cycle(0.0, 0.0)
		player.spine.rotation.x = -0.35
		player.neck.rotation.x = 0.3
		if _end_t > 0.4:
			_train_v = minf(_train_v + delta * 2.5, 12.0)
			station.train.position.z -= _train_v * delta
