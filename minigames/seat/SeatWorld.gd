class_name SeatWorld
extends Node3D
## The 3D view of Seat Hunter!: a cut-away commuter car (TrainWorld with 4 doors, no roof and
## no near wall) travelling station by station, the 7-seat bench across the aisle, and everybody
## the SeatSim knows about. The camera looks at the bench from above the near side, so people
## standing in front of the bench stay below the seated people's hands and laps (the hints!).

const DOORS4 := [-7.5, -2.5, 2.5, 7.5]
const BENCH_X := -0.98  # seated people (TrainWorld: HALF_W - 0.42)
const STAND_X := 0.25  # people standing in front of the bench (a bit toward the camera)
## Two people never stand inside each other: whoever got there first stands right in front of the
## seat, the next one waits half a step behind (toward the aisle) and a bit to the side, like a queue.
const ROW_DX := 0.42  # one row further into the aisle
const ROW_DZ := 0.22  # and a little sideways, so both faces stay visible
const BODY_GAP := 0.46  # people closer than this along the bench go to different rows
const MAX_ROWS := 3
const SEAT_W := 3.46 / 7.0
const Z0 := 1.73  # seat 0 is at +Z (left on screen), seat 6 at -Z
const CAM_POS := Vector3(1.55, 4.0, 0.0)
const CAM_LOOK := Vector3(-0.8, 0.62, 0.0)
const THEMES := {"city": "city", "river": "river", "rain": "suburb", "rush": "rush"}

var level: SeatLevel
var sim: SeatSim
var train: TrainWorld
var camera: Camera3D
var nodes := {}  # person id -> Passenger
var marker: Node3D
var nap := false  # seated at the end: the camera drifts, the train speeds on
var _motion: TrainMotion
var _hop_built := -1
var _route_t := 0.0
var _walk_phase := {}
var _t := 0.0
var _cam_zoom := 0.0
var _cam_focus := 0.0
var _rows := {}  # person id -> row in front of the bench (0 = right at the seat)


func build(p_level: SeatLevel, p_sim: SeatSim, avatar: Dictionary) -> void:
	level = p_level
	sim = p_sim
	train = TrainWorld.new()
	train.doors_z = DOORS4
	train.cutaway = true
	train.with_people = false
	add_child(train)
	var first := hop_level(0)
	_motion = TrainMotion.new(first)
	train.build(first, avatar, _motion)
	_hop_built = 0
	if level.theme == "rain":
		_rainy_sky()
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 56.0
	camera.near = 0.1
	camera.far = 500.0
	train.car.add_child(camera)
	camera.transform = Transform3D(Basis.looking_at(CAM_LOOK - CAM_POS, Vector3.UP), CAM_POS)
	camera.current = true
	for p in sim.people:
		_ensure(p, avatar)
	marker = _make_marker()
	train.car.add_child(marker)
	_update_people(0.0)
	_update_lcd()


## The ride between two stations, as a Tsurikawa! LevelData so the train and scenery can be reused.
func hop_level(h: int) -> LevelData:
	var L := LevelData.new()
	L.number = level.number * 10 + h
	L.from_station = level.stations[h]
	L.to_station = level.stations[mini(h + 1, level.stations.size() - 1)]
	L.duration = level.run_time
	L.scenery = THEMES.get(level.theme, "city")
	L.sway_waves = [Vector3(0.35, 0.21, float(h)), Vector3(0.18, 0.47, 1.3)]
	L.joint_interval = 2.3
	L.joint_strength = 0.4
	L.crowd = 0.0
	var dir := 1 if h % 2 == 0 else -1
	L.events = [{"t": level.run_time * 0.35, "type": LevelData.Ev.CURVE, "dir": dir, "strength": 1.0, "len": 3.5}]
	return L


func _rainy_sky() -> void:
	for c in train.get_children():
		if c is WorldEnvironment:
			var env: Environment = c.environment
			var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = Color("7d8792")
			sky_mat.sky_horizon_color = Color("b9c0c7")
			env.fog_light_color = sky_mat.sky_horizon_color
			env.fog_density = 0.006
		elif c is DirectionalLight3D:
			c.light_energy = 0.55
			c.shadow_enabled = false


static func z_of(pos: float) -> float:
	return Z0 - SEAT_W * (pos + 0.5)


# ================================================================== people

func _ensure(p: Dictionary, avatar := {}) -> Passenger:
	if nodes.has(p.id):
		return nodes[p.id]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.look) * 31 + 7
	var o := Scenery._random_commuter(rng)
	match str(p.role):
		"player":
			o = {"suit": avatar.get("shirt", Color("2f3b52")), "tie": avatar.get("tie", Color("d94a4a")),
				"backpack": true, "skin": Passenger.SKIN_TONES[0], "hair": Passenger.HAIR_TONES[0], "hair_style": "short"}
		"sitter":
			o["seated"] = true
			_props_for(p.spec, o, rng)
		"priority":
			match str(p.kind):
				"elder":
					o["hair"] = Color("d8d8d4")
					o["hair_style"] = "short"
					o["stoop"] = 0.32
					o["cane"] = true
					o["height"] = 0.92
					o["suit"] = Color("6b5a4e")
				"pregnant":
					o["body"] = "woman"
					o["maternity"] = true
					o["suit"] = Color("e9c9d6")
					o["hair_style"] = "long"
				"injured":
					o["sling"] = true
	var m := Passenger.new()
	m.facing = -PI / 2 if p.state == "seated" else PI / 2
	m.build(o)
	train.car.add_child(m)
	if p.state == "seated":
		m.position = Vector3(BENCH_X, 0, z_of(p.seat))
	else:
		m.position = Vector3(STAND_X, 0, z_of(p.pos))
		if str(o.get("pose", "idle")) == "idle" and p.role != "priority":
			m.update_arms(0.0, true, 1.0)  # hand on a strap
	nodes[p.id] = m
	_walk_phase[p.id] = rng.randf() * TAU
	return m


## Visual props that match the hints this person will give.
func _props_for(spec: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var bag_colors := [Color("6b4a2e"), Color("2b2f36"), Color("8a3a3a"), Color("3a5a7a"), Color("c9b48a")]
	var style := str(spec.get("style", ""))
	if int(spec.get("leave", 0)) == 0:
		style = ""
	match style:
		"phone", "subtle":
			o["pose"] = "phone"
			o["lap_bag"] = bag_colors[rng.randi() % bag_colors.size()]
		"book":
			o["pose"] = "read"
		"earphones":
			o["earphones"] = true
			o["pose"] = "phone" if rng.randf() < 0.5 else "idle"
			o["lap_bag"] = bag_colors[rng.randi() % bag_colors.size()]
		"jacket":
			o["lap_jacket"] = [Color("3a3f47"), Color("7a5c3e"), Color("2f4f6f")][rng.randi() % 3]
		"bag":
			o["lap_bag"] = bag_colors[rng.randi() % bag_colors.size()]
		"sleeper":
			o["pose"] = "sleep"
		_:
			var r := rng.randf()
			o["pose"] = "phone" if r < 0.4 else ("sleep" if r < 0.55 else ("read" if r < 0.65 else "idle"))
			if rng.randf() < 0.35:
				o["lap_bag"] = bag_colors[rng.randi() % bag_colors.size()]
	if spec.has("shiver"):
		o["lap_jacket"] = Color("4a4f57")
	if spec.has("fake") and not o.has("lap_bag"):
		o["lap_bag"] = bag_colors[rng.randi() % bag_colors.size()]


func _make_marker() -> Node3D:
	## "This is you": a green ring on the floor and an arrow above your head.
	var n := Node3D.new()
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.3
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = MeshKit.emissive(UI.LED_GREEN, 1.2)
	ring.position = Vector3(0, 0.02, 0)
	ring.scale = Vector3(1, 0.15, 1)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	var arrow := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.11
	cone.bottom_radius = 0.0
	cone.height = 0.2
	cone.radial_segments = 4
	arrow.mesh = cone
	arrow.material_override = MeshKit.emissive(UI.LED_GREEN, 1.4)
	arrow.position = Vector3(0, 2.05, 0)
	arrow.name = "Arrow"
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(arrow)
	return n


func on_event(e: Dictionary) -> void:
	match str(e.type):
		"cue":
			if nodes.has(e.id):
				(nodes[e.id] as Passenger).play_action(str(e.kind), 0.35 + 0.65 * level.cue_scale)
		"stand":
			if nodes.has(e.id):
				(nodes[e.id] as Passenger).set_seated(false, 0.45)
		"sit_back":
			if nodes.has(e.id):
				(nodes[e.id] as Passenger).set_seated(true, 0.45)
		"board":
			_ensure(sim.people[e.id])
		"doors_open", "doors_close":
			_cam_zoom = 1.0 if e.type == "doors_open" else 0.0


# ================================================================== per frame

func update_world(delta: float) -> void:
	_t += delta
	if sim.phase == "run" and sim.hop != _hop_built:
		_hop_built = sim.hop
		var L := hop_level(sim.hop)
		_motion = TrainMotion.new(L)
		train.set_route(L, _motion)
		_update_lcd()
	if nap:
		_route_t = minf(_route_t + delta * 2.5, level.run_time)
	elif sim.phase == "run":
		_route_t = sim.phase_t
	else:
		_route_t = level.run_time
	var push := _motion.push(_route_t) * 0.6 if sim.phase == "run" or nap else Vector2.ZERO
	train.update_world(delta, push, _route_t, 0.0)
	_update_people(delta)
	_update_camera(delta)
	if int(_t * 2.0) != int((_t - delta) * 2.0):
		_update_lcd()


func _update_lcd() -> void:
	var lang := "ja" if int(_t / 2.5) % 2 == 0 else "en"
	var nxt := mini(sim.hop + 1, level.stations.size() - 1)
	var text := ("次は %s" if lang == "ja" else "Next: %s") % level.station_name(nxt, lang)
	if sim.phase == "doors":
		text = level.station_name(sim.last_stop, lang)
	train.set_next_station(text)


## Who stands in which row: people who have been standing still the longest get the front row,
## people walking past go around them. Rows are kept while they stay free (no flicker).
func _layout_rows() -> void:
	var standing: Array = []
	for p in sim.people:
		if p.state == "standing":
			standing.append(p)
	standing.sort_custom(func(a, b):
		var ma: bool = absf(a.pos - a.target) > 0.0
		var mb: bool = absf(b.pos - b.target) > 0.0
		if ma != mb:
			return mb  # still people first
		if a.arrived_t != b.arrived_t:
			return a.arrived_t < b.arrived_t
		return a.id < b.id)
	var placed: Array = []  # per row: positions along the bench
	for r in MAX_ROWS:
		placed.append([])
	var rows := {}
	for p in standing:
		var want: Array = [int(_rows.get(p.id, 0))]
		for r in MAX_ROWS:
			if r != want[0]:
				want.append(r)
		var chosen := MAX_ROWS - 1
		for r in want:
			var free := true
			for z in placed[r]:
				if absf(float(z) - p.pos) * SEAT_W < BODY_GAP:
					free = false
					break
			if free:
				chosen = r
				break
		# never sit in a back row when the front row is free
		if chosen > 0:
			var front_free := true
			for z in placed[0]:
				if absf(float(z) - p.pos) * SEAT_W < BODY_GAP:
					front_free = false
					break
			if front_free:
				chosen = 0
		placed[chosen].append(p.pos)
		rows[p.id] = chosen
	_rows = rows


func _stand_spot(p: Dictionary) -> Vector3:
	var row := int(_rows.get(p.id, 0))
	# lean toward the middle of the bench (the camera sees the ends at an angle)
	var z := z_of(p.pos)
	var side := -signf(z) if absf(z) > 0.1 else (1.0 if int(p.id) % 2 == 0 else -1.0)
	return Vector3(STAND_X + ROW_DX * row, 0, z_of(p.pos) + side * ROW_DZ * row)


func _update_people(delta: float) -> void:
	var k := 1.0 - exp(-delta * 8.0) if delta > 0.0 else 1.0
	_layout_rows()
	for p in sim.people:
		if not nodes.has(p.id):
			if p.state == "gone":
				continue
			_ensure(p)
		var m: Passenger = nodes[p.id]
		match str(p.state):
			"gone":
				m.queue_free()
				nodes.erase(p.id)
				continue
			"seated":
				if not m.seated:
					m.set_seated(true, 0.4)
				var target := Vector3(BENCH_X, 0, z_of(p.seat))
				m.position = m.position.lerp(target, k)
				_turn(m, -PI / 2, delta)
			_:
				if m.seated:
					m.set_seated(false, 0.4)
				var target := Vector3(STAND_X + ROW_DX * 1.5, 0, z_of(p.pos)) if p.state == "exiting" else _stand_spot(p)
				var moving: bool = absf(p.pos - p.target) > 0.02
				m.position = m.position.lerp(target, minf(1.0, k * 1.6))
				var face := PI / 2
				if moving:
					face = 0.0 if p.target > p.pos else PI
				_turn(m, face, delta)
				if moving or p.state == "exiting":
					_walk_phase[p.id] = float(_walk_phase.get(p.id, 0.0)) + delta * 9.0
					m.walk_cycle(_walk_phase[p.id], 0.8)
				else:
					m.walk_cycle(0.0, 0.0)
		if p.role == "player":
			marker.position = Vector3(m.position.x, 0, m.position.z)
			marker.visible = p.state != "seated" or not nap
			var arrow: Node3D = marker.get_node("Arrow")
			arrow.position.y = (1.45 if p.state == "seated" else 2.05) + sin(_t * 4.0) * 0.05
			arrow.rotation.y = _t * 1.5
			# tired legs: you wobble
			m.rotation.x = sin(_t * 2.3) * 0.05 if p.state == "standing" and sim.tired else 0.0
	# passengers sway with the train
	var push := _motion.push(_route_t) * 0.6 if sim.phase == "run" else Vector2.ZERO
	for id in nodes:
		var m2: Passenger = nodes[id]
		if not m2.seated:
			m2.rotation.z = -push.x * 0.03
		else:
			m2.rotation.z = -push.x * 0.012


func _turn(m: Passenger, face: float, delta: float) -> void:
	m.facing = lerp_angle(m.facing, face, 1.0 - exp(-delta * 10.0) if delta > 0.0 else 1.0)
	m.rotation.y = m.facing


func _update_camera(delta: float) -> void:
	# a little closer when the doors open (the scramble), drift to the player while napping
	var z_target := _cam_zoom * 0.12
	_cam_focus = lerpf(_cam_focus, z_target, 1.0 - exp(-delta * 3.0))
	var you: Dictionary = sim.player()
	var look := CAM_LOOK
	var pos := CAM_POS.lerp(CAM_LOOK, _cam_focus)
	if nap:
		var z := z_of(float(you.seat))
		pos = CAM_POS.lerp(Vector3(-0.6, 1.0, z), 0.35)
		look = Vector3(-0.9, 0.9, z)
	camera.transform = camera.transform.interpolate_with(
		Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos), 1.0 - exp(-delta * 4.0) if delta > 0.0 else 1.0)


# ================================================================== screen helpers (HUD)

## Screen position above a person's head (for hint bubbles and speech balloons).
func head_screen(id: int) -> Vector2:
	if not nodes.has(id):
		return Vector2(-1000, -1000)
	var m: Passenger = nodes[id]
	var h := 1.42 if m.seated else 2.0
	return camera.unproject_position(m.global_position + Vector3(0, h, 0))


## Screen x of the place in front of seat i (for the tap pads and tapping the 3D view).
func seat_screen(i: int) -> Vector2:
	var p := train.car.global_transform * Vector3(BENCH_X + 0.3, 0.75, z_of(i))
	return camera.unproject_position(p)


func seat_at_screen(at: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in SeatSim.SEATS:
		var d := absf(seat_screen(i).x - at.x)
		if d < best_d:
			best_d = d
			best = i
	return best
