class_name TrainWorld
extends Node3D
## The 3D world: a detailed commuter car that really travels along the route (TrackPath)
## through the scenery, the people inside it, lights, the passenger camera and the
## driver's-window camera used by the rails-ahead view.
##
## Options (set before build(); defaults = Tsurikawa!):
##   doors_z      door positions along the car (4 doors = 7-seat benches like real commuter cars)
##   cutaway      dollhouse view: no roof / ceiling and only the far (-X) side, so a camera outside
##                the near wall can look at the bench (Seat Hunter!)
##   with_people  build the player and the seated / standing passengers

const HALF_W := 1.4
const HEIGHT := 2.3
const HALF_LEN := 10.0
const BAR_X := 0.55
const FLOOR_Y := 1.15  # car floor above the ground
const DOORS := [-6.5, 0.0, 6.5]
const DOOR_W := 1.3
const WIN_LO := 0.92
const WIN_HI := 1.72

var path: TrackPath
var scenery: Scenery
var car: Node3D
var cam_rig: Node3D
var camera: Camera3D
var front_camera: Camera3D
var player: Passenger
var npcs: Array[Passenger] = []
var standing_npcs: Array[Passenger] = []
var pusher: Passenger
var straps: Array[Node3D] = []
var lcds: Array[Label3D] = []
var _strap_angle := Vector2.ZERO
var _strap_vel := Vector2.ZERO
var _shake := 0.0
var _sway_cam := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _level: LevelData
var _t := 0.0
var doors_z: Array = DOORS.duplicate()
var cutaway := false
var with_people := true


func build(level: LevelData, avatar: Dictionary, motion: TrainMotion = null) -> void:
	_level = level
	_rng.seed = 1000 + level.number
	if motion == null:
		motion = TrainMotion.new(level)
	path = TrackPath.new(motion)
	_build_environment()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(path, level)
	car = Node3D.new()
	add_child(car)
	_build_shell()
	_build_windows_and_doors()
	_build_seats()
	_build_ceiling()
	_build_ads()
	_build_straps_and_racks()
	_build_ends()
	if with_people:
		player = Passenger.new().build({
			"suit": avatar.shirt, "tie": avatar.tie, "backpack": true, "skin": Passenger.SKIN_TONES[0],
			"hair": Passenger.HAIR_TONES[0], "hair_style": "short"})
		car.add_child(player)
		_build_npcs(level.crowd)
	cam_rig = Node3D.new()
	add_child(cam_rig)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 78.0
	camera.near = 0.05
	camera.far = 600.0
	cam_rig.add_child(camera)
	camera.position = Vector3(0, 2.02, 2.05)
	camera.look_at_from_position(camera.position, Vector3(0, 0.95, -1.6), Vector3.UP)
	camera.current = true
	front_camera = Camera3D.new()
	front_camera.fov = 62.0
	front_camera.near = 0.1
	front_camera.far = 900.0
	front_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_update_transforms(0.0, Vector2.ZERO, 0.0)


## The driver's-window camera is only put in the tree by the rails-ahead view (Tsurikawa!):
## free it with the world when nobody used it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(front_camera) and not front_camera.is_inside_tree():
		front_camera.free()


## Rebuild the track + scenery for another ride (Seat Hunter! goes station by station).
func set_route(level: LevelData, motion: TrainMotion = null) -> void:
	_level = level
	if motion == null:
		motion = TrainMotion.new(level)
	if scenery:
		scenery.queue_free()
	path = TrackPath.new(motion)
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(path, level)
	_update_transforms(0.0, Vector2.ZERO, 0.0)


# ================================================================== environment

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	match _level.scenery:
		"rush":
			mat.sky_top_color = Color("e98a52")
			mat.sky_horizon_color = Color("fde2c0")
		_:
			mat.sky_top_color = Color("4e9be0")
			mat.sky_horizon_color = Color("d9ecfa")
	mat.ground_bottom_color = Color("6b7a5a")
	mat.ground_horizon_color = mat.sky_horizon_color
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.ambient_light_sky_contribution = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.tonemap_white = 3.0
	env.fog_enabled = true
	env.fog_light_color = mat.sky_horizon_color
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -55, 0) if _level.scenery != "rush" else Vector3(-18, -70, 0)
	sun.light_energy = 1.0
	sun.light_color = Color("fff1dd") if _level.scenery != "rush" else Color("ffcf99")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


# ================================================================== car interior

func _m(c: Color, rough := 0.75, metal := 0.0) -> StandardMaterial3D:
	return MeshKit.mat(c, rough, metal)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(parent, MeshKit.box(size), mat, pos, rot)


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(parent, MeshKit.cyl(r, r, h, 10), mat, pos, rot)


func _sides() -> Array:
	return [-1.0] if cutaway else [-1.0, 1.0]


func _segments() -> Array:
	## [z_start, z_end] of the wall pieces between doors.
	var out := []
	var z := -HALF_LEN
	for d in doors_z:
		out.append([z, d - DOOR_W * 0.5])
		z = d + DOOR_W * 0.5
	out.append([z, HALF_LEN])
	return out


func _build_shell() -> void:
	var floor_m := MeshKit.mat(Color.WHITE, 0.9, 0.0, "res://assets/textures/floor.png", Vector3(3, 20, 1))
	_box(car, Vector3(HALF_W * 2, 0.1, HALF_LEN * 2), Vector3(0, -0.05, 0), floor_m)
	# yellow-dotted floor strips at every door
	var yellow := _m(Color("f2c230"), 0.6)
	for d in doors_z:
		for side in _sides():
			_box(car, Vector3(0.12, 0.012, DOOR_W), Vector3(side * (HALF_W - 0.12), 0.006, d), yellow)
	# roof (outside) so the sun casts real window light patches inside
	if not cutaway:
		_box(car, Vector3(HALF_W * 2 + 0.2, 0.12, HALF_LEN * 2 + 0.2), Vector3(0, HEIGHT + 0.12, 0), _m(Color("c0c4c8")))
	# under-floor body (seen from the platform at stations)
	_box(car, Vector3(HALF_W * 2 + 0.1, 0.9, HALF_LEN * 2), Vector3(0, -0.55, 0), _m(Color("4a5057"), 0.8, 0.3))


func _build_windows_and_doors() -> void:
	var wall_m := MeshKit.mat(Color.WHITE, 0.8, 0.0, "res://assets/textures/wall.png", Vector3(4, 1, 1))
	var green := _m(ArtStyle.LINE_GREEN, 0.6)
	var frame := _m(Color("8d959d"), 0.4, 0.6)
	var blind := _m(Color("e9e1cf"), 0.95)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.9, 0.95, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	for side in _sides():
		var x: float = side * HALF_W
		# upper wall + green line, continuous
		_box(car, Vector3(0.06, HEIGHT - WIN_HI, HALF_LEN * 2), Vector3(x, (HEIGHT + WIN_HI) * 0.5, 0), wall_m)
		_box(car, Vector3(0.07, 0.06, HALF_LEN * 2), Vector3(x - side * 0.002, WIN_HI + 0.08, 0), green)
		for seg in _segments():
			var z0: float = seg[0]
			var z1: float = seg[1]
			var length := z1 - z0
			var zc := (z0 + z1) * 0.5
			_box(car, Vector3(0.06, WIN_LO, length), Vector3(x, WIN_LO * 0.5, zc), wall_m)
			# window frame + pillars + glass
			_box(car, Vector3(0.09, 0.05, length), Vector3(x - side * 0.01, WIN_LO, zc), frame)
			_box(car, Vector3(0.09, 0.04, length), Vector3(x - side * 0.01, WIN_HI, zc), frame)
			var n := maxi(1, int(round(length / 1.7)))
			for i in n + 1:
				_box(car, Vector3(0.1, WIN_HI - WIN_LO, 0.1), Vector3(x - side * 0.01, (WIN_LO + WIN_HI) * 0.5, z0 + length * i / n), frame)
			var g := _box(car, Vector3(0.01, WIN_HI - WIN_LO, length), Vector3(x, (WIN_LO + WIN_HI) * 0.5, zc), glass)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# roller blinds: rolled up, a few half down on the sunny side
			for i in n:
				var wz0 := z0 + length * i / n
				var wz1 := z0 + length * (i + 1) / n
				_cyl(car, 0.025, wz1 - wz0 - 0.12, Vector3(x - side * 0.05, WIN_HI - 0.04, (wz0 + wz1) * 0.5), blind, Vector3(PI / 2, 0, 0))
				if side > 0 and _rng.randf() < 0.35:
					var drop := 0.2 + _rng.randf() * 0.25
					_box(car, Vector3(0.01, drop, wz1 - wz0 - 0.14), Vector3(x - side * 0.05, WIN_HI - 0.04 - drop * 0.5, (wz0 + wz1) * 0.5), blind)
		# doors: two stainless leaves with tall windows you can see out of
		for d in doors_z:
			var leaf_m := _m(Color("c4cad0"), 0.35, 0.7)
			for leaf in [-1.0, 1.0]:
				var lz: float = d + leaf * DOOR_W * 0.25
				var lw := DOOR_W * 0.5 - 0.01
				_box(car, Vector3(0.05, 0.98, lw), Vector3(x, 0.49, lz), leaf_m)
				_box(car, Vector3(0.05, 0.22, lw), Vector3(x, 1.86, lz), leaf_m)
				_box(car, Vector3(0.05, 0.8, 0.08), Vector3(x, 1.38, lz - leaf * (lw * 0.5 - 0.04)), leaf_m)
				_box(car, Vector3(0.05, 0.8, 0.06), Vector3(x, 1.38, lz + leaf * (lw * 0.5 - 0.03)), leaf_m)
				var dg := _box(car, Vector3(0.01, 0.8, lw - 0.14), Vector3(x, 1.38, lz), glass)
				dg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# door sticker (hands caution) as a small yellow circle
				MeshKit.add(car, MeshKit.cyl(0.05, 0.05, 0.006, 12), _m(Color("f2c230")),
					Vector3(x - side * 0.03, 1.12, lz), Vector3(0, 0, PI / 2))
			_box(car, Vector3(0.06, 1.97, 0.03), Vector3(x - side * 0.005, 0.985, d), _m(Color("1e2226"), 0.6))
			_box(car, Vector3(0.08, 0.1, DOOR_W + 0.12), Vector3(x - side * 0.01, 2.02, d), frame)
			# above-door info screen (LCD) showing the next station
			_box(car, Vector3(0.06, 0.2, 0.72), Vector3(x - side * 0.04, 2.15, d), _m(Color("1a1d21"), 0.4))
			var scr := _box(car, Vector3(0.01, 0.16, 0.66), Vector3(x - side * 0.075, 2.15, d), MeshKit.emissive(Color("0c1a2a"), 0.5))
			scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var lab := Label3D.new()
			lab.font = load("res://assets/fonts/MPLUSRounded1c-ExtraBold.ttf")
			lab.font_size = 40
			lab.pixel_size = 0.0022
			lab.modulate = Color("ffd08a")
			lab.outline_size = 0
			lab.position = Vector3(x - side * 0.082, 2.15, d)
			lab.rotation = Vector3(0, -side * PI / 2, 0)
			lab.text = ""
			car.add_child(lab)
			lcds.append(lab)
			# emergency intercom button
			_box(car, Vector3(0.03, 0.12, 0.08), Vector3(x - side * 0.03, 1.3, d + DOOR_W * 0.5 + 0.12), _m(Color("f2c230")))


func _build_seats() -> void:
	var fabric := MeshKit.mat(Color.WHITE, 0.95, 0.0, "res://assets/textures/seat_fabric.png", Vector3(2, 2, 1))
	var priority := MeshKit.mat(Color.WHITE, 0.95, 0.0, "res://assets/textures/priority_fabric.png", Vector3(2, 2, 1))
	var base := _m(Color("3b4148"), 0.7)
	var panel := _m(Color("dfe3e6"), 0.5, 0.2)
	var steel := _m(Color("cfd4d8"), 0.25, 0.8)
	for side in _sides():
		for seg in _segments():
			var z0: float = seg[0] + 0.12
			var z1: float = seg[1] - 0.12
			var length := z1 - z0
			if length < 1.0:
				continue
			var is_priority := absf(z0) > 6.0 or absf(z1) > 9.0
			if doors_z != DOORS:
				is_priority = length < 2.5  # the short benches at the car ends
			var fab := priority if is_priority else fabric
			var sx: float = side * (HALF_W - 0.3)
			_box(car, Vector3(0.46, 0.36, length), Vector3(sx, 0.2, (z0 + z1) * 0.5), base)
			# individual cushions, ~0.46 m per person
			var count := maxi(1, int(length / 0.46))
			var w := length / count
			for i in count:
				var cz := z0 + w * (i + 0.5)
				_box(car, Vector3(0.48, 0.09, w - 0.025), Vector3(sx, 0.425, cz), fab)
			_box(car, Vector3(0.08, 0.48, length), Vector3(side * (HALF_W - 0.08), 0.72, (z0 + z1) * 0.5), fab, Vector3(0, 0, side * 0.08))
			# side partitions + grab pole at bench ends
			for pz in [z0 - 0.04, z1 + 0.04]:
				_box(car, Vector3(0.55, 0.75, 0.04), Vector3(side * (HALF_W - 0.32), 0.72, pz), panel)
				_cyl(car, 0.022, HEIGHT, Vector3(side * (HALF_W - 0.62), HEIGHT * 0.5, pz), steel)
			# middle pole splitting long benches (3 + 4 seats)
			if count >= 6:
				_cyl(car, 0.02, HEIGHT - 0.45, Vector3(side * (HALF_W - 0.6), 0.45 + (HEIGHT - 0.45) * 0.5, z0 + w * 3), steel)
			if is_priority:
				# priority seat sign on the window pillar
				_box(car, Vector3(0.01, 0.12, 0.2), Vector3(side * (HALF_W - 0.05), WIN_HI + 0.15, (z0 + z1) * 0.5), _m(Color("e07b39")))


func _build_ceiling() -> void:
	if cutaway:
		for z in [-4.0, 4.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(0, 2.2, z)
			l.omni_range = 7.0
			l.light_energy = 0.55
			l.light_color = Color("f4f8ff")
			car.add_child(l)
		return
	var ceil_m := _m(Color("f3f5f6"), 0.8)
	_box(car, Vector3(HALF_W * 2, 0.06, HALF_LEN * 2), Vector3(0, HEIGHT, 0), ceil_m)
	for side in [-1.0, 1.0]:
		# angled cove between wall and ceiling
		_box(car, Vector3(0.42, 0.04, HALF_LEN * 2), Vector3(side * 1.2, HEIGHT - 0.1, 0), ceil_m, Vector3(0, 0, side * 0.45))
		# light covers
		var light_m := MeshKit.emissive(Color("fbfdff"), 1.6)
		var lc := _box(car, Vector3(0.16, 0.035, HALF_LEN * 2 - 0.6), Vector3(side * 0.78, HEIGHT - 0.03, 0), light_m)
		lc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# central AC duct with slot grilles and round vents
	var duct := _m(Color("e6e9eb"), 0.7)
	_box(car, Vector3(0.52, 0.08, HALF_LEN * 2 - 0.4), Vector3(0, HEIGHT - 0.06, 0), duct)
	var slot := _m(Color("6b737a"), 0.6)
	for side in [-1.0, 1.0]:
		_box(car, Vector3(0.03, 0.01, HALF_LEN * 2 - 0.8), Vector3(side * 0.2, HEIGHT - 0.105, 0), slot)
	var z := -HALF_LEN + 1.5
	while z < HALF_LEN - 1.0:
		MeshKit.add(car, MeshKit.cyl(0.11, 0.13, 0.03, 16), _m(Color("d5d9dc"), 0.5), Vector3(0, HEIGHT - 0.115, z))
		MeshKit.add(car, MeshKit.cyl(0.07, 0.07, 0.032, 12), slot, Vector3(0, HEIGHT - 0.115, z))
		z += 2.6
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.0, -2.0)
	lamp.omni_range = 9.0
	lamp.light_energy = 0.7
	lamp.light_color = Color("f4f8ff")
	car.add_child(lamp)
	var lamp2 := lamp.duplicate()
	lamp2.position = Vector3(0, 2.0, 5.0)
	car.add_child(lamp2)


func _build_ads() -> void:
	var names := ["homes", "coffee", "english", "onsen", "ramen", "anime"]
	# framed ads above the windows (both walls)
	var k := 0
	for side in _sides():
		for seg in _segments():
			var z0: float = seg[0] + 0.3
			var z1: float = seg[1] - 0.3
			var z := z0
			while z + 0.66 <= z1:
				var n: String = names[(k * 7 + int(side * 3)) % names.size()]
				var q := QuadMesh.new()
				q.size = Vector2(0.64, 0.2)
				var mi := MeshKit.add(car, q, MeshKit.mat(Color.WHITE, 0.6, 0.0, "res://assets/textures/adw_%s.png" % n),
					Vector3(side * (HALF_W - 0.05), 2.03, z + 0.33), Vector3(0.2, -side * PI / 2, 0))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				z += 0.75
				k += 1
	# hanging ads (中吊り) over the aisle, double-sided, not right in front of the player
	var hz := -HALF_LEN + 1.8
	var j := 0
	while hz < HALF_LEN - 1.0 and not cutaway:
		if hz < -1.5 or hz > 3.5:
			var holder := Node3D.new()
			holder.position = Vector3(0, 2.04, hz)
			car.add_child(holder)
			_box(holder, Vector3(0.62, 0.012, 0.012), Vector3(0, 0.15, 0), _m(Color("9aa1a8"), 0.4, 0.6))
			for face in [0.0, PI]:
				var q := QuadMesh.new()
				q.size = Vector2(0.56, 0.28)
				var mi := MeshKit.add(holder, q, MeshKit.mat(Color.WHITE, 0.7, 0.0,
					"res://assets/textures/ad_%s.png" % names[(j + int(face)) % names.size()]),
					Vector3(0, 0, 0.002 if face == 0.0 else -0.002), Vector3(0, face, 0))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			straps.append(holder)  # they swing with the train too
			j += 1
		hz += 3.2


func _build_straps_and_racks() -> void:
	var band := _m(ArtStyle.LINE_GREEN, 0.7)
	var ring_m := _m(Color("f4f4f0"), 0.35)
	var steel := _m(Color("cfd4d8"), 0.25, 0.8)
	for side in _sides():
		_cyl(car, 0.018, HALF_LEN * 2, Vector3(side * BAR_X, 1.97, 0), steel, Vector3(PI / 2, 0, 0))
		# bar hangers
		var hz := -HALF_LEN + 1.0
		while hz < HALF_LEN:
			_cyl(car, 0.01, HEIGHT - 1.97, Vector3(side * BAR_X, (HEIGHT + 1.97) * 0.5, hz), steel)
			hz += 2.5
		# luggage rack above the seats: three rods + brackets
		for i in 3:
			_cyl(car, 0.012, HALF_LEN * 2 - 0.4, Vector3(side * (HALF_W - 0.1 - i * 0.12), 1.82, 0), steel, Vector3(PI / 2, 0, 0))
		var bz := -HALF_LEN + 0.6
		while bz < HALF_LEN:
			_box(car, Vector3(0.34, 0.02, 0.025), Vector3(side * (HALF_W - 0.2), 1.83, bz), steel)
			bz += 1.2
		# straps
		var z := -HALF_LEN + 0.6
		while z < HALF_LEN - 0.5:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * BAR_X, 1.96, z)
			car.add_child(pivot)
			var low := absf(z) > 7.0  # lower straps in the priority area
			var strap_len := 0.24 if not low else 0.34
			_box(pivot, Vector3(0.028, strap_len, 0.01), Vector3(0, -strap_len * 0.5, 0), band)
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.052
			torus.outer_radius = 0.07
			torus.rings = 16
			torus.ring_segments = 8
			ring.mesh = torus
			ring.material_override = ring_m
			ring.rotation = Vector3(0, 0, PI / 2)
			ring.position = Vector3(0, -strap_len - 0.065, 0)
			pivot.add_child(ring)
			straps.append(pivot)
			z += 0.42


func _build_ends() -> void:
	var wall_m := MeshKit.mat(Color.WHITE, 0.8, 0.0, "res://assets/textures/wall.png", Vector3(2, 1, 1))
	var steel := _m(Color("c4cad0"), 0.35, 0.7)
	for zsign in [-1.0, 1.0]:
		var z: float = zsign * HALF_LEN
		for side in [-1.0, 1.0]:
			_box(car, Vector3(1.0, HEIGHT, 0.06), Vector3(side * 0.9, HEIGHT * 0.5, z), wall_m)
		_box(car, Vector3(0.8, 0.3, 0.06), Vector3(0, HEIGHT - 0.15, z), wall_m)
		# gangway door with a window into the next car
		_box(car, Vector3(0.8, 2.0, 0.05), Vector3(0, 1.0, z), steel)
		var win := _box(car, Vector3(0.45, 0.75, 0.055), Vector3(0, 1.4, z), MeshKit.emissive(Color("6e7f92"), 0.35))
		win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# route map above the door
		var map := Label3D.new()
		map.font = load("res://assets/fonts/MPLUSRounded1c-ExtraBold.ttf")
		map.text = "やまのぜ線  Yamanoze Line"
		map.font_size = 32
		map.pixel_size = 0.002
		map.modulate = ArtStyle.LINE_GREEN.darkened(0.45)
		map.outline_size = 0
		map.position = Vector3(0, 2.15, z - zsign * 0.04)
		map.rotation = Vector3(0, 0.0 if zsign < 0 else PI, 0)
		car.add_child(map)


# ================================================================== people

func _build_npcs(crowd: float) -> void:
	for side in [-1.0, 1.0]:
		for seg in _segments():
			var z0: float = seg[0] + 0.12
			var z1: float = seg[1] - 0.12
			var length := z1 - z0
			if length < 1.0:
				continue
			var count := maxi(1, int(length / 0.46))
			var w := length / count
			for i in count:
				if _rng.randf() > 0.3 + crowd * 0.65:
					continue
				var cz := z0 + w * (i + 0.5)
				var o := Scenery._random_commuter(_rng)
				o["seated"] = true
				if _rng.randf() < 0.25:
					o["pose"] = "sleep"
				var m := Passenger.new()
				m.facing = side * PI / 2  # front (-Z) turned toward the aisle
				m.build(o)
				m.position = Vector3(side * (HALF_W - 0.42), 0.0, cz)
				car.add_child(m)
				npcs.append(m)
	var standing := int(round(crowd * 8))
	for i in standing:
		var o := Scenery._random_commuter(_rng)
		var m := Passenger.new()
		m.facing = PI if _rng.randf() < 0.35 else 0.0
		m.build(o)
		var x := _rng.randf_range(-0.55, 0.55)
		m.position = Vector3(x, 0.0, -1.4 - i * 1.15 - _rng.randf() * 0.4)
		car.add_child(m)
		if o.pose == "idle":
			m.update_arms(0.0, true, 1.0)  # hand on a strap
		standing_npcs.append(m)
	if crowd >= 0.4:
		pusher = Passenger.new()
		var o2 := Scenery._random_commuter(_rng)
		o2["pose"] = "phone"
		pusher.build(o2)
		pusher.position = Vector3(0.75, 0, -0.35)
		car.add_child(pusher)


# ================================================================== per frame

func speed_factor(t: float, duration: float) -> float:
	return TrackPath.speed_factor(t, duration)


func set_next_station(text: String) -> void:
	for l in lcds:
		l.text = text


func _update_transforms(t: float, push: Vector2, delta: float) -> void:
	var base := path.transform_at(path.distance_at(t))
	base.origin.y = FLOOR_Y
	# car rolls / shifts with the push; small hop on rail joints
	var sway := Transform3D(Basis.from_euler(Vector3(push.y * 0.006, 0, -push.x * 0.012)),
		Vector3(push.x * 0.012, sin(_t * 60.0) * 0.006 * _shake, 0))
	car.global_transform = base * sway
	# camera follows the sway with a little lag (feels like your own body)
	var target := Vector3(push.x * 0.012, push.y * 0.006, -push.x * 0.012)
	_sway_cam = _sway_cam.lerp(target, 1.0 - exp(-delta * 9.0)) if delta > 0.0 else target
	cam_rig.global_transform = base * Transform3D(Basis.from_euler(Vector3(_sway_cam.y, 0, _sway_cam.z)),
		Vector3(_sway_cam.x, sin(_t * 60.0) * 0.004 * _shake, 0))
	if front_camera.is_inside_tree():
		front_camera.global_transform = base * Transform3D(Basis.from_euler(Vector3(-0.06, 0, _sway_cam.z * 0.5)),
			Vector3(0, 2.05, -HALF_LEN - 0.4))


func update_world(delta: float, push: Vector2, t: float, joint_kick: float) -> void:
	_t += delta
	_shake = maxf(_shake * exp(-delta * 10.0), absf(joint_kick))
	_update_transforms(t, push, delta)
	var speed := speed_factor(t, _level.duration)
	# straps & hanging ads: damped pendulums pushed the same way as the passengers
	var target := push * 0.07
	# small steps: one long frame (slow phone, fast-forward) must not make the spring blow up
	var steps := clampi(int(ceil(delta / 0.02)), 1, 30)
	var h := delta / steps
	for k in steps:
		_strap_vel += ((target - _strap_angle) * 30.0 - _strap_vel * 3.0) * h
		_strap_angle += _strap_vel * h
	if not (_strap_angle.is_finite() and _strap_vel.is_finite()):
		_strap_angle = Vector2.ZERO
		_strap_vel = Vector2.ZERO
	for i in straps.size():
		var s := straps[i]
		var wobble := sin(_t * 3.0 + i * 0.7) * 0.02 * speed
		s.rotation.z = -_strap_angle.x - wobble
		s.rotation.x = -_strap_angle.y
	for m in npcs:
		m.passive_sway(push, 0.4)
	for m in standing_npcs:
		m.passive_sway(push, 1.6)


func update_pusher(dir: float, amount: float, delta: float) -> void:
	## The neighbour stands on the side opposite to `dir` and stumbles into you (amount 0..1).
	if pusher == null:
		return
	var target_x := -signf(dir) * 0.75 if dir != 0.0 else pusher.position.x
	pusher.position.x = move_toward(pusher.position.x, target_x, delta * 0.8)
	pusher.rotation.z = -dir * 0.5 * amount
