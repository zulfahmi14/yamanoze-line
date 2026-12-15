class_name Scenery
extends Node3D
## Static world along the route: track bed, rails, sleepers, overhead wires, stations,
## and themed surroundings (city, suburb houses, river + bridge, morning rush).
## Heavy repeated things use MultiMesh so it stays light on phones.

const RAIL_TOP := 0.4

var path: TrackPath
var level: LevelData
var theme := "city"
var rng := RandomNumberGenerator.new()
var _multi := {}  # key -> {mesh, material, transforms: Array, colors: Array}


func build(p_path: TrackPath, p_level: LevelData) -> void:
	path = p_path
	level = p_level
	theme = level.scenery
	rng.seed = 4242 + level.number
	_ground()
	_track()
	_overhead()
	_station(path.s_start, level.from_station, true)
	_station(path.s_end, level.to_station, false)
	match theme:
		"river":
			_river()
			_surroundings(["house", "tree", "apartment"], 0.6)
		"suburb":
			_surroundings(["house", "house", "tree", "tree", "apartment"], 1.0)
			_road(9.0)
			_utility_poles(7.5)
		"rush":
			_surroundings(["office", "office", "apartment", "tree"], 1.2)
			_sound_wall()
			_road(-10.0)
			_utility_poles(-8.5)
		_:
			_surroundings(["office", "apartment", "apartment", "house", "tree"], 1.1)
			_road(10.0)
			_utility_poles(8.5)
	_flush_multimeshes()


# ================================================================== helpers

## Extrude a 2D profile (x = right of travel, y = up) along the route between s0 and s1.
func extrude(profile: PackedVector2Array, s0: float, s1: float, material: Material, step := 2.0,
		uv_len := 4.0, x_offset := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var vs: Array[float] = []
	var s := s0
	while true:
		var tf := path.transform_at(s)
		var ring: Array[Vector3] = []
		for p in profile:
			ring.append(tf * Vector3(p.x + x_offset, p.y, 0.0))
		rings.append(ring)
		vs.append((s - s0) / uv_len)
		if s >= s1:
			break
		s = minf(s + step, s1)
	var n := profile.size()
	for r in rings.size() - 1:
		var a: Array = rings[r]
		var b: Array = rings[r + 1]
		for i in n - 1:
			var u0 := float(i) / (n - 1)
			var u1 := float(i + 1) / (n - 1)
			# clockwise = front face in Godot (profiles run left -> right over the top)
			st.set_uv(Vector2(u0, vs[r])); st.add_vertex(a[i])
			st.set_uv(Vector2(u1, vs[r + 1])); st.add_vertex(b[i + 1])
			st.set_uv(Vector2(u1, vs[r])); st.add_vertex(a[i + 1])
			st.set_uv(Vector2(u0, vs[r])); st.add_vertex(a[i])
			st.set_uv(Vector2(u0, vs[r + 1])); st.add_vertex(b[i])
			st.set_uv(Vector2(u1, vs[r + 1])); st.add_vertex(b[i + 1])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	if n == 2:  # flat strips / fences: visible from both sides
		var m2: StandardMaterial3D = (material as StandardMaterial3D).duplicate()
		m2.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m2
	add_child(mi)
	return mi


func _put(key: String, mesh: Mesh, material: Material, xf: Transform3D, color := Color.WHITE) -> void:
	if not _multi.has(key):
		_multi[key] = {"mesh": mesh, "material": material, "xf": [], "col": []}
	_multi[key].xf.append(xf)
	_multi[key].col.append(color)


func _flush_multimeshes() -> void:
	for key in _multi:
		var d: Dictionary = _multi[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = d.mesh
		mm.instance_count = d.xf.size()
		for i in d.xf.size():
			mm.set_instance_transform(i, d.xf[i])
			mm.set_instance_color(i, d.col[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var m: StandardMaterial3D = (d.material as StandardMaterial3D).duplicate()
		m.vertex_color_use_as_albedo = true
		mmi.material_override = m
		add_child(mmi)
	_multi.clear()


func _frame(s: float, x: float, y := 0.0, yaw := 0.0) -> Transform3D:
	var tf := path.transform_at(s)
	tf.origin = tf * Vector3(x, y, 0.0)
	tf.basis = tf.basis.rotated(Vector3.UP, yaw)
	return tf


# ================================================================== ground & track

func _ground() -> void:
	var center := path.position_at(path.length() * 0.5)
	var pm := PlaneMesh.new()
	pm.size = Vector2(3200, 3200)
	var ground_color := Color("9bb47e")
	match theme:
		"rush", "city":
			ground_color = Color("a7aa98")
	var g := MeshKit.add(self, pm, MeshKit.mat(ground_color, 1.0, 0.0, "res://assets/textures/grass.png",
		Vector3(0.25, 0.25, 0.25), true), Vector3(center.x, -0.02, center.z))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _track() -> void:
	var L := path.length()
	var ballast := MeshKit.mat(Color.WHITE, 1.0, 0.0, "res://assets/textures/ballast.png", Vector3(6, 1, 1))
	extrude(PackedVector2Array([Vector2(-2.2, 0.0), Vector2(-1.5, 0.28), Vector2(1.5, 0.28), Vector2(2.2, 0.0)]),
		0.0, L, ballast, 2.0, 3.0)
	var rail := MeshKit.mat(Color("8c8f94"), 0.35, 0.8)
	for side in [-0.7175, 0.7175]:
		extrude(PackedVector2Array([Vector2(-0.04, 0.3), Vector2(-0.035, RAIL_TOP), Vector2(0.035, RAIL_TOP),
			Vector2(0.04, 0.3)]), 0.0, L, rail, 2.0, 4.0, side)
	# sleepers (concrete) every 0.6 m
	var sleeper := MeshKit.box(Vector3(2.4, 0.12, 0.22))
	var sm := MeshKit.mat(Color("b7b2aa"), 0.95)
	var s := 0.0
	while s < L:
		_put("sleeper", sleeper, sm, _frame(s, 0.0, 0.33))
		s += 0.6


func _overhead() -> void:
	## Catenary masts every 30 m with a cross beam, plus contact + messenger wires.
	var L := path.length()
	var mast := MeshKit.box(Vector3(0.28, 6.6, 0.28))
	var beam := MeshKit.box(Vector3(6.4, 0.22, 0.22))
	var mm := MeshKit.mat(Color("7d858c"), 0.6, 0.3)
	var s := 10.0
	while s < L:
		for side in [-3.0, 3.0]:
			_put("mast", mast, mm, _frame(s, side, 3.3))
		_put("beam", beam, mm, _frame(s, 0.0, 6.4))
		s += 30.0
	var wire := MeshKit.mat(Color("2b2b2b"), 0.5, 0.5)
	extrude(PackedVector2Array([Vector2(-0.012, 5.35), Vector2(-0.012, 5.38), Vector2(0.012, 5.38), Vector2(0.012, 5.35)]),
		0.0, L, wire, 4.0)
	extrude(PackedVector2Array([Vector2(-0.012, 6.15), Vector2(-0.012, 6.18), Vector2(0.012, 6.18), Vector2(0.012, 6.15)]),
		0.0, L, wire, 4.0)


# ================================================================== stations

func _station(s_center: float, names: Dictionary, is_start: bool) -> void:
	var s0 := s_center - 70.0
	var s1 := s_center + 25.0
	var concrete := MeshKit.mat(Color("c9c6bf"), 0.95)
	var yellow := MeshKit.mat(Color("f2c230"), 0.7)
	for side in [-1.0, 1.0]:
		var x0: float = side * 1.75
		var x1: float = side * 7.0
		var prof := PackedVector2Array([Vector2(x0, 0.0), Vector2(x0, 1.1), Vector2(x1, 1.1), Vector2(x1, 0.0)])
		if side < 0:
			prof = PackedVector2Array([Vector2(x1, 0.0), Vector2(x1, 1.1), Vector2(x0, 1.1), Vector2(x0, 0.0)])
		extrude(prof, s0, s1, concrete, 2.0)
		# tactile yellow line + white edge
		var yx: float = side * 2.6
		extrude(PackedVector2Array([Vector2(yx - 0.15, 1.105), Vector2(yx + 0.15, 1.105)]) if side > 0 else
			PackedVector2Array([Vector2(yx - 0.15, 1.105), Vector2(yx + 0.15, 1.105)]), s0, s1, yellow, 2.0)
		# canopy on pillars
		var pillar := MeshKit.cyl(0.12, 0.12, 2.6, 8)
		var pm := MeshKit.mat(Color("8d96a0"), 0.6, 0.3)
		var s := s0 + 6.0
		while s < s1 - 4.0:
			_put("st_pillar", pillar, pm, _frame(s, side * 4.6, 2.4))
			s += 9.0
		var roof := MeshKit.mat(Color("5d6873"), 0.7, 0.2)
		var rp := PackedVector2Array([Vector2(side * 2.2, 3.75), Vector2(side * 6.8, 3.95)])
		if side < 0:
			rp = PackedVector2Array([Vector2(side * 6.8, 3.95), Vector2(side * 2.2, 3.75)])
		extrude(rp, s0 + 4.0, s1 - 2.0, roof, 2.0)
		# station name boards (Japanese big, English small) facing the track
		for bs in [s_center - 40.0, s_center + 6.0]:
			_name_board(bs, side * 4.6, side, names)
		# shared station furniture (shared/art/StationProps.gd), all facing the track
		var face: float = -side * PI / 2
		_prop(StationProps.vending_machine(Color("2f9be0")), s_center - 20.5, side * 6.9, face)
		_prop(StationProps.vending_machine(Color("d94a4a")), s_center - 19.4, side * 6.9, face)
		for bs2 in [s_center - 30.0, s_center - 8.0]:
			_prop(StationProps.bench(1.8), bs2, side * 6.45, face)
			_prop(StationProps.bins(), bs2 + 1.9, side * 6.7, face)
		# backlit ads along the back of the platform, between the furniture
		var busy := [s_center - 40.0, s_center + 6.0, s_center - 20.0, s_center - 30.0, s_center - 28.1, s_center - 8.0, s_center - 6.1]
		var a_s := s0 + 8.0
		var ad_k := 0
		while a_s < s1 - 5.0:
			var free := true
			for b in busy:
				if absf(b - a_s) < 2.4:
					free = false
			if free:
				_prop(StationProps.lightbox_ad(StationProps.ADS[(ad_k + int(s_center)) % StationProps.ADS.size()], 1.6, 0.8, 1.6),
					a_s, side * 6.97, face)
				ad_k += 1
			a_s += 6.5
		# clock under the canopy, timetable on a pillar
		_prop(StationProps.clock(0.3), s_center - 14.0, side * 3.4, face, 3.78)
		var pillar_s := s0 + 6.0 + 9.0 * roundf((s_center - 24.0 - s0 - 6.0) / 9.0)  # pillars stand every 9 m from s0 + 6
		_prop(StationProps.timetable(), pillar_s, side * 4.47, face)
		# people waiting at the departure station
		if is_start:
			for k in 3:
				var p := Passenger.new()
				p.facing = side * PI / 2  # face the track
				p.build(_random_commuter(rng))
				add_child(p)
				p.global_transform = _frame(s_center - 35.0 + k * 9.0 + rng.randf() * 3.0, side * (3.4 + rng.randf()), 1.1,
					side * PI / 2)


## Place a shared prop (front = +Z) at track distance s, offset x, turned by yaw. y = platform top.
func _prop(node: Node3D, s: float, x: float, yaw: float, y := 1.1) -> void:
	add_child(node)
	node.global_transform = _frame(s, x, y, yaw)


func _name_board(s: float, x: float, side: float, names: Dictionary) -> void:
	var board := Node3D.new()
	add_child(board)
	board.global_transform = _frame(s, x, 2.6, -side * PI / 2)
	MeshKit.add(board, MeshKit.box(Vector3(2.4, 0.75, 0.06)), MeshKit.mat(Color("fbfbf8"), 0.6))
	MeshKit.add(board, MeshKit.box(Vector3(2.4, 0.08, 0.065)), MeshKit.mat(UI.GREEN, 0.6), Vector3(0, -0.3, 0))
	var ja := Label3D.new()
	ja.text = str(names.get("ja", ""))
	ja.font = load("res://assets/fonts/MPLUSRounded1c-ExtraBold.ttf")
	ja.font_size = 96
	ja.pixel_size = 0.0028
	ja.modulate = Color("1f2933")
	ja.position = Vector3(0, 0.06, 0.035)
	ja.outline_size = 0
	board.add_child(ja)
	var en := Label3D.new()
	en.text = str(names.get("en", ""))
	en.font = ja.font
	en.font_size = 48
	en.pixel_size = 0.0028
	en.modulate = Color("4a5560")
	en.position = Vector3(0, -0.2, 0.035)
	en.outline_size = 0
	board.add_child(en)
	for px in [-1.0, 1.0]:
		MeshKit.add(board, MeshKit.cyl(0.04, 0.04, 1.5), MeshKit.mat(Color("8d96a0")), Vector3(px * 1.0, -0.9, 0))


# ================================================================== surroundings

func _surroundings(kinds: Array, density: float) -> void:
	var L := path.length()
	var s := 4.0
	while s < L - 4.0:
		for side in [-1.0, 1.0]:
			if rng.randf() > 0.75 * density:
				continue
			var kind: String = kinds[rng.randi() % kinds.size()]
			var dist := 8.0 + rng.randf() * 22.0
			if kind == "tree":
				dist = 5.5 + rng.randf() * 18.0
			# keep the station areas and the river clear
			if absf(s - path.s_start) < 75.0 or absf(s - path.s_end) < 75.0:
				dist += 9.0
			var p := path.offset_point(s, side * dist)
			if path.clearance(p, s) < dist * 0.8:
				continue
			if theme == "river" and _in_river(s, dist):
				continue
			_place(kind, s, side * dist, side)
		s += 7.0 + rng.randf() * 5.0
	# far skyline so the horizon is never empty
	var far_s := 0.0
	while far_s < L:
		for side in [-1.0, 1.0]:
			var d := 60.0 + rng.randf() * 60.0
			var p := path.offset_point(far_s, side * d)
			if path.clearance(p, far_s, 200.0) > 40.0:
				var h := 10.0 + rng.randf() * (35.0 if theme in ["city", "rush"] else 14.0)
				var w := 10.0 + rng.randf() * 14.0
				var xf := _frame(far_s, side * d, h * 0.5)
				xf.basis = xf.basis.scaled(Vector3(w, h, 10.0 + rng.randf() * 10.0))
				_put("far", MeshKit.box(Vector3.ONE), MeshKit.mat(Color.WHITE, 1.0, 0.0,
					"res://assets/textures/facade_office.png", Vector3(0.12, 0.12, 0.12), true), xf,
					Color(0.78, 0.82, 0.88).lerp(Color.WHITE, rng.randf() * 0.3))
		far_s += 25.0


func _place(kind: String, s: float, x: float, side: float) -> void:
	var yaw := rng.randf_range(-0.15, 0.15)
	match kind:
		"office":
			var h := 12.0 + rng.randf() * 30.0
			var w := 8.0 + rng.randf() * 10.0
			var d := 8.0 + rng.randf() * 8.0
			var xf := _frame(s, x + side * w * 0.5, h * 0.5, yaw)
			xf.basis = xf.basis.scaled(Vector3(w, h, d))
			_put("office", MeshKit.box(Vector3.ONE), MeshKit.mat(Color.WHITE, 0.7, 0.0,
				"res://assets/textures/facade_office.png", Vector3(0.18, 0.18, 0.18), true), xf,
				Color(0.85, 0.88, 0.92).lerp(Color(1, 0.97, 0.9), rng.randf()))
		"apartment":
			var h := 8.0 + rng.randf() * 12.0
			var w := 10.0 + rng.randf() * 12.0
			var xf := _frame(s, x + side * 4.0, h * 0.5, yaw)
			xf.basis = xf.basis.scaled(Vector3(w, h, 7.0))
			_put("apartment", MeshKit.box(Vector3.ONE), MeshKit.mat(Color.WHITE, 0.9, 0.0,
				"res://assets/textures/facade_apartment.png", Vector3(0.3, 0.3, 0.3), true), xf,
				Color(1, 0.98, 0.94).lerp(Color(0.92, 0.9, 0.86), rng.randf()))
		"house":
			var w := 6.0 + rng.randf() * 3.0
			var d := 6.0 + rng.randf() * 3.0
			var h := 5.0 + rng.randf() * 1.5
			var xf := _frame(s, x + side * w * 0.5, h * 0.5, yaw)
			xf.basis = xf.basis.scaled(Vector3(w, h, d))
			var walls := [Color("f2ede3"), Color("e6dccb"), Color("d9d4cc"), Color("efe6d6"), Color("cfd6da")]
			_put("house", MeshKit.box(Vector3.ONE), MeshKit.mat(Color.WHITE, 0.95), xf, walls[rng.randi() % walls.size()])
			var rf := _frame(s, x + side * w * 0.5, h, yaw)
			rf.basis = rf.basis.scaled(Vector3(w + 0.8, 1.0, d + 0.8))
			var roofs := [Color("3e4a56"), Color("5a4036"), Color("2f3a46"), Color("6b5a4e"), Color("4d5d6e")]
			_put("roof", MeshKit.gable_roof(1.0, 1.0, 1.8), MeshKit.mat(Color.WHITE, 0.8), rf, roofs[rng.randi() % roofs.size()])
			# a small window row facing the track
			var wf := _frame(s, x + side * 0.02, h * 0.55, yaw)
			wf.basis = wf.basis.scaled(Vector3(0.08, 1.1, w * 0.5))
			_put("housewin", MeshKit.box(Vector3.ONE), MeshKit.mat(Color("6e8396"), 0.3, 0.2), wf, Color.WHITE)
		"tree":
			var h := 3.0 + rng.randf() * 4.0
			var tf := _frame(s, x, h * 0.35)
			tf.basis = tf.basis.scaled(Vector3(1, h * 0.7, 1))
			_put("trunk", MeshKit.cyl(0.18, 0.12, 1.0, 6), MeshKit.mat(Color("6b4f3a"), 0.95), tf, Color.WHITE)
			var cf := _frame(s, x, h * 0.75)
			var r := 1.4 + rng.randf() * 1.4
			cf.basis = cf.basis.scaled(Vector3(r, r * 1.15, r))
			var greens := [Color("4f7d3a"), Color("5c8c44"), Color("3f6b33"), Color("6a9a4c")]
			_put("crown", MeshKit.sphere(1.0, 10), MeshKit.mat(Color.WHITE, 0.95), cf, greens[rng.randi() % greens.size()])


func _road(x: float) -> void:
	var L := path.length()
	var asphalt := MeshKit.mat(Color.WHITE, 0.95, 0.0, "res://assets/textures/asphalt.png", Vector3(1, 1, 1))
	extrude(PackedVector2Array([Vector2(x - 3.0, 0.03), Vector2(x + 3.0, 0.03)]), 0.0, L, asphalt, 3.0, 6.0)
	var line := MeshKit.mat(Color("f4f4f0"), 0.8)
	extrude(PackedVector2Array([Vector2(x - 0.06, 0.04), Vector2(x + 0.06, 0.04)]), 0.0, L, line, 3.0)
	# fence between the road and the railway
	var fx := x - signf(x) * 3.4
	var fence := MeshKit.mat(Color("9aa3ab"), 0.6, 0.4)
	extrude(PackedVector2Array([Vector2(fx, 1.2), Vector2(fx, 1.3)]), 0.0, L, fence, 3.0)
	var post := MeshKit.cyl(0.04, 0.04, 1.3, 6)
	var s := 0.0
	while s < L:
		_put("fencepost", post, fence, _frame(s, fx, 0.65))
		s += 2.5


func _utility_poles(x: float) -> void:
	## Japanese street poles (電柱) with sagging wires: very "commuter line".
	var L := path.length()
	var pole := MeshKit.cyl(0.16, 0.12, 9.0, 8)
	var pm := MeshKit.mat(Color("a8a59c"), 0.9)
	var arm := MeshKit.box(Vector3(1.6, 0.1, 0.1))
	var s := 5.0
	while s < L:
		_put("upole", pole, pm, _frame(s, x, 4.5))
		_put("uarm", arm, MeshKit.mat(Color("5b5f63"), 0.7), _frame(s, x, 8.2))
		_put("ubox", MeshKit.box(Vector3(0.4, 0.5, 0.4)), MeshKit.mat(Color("6d7378"), 0.7), _frame(s, x + 0.25, 6.6))
		s += 32.0
	var wire := MeshKit.mat(Color("222222"), 0.6)
	for dx in [-0.6, 0.0, 0.6]:
		extrude(PackedVector2Array([Vector2(x + dx - 0.01, 8.05), Vector2(x + dx + 0.01, 8.05)]), 0.0, L, wire, 4.0)


func _sound_wall() -> void:
	var L := path.length()
	var wall := MeshKit.mat(Color("c7cbc4"), 0.95)
	var s0 := path.s_start + 40.0
	var s1 := path.s_end - 80.0
	if s1 > s0:
		extrude(PackedVector2Array([Vector2(3.4, 0.0), Vector2(3.4, 1.8), Vector2(3.55, 1.8), Vector2(3.55, 0.0)]),
			s0, s1, wall, 2.0)


# ================================================================== river + bridge

func _river_range() -> Vector2:
	var a := path.distance_at(level.duration * 0.25)
	var b := path.distance_at(level.duration * 0.72)
	return Vector2(a, b)


func _in_river(s: float, _dist: float) -> bool:
	var r := _river_range()
	return s > r.x - 15.0 and s < r.y + 15.0


func _river() -> void:
	var r := _river_range()
	var mid := (r.x + r.y) * 0.5
	var width := r.y - r.x
	var center := path.position_at(mid)
	var psi := path.heading_at(mid)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("4f86b8")
	water.roughness = 0.08
	water.metallic = 0.2
	var wm := MeshKit.add(self, MeshKit.box(Vector3(900, 0.1, width)), water)
	wm.global_transform = Transform3D(Basis(Vector3.UP, -psi), center + Vector3(0, 0.02, 0))
	# grass river banks
	var bank := MeshKit.mat(Color("7fa060"), 1.0)
	for e in [-1.0, 1.0]:
		var bm := MeshKit.add(self, MeshKit.box(Vector3(900, 0.4, 12)), bank)
		bm.global_transform = Transform3D(Basis(Vector3.UP, -psi), center + Vector3(0, 0.0, 0) +
			TrackPath.dir_of(psi) * (e * (width * 0.5 + 6.0)) * -1.0)
	# bridge: green steel truss on both sides, piers in the water
	var steel := MeshKit.mat(Color("2e7d5b"), 0.5, 0.4)
	for side in [-2.3, 2.3]:
		extrude(PackedVector2Array([Vector2(side - 0.15, 0.6), Vector2(side - 0.15, 0.85), Vector2(side + 0.15, 0.85),
			Vector2(side + 0.15, 0.6)]), r.x - 10.0, r.y + 10.0, steel, 2.0)
		extrude(PackedVector2Array([Vector2(side - 0.15, 5.2), Vector2(side - 0.15, 5.45), Vector2(side + 0.15, 5.45),
			Vector2(side + 0.15, 5.2)]), r.x - 10.0, r.y + 10.0, steel, 2.0)
		var s := r.x - 10.0
		var k := 0
		while s < r.y + 10.0:
			_put("truss_v", MeshKit.box(Vector3(0.2, 4.6, 0.2)), steel, _frame(s, side, 3.0))
			var diag := _frame(s + 3.0, side, 3.0)
			diag.basis = diag.basis.rotated(diag.basis.x.normalized(), 0.85 if k % 2 == 0 else -0.85)
			_put("truss_d", MeshKit.box(Vector3(0.16, 6.2, 0.16)), steel, diag)
			s += 6.0
			k += 1
	var pier := MeshKit.box(Vector3(5.5, 4.0, 2.0))
	var s2 := r.x + 25.0
	while s2 < r.y - 10.0:
		_put("pier", pier, MeshKit.mat(Color("b9b4aa"), 0.95), _frame(s2, 0.0, -1.8))
		s2 += 40.0


# ================================================================== people

static func _random_commuter(r: RandomNumberGenerator) -> Dictionary:
	var suits := [Color("2f3b52"), Color("3a3d42"), Color("1f2126"), Color("4a4f57"), Color("5b4a3c"), Color("394a5e")]
	var woman := r.randf() < 0.4
	return {
		"body": "woman" if woman else "man",
		"suit": suits[r.randi() % suits.size()] if not woman else [Color("e9e4da"), Color("2f3b52"), Color("7a6a5e"), Color("1f2126")][r.randi() % 4],
		"skirt": [Color("2b2f36"), Color("4a4f57"), Color("6b5a4e")][r.randi() % 3],
		"shirt": [Color("f4f6f8"), Color("dfe8f2"), Color("f6efe4")][r.randi() % 3],
		"tie": [Color("b03a3a"), Color("2f5f9e"), Color("6b6f3a"), Color("5a3a6b")][r.randi() % 4],
		"skin": Passenger.SKIN_TONES[r.randi() % Passenger.SKIN_TONES.size()],
		"hair": Passenger.HAIR_TONES[r.randi() % Passenger.HAIR_TONES.size()],
		"hair_style": ("long" if r.randf() < 0.8 else "short") if woman else ("short" if r.randf() < 0.9 else "bald"),
		"height": r.randf_range(0.94, 1.05) if not woman else r.randf_range(0.9, 0.98),
		"pose": ["idle", "phone", "phone", "read"][r.randi() % 4],
	}
