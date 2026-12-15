class_name KakekomiStation
extends Node3D
## Builds the 3D station of one Kakekomi! level from its segments: street, concourse,
## ticket gates, stairs, escalators, the platform split, the platform and the train.
## World axes: forward (s) = -Z, lane x = lane * LANE_W, floor height = level.height_at(s).

const HALF_W := 2.9  # corridor half width (walls)
const CEIL := 3.1
const EDGE_X := 2.95  # platform edge (train side)
const TRAIN_X0 := 3.05
const TRAIN_W := 2.9
const DOOR_W := 1.3
const DOOR_PITCH := 5.0
const START := -14.0

var level: KakekomiLevel
var open_air := false  # platform under the sky (else underground)

## animated parts, read by KakekomiWorld
var door_panels: Array = []  # [{node, dir}] all train doors (they close together)
var target_glow: Array[Node3D] = []
var train: Node3D
var escalator_mats: Array = []  # [{mat, speed}]
var gate_flaps := {}  # "s0:lane" -> [left, right]

var _m_tiles: StandardMaterial3D
var _m_wall: StandardMaterial3D
var _m_ceil: StandardMaterial3D
var _m_light: StandardMaterial3D
var _m_panel: StandardMaterial3D
var _m_band: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _reserved: Array = []  # [{side, a, b}] wall stretches kept free for special props
var _exit_n := 0


func build(p_level: KakekomiLevel) -> void:
	level = p_level
	open_air = level.theme in ["morning", "river", "rain"]
	_m_tiles = MeshKit.mat(Color.WHITE, 0.55 if not level.wet else 0.25, 0.0,
		"res://assets/textures/station_tiles.png", Vector3(1, 1, 1) / 2.4, true)
	# shared art standard (docs/ASSET_GUIDE.md): tiled walls, enamel wainscot, the station's colour band
	_m_wall = ArtStyle.surface("wall_tile", Color("f6f4ee"), 1.2, 0.45)
	_m_panel = ArtStyle.surface("wall_panel", Color("f2f2ef") if level.theme != "rush" else Color("ece6dc"), 1.2, 0.5)
	_m_band = ArtStyle.painted(ArtStyle.station_band(level.number))
	_m_ceil = ArtStyle.surface("ceiling_panel", Color.WHITE, 1.2, 0.9)
	_m_light = ArtStyle.light()
	_rng.seed = 500 + level.number
	_reserve_walls()
	# split the course into pieces: segments, and plain corridor between them
	var cuts: Array = []
	var cursor := START
	for g in level.segments:
		if g.s0 > cursor:
			cuts.append({"kind": "corridor", "s0": cursor, "s1": g.s0})
		cuts.append(g)
		cursor = maxf(cursor, g.s1)
	for c in cuts:
		match str(c.kind):
			"corridor":
				_corridor(c.s0, c.s1)
			"outdoor":
				_outdoor(c.s0, c.s1)
			"gate":
				_corridor(c.s0, c.s1)
				_gate(c)
			"stairs":
				_stairs(c)
			"escalator":
				_escalator(c)
			"branch":
				_corridor(c.s0, c.s1)
				_branch(c)
			"platform":
				_platform(c)
	_train()


# ------------------------------------------------------------------ helpers

func _y(s: float) -> float:
	return level.height_at(s)


func _box(size: Vector3, center: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(self, MeshKit.box(size), mat, center, rot)


func _label(text: String, pos: Vector3, px: float, color: Color, rot := Vector3.ZERO, outline := 0,
		parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.bold_font()
	l.font_size = 96
	l.pixel_size = px
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.position = pos
	l.rotation = rot
	l.double_sided = false
	l.shaded = false
	(parent if parent else self).add_child(l)
	return l


## A flat sign lying on the floor (arrows, "STAND / WALK" stickers).
func _floor_label(text: String, s: float, x: float, color: Color, px := 0.012) -> Label3D:
	return _label(text, Vector3(x, _y(s) + 0.02, -s), px, color, Vector3(-PI / 2, 0, 0))


func _walls(s0: float, s1: float, y_lo: float, y_hi: float, left := true, right := true, deco := true) -> void:
	var len_ := s1 - s0
	var h := y_hi - y_lo
	for side in [-1.0, 1.0]:
		if (side < 0.0 and not left) or (side > 0.0 and not right):
			continue
		_box(Vector3(0.2, h, len_), Vector3(side * (HALF_W + 0.1), y_lo + h * 0.5, -(s0 + s1) * 0.5), _m_wall)
		if deco:
			# enamel panels on the lower wall, with the station colour band on top
			_box(Vector3(0.04, ArtStyle.WAINSCOT_H, len_), Vector3(side * (HALF_W - 0.02), y_lo + ArtStyle.WAINSCOT_H * 0.5,
				-(s0 + s1) * 0.5), _m_panel)
			_box(Vector3(0.05, ArtStyle.BAND_H, len_), Vector3(side * (HALF_W - 0.025), y_lo + ArtStyle.WAINSCOT_H + ArtStyle.BAND_H * 0.5,
				-(s0 + s1) * 0.5), _m_band)
		# skirting
		_box(Vector3(0.03, 0.12, len_), Vector3(side * HALF_W, y_lo + 0.06, -(s0 + s1) * 0.5), MeshKit.mat(Color("8a8f95"), 0.6))


## Wainscot + band following a slope (stairs, escalators).
func _sloped_deco(s0: float, s1: float, y0: float, y1: float) -> void:
	var len_ := sqrt(pow(s1 - s0, 2) + pow(y1 - y0, 2))
	var ang := atan2(y1 - y0, s1 - s0)
	var mid := Vector3(0, (y0 + y1) * 0.5, -(s0 + s1) * 0.5)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.04, ArtStyle.WAINSCOT_H, len_), mid + Vector3(side * (HALF_W - 0.02), ArtStyle.WAINSCOT_H * 0.5, 0), _m_panel,
			Vector3(ang, 0, 0))
		_box(Vector3(0.05, ArtStyle.BAND_H, len_), mid + Vector3(side * (HALF_W - 0.025), ArtStyle.WAINSCOT_H + ArtStyle.BAND_H * 0.5, 0),
			_m_band, Vector3(ang, 0, 0))


func _ceiling(s0: float, s1: float, y: float) -> void:
	_box(Vector3(HALF_W * 2 + 0.4, 0.12, s1 - s0), Vector3(0, y + CEIL + 0.06, -(s0 + s1) * 0.5), _m_ceil)
	var s := s0 + 1.2
	while s < s1 - 0.6:
		for lx in [-1.25, 1.25]:
			_box(Vector3(0.16, 0.05, 1.6), Vector3(lx, y + CEIL - 0.02, -s), _m_light)
		s += 3.2


# ------------------------------------------------------------------ dressing (shared StationProps)

## Put a prop on a wall at distance s: side -1 = left wall, +1 = right wall. Faces the corridor.
func _on_wall(prop: Node3D, s: float, side: float, y: float, inset := 0.04) -> Node3D:
	prop.position = Vector3(side * (HALF_W - inset), y, -s)
	prop.rotation.y = -side * PI / 2
	add_child(prop)
	return prop


## Hang a prop from the ceiling (origin of hanging props = the mount point).
func _hang(prop: Node3D, s: float, x: float, y_ceiling: float) -> Node3D:
	prop.position = Vector3(x, y_ceiling, -s)
	add_child(prop)
	return prop


const ADS := StationProps.ADS
const POSTERS := StationProps.POSTERS
var _ad_i := 0


func _next_ad() -> String:
	_ad_i += 1
	return ADS[(_ad_i * 3 + level.number) % ADS.size()]


func _is_reserved(side: float, s: float) -> bool:
	for r in _reserved:
		if r.side == side and s > r.a and s < r.b:
			return true
	return false


## Keep wall stretches free where special props go (ticket machines, lockers...).
func _reserve_walls() -> void:
	for g in level.segments:
		if g.kind == "gate":
			_reserved.append({"side": 1.0, "a": g.s0 - 8.0, "b": g.s0 + 1.5})
			_reserved.append({"side": -1.0, "a": g.s0 - 9.5, "b": g.s0 + 1.5})
		elif g.kind == "branch":
			_reserved.append({"side": -1.0, "a": g.s0 - 7.5, "b": g.s1 + 2.0})
			_reserved.append({"side": 1.0, "a": g.s0 - 7.5, "b": g.s1 + 2.0})


## A random (but repeatable) wall item: mostly backlit ads, sometimes station furniture.
func _wall_item() -> Node3D:
	var r := _rng.randf()
	if r < 0.5:
		return StationProps.lightbox_ad(_next_ad())
	elif r < 0.62:
		return StationProps.poster(POSTERS[_rng.randi() % POSTERS.size()])
	elif r < 0.7:
		return StationProps.bins()
	elif r < 0.78:
		return StationProps.extinguisher()
	elif r < 0.84:
		return StationProps.route_map()
	elif r < 0.89:
		return StationProps.aed()
	elif r < 0.94:
		return StationProps.vending_machine([Color("2f9be0"), Color("d94a4a"), Color("e9ecef")][_rng.randi() % 3])
	return null


## Ads and furniture along both walls of a flat stretch, speakers/cameras/exit signs on the ceiling.
func _dress(s0: float, s1: float, y: float) -> void:
	var s := s0 + 1.8
	var k := 0
	while s < s1 - 1.0:
		for side in [-1.0, 1.0]:
			var at := s + (0.0 if side < 0.0 else 1.7)
			if at > s1 - 1.0 or _is_reserved(side, at):
				continue
			var item := _wall_item()
			if item:
				_on_wall(item, at, side, y)
		if k % 3 == 1:
			_hang(StationProps.speaker(), s + 0.8, -0.9 if k % 2 else 0.9, y + CEIL)
		if k % 5 == 2:
			var cam := _hang(StationProps.cctv(), s, 2.35 if k % 2 else -2.35, y + CEIL)
			cam.rotation.y = 0.35 if k % 2 else -0.35
		s += 3.4
		k += 1
	# a yellow exit sign in longer corridors, hung near the wall so the camera passes under it
	if s1 - s0 > 14.0:
		_exit_n += 1
		var right := _exit_n % 2 == 1
		_hang(StationProps.exit_sign(("出口 A%d  Exit A%d  →" if right else "←  出口 B%d  Exit B%d") % [_exit_n, _exit_n], 1.9),
			s0 + (s1 - s0) * 0.45, 1.75 if right else -1.75, y + CEIL)


# ------------------------------------------------------------------ pieces

func _corridor(s0: float, s1: float) -> void:
	if s1 <= s0:
		return
	var y := _y(s0)
	_box(Vector3(HALF_W * 2, 0.2, s1 - s0), Vector3(0, y - 0.1, -(s0 + s1) * 0.5), _m_tiles)
	_walls(s0, s1, y, y + CEIL)
	_ceiling(s0, s1, y)
	_dress(s0, s1, y)


func _outdoor(s0: float, s1: float) -> void:
	var y := _y(s0)
	var asphalt := MeshKit.mat(Color("6e7278") if not level.wet else Color("4a4e54"), 0.9 if not level.wet else 0.2,
		0.0, "res://assets/textures/asphalt.png", Vector3(0.25, 0.25, 0.25), true)
	_box(Vector3(30, 0.2, s1 - s0 + 20), Vector3(0, y - 0.11, -(s0 + s1) * 0.5 + 10), asphalt)
	# sidewalk + kerbs
	_box(Vector3(HALF_W * 2 + 0.6, 0.06, s1 - s0), Vector3(0, y - 0.02, -(s0 + s1) * 0.5),
		MeshKit.mat(Color("b5b2aa"), 0.8 if not level.wet else 0.3, 0.0, "res://assets/textures/concrete.png", Vector3(0.5, 0.5, 0.5), true))
	# buildings on both sides
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var s := s0 - 10.0
	while s < s1 + 6.0:
		for side in [-1.0, 1.0]:
			var w := rng.randf_range(6.0, 10.0)
			var h := rng.randf_range(8.0, 20.0)
			var f := "res://assets/textures/facade_office.png" if rng.randf() < 0.6 else "res://assets/textures/facade_apartment.png"
			_box(Vector3(6, h, w - 0.6), Vector3(side * (HALF_W + 5.5), y + h * 0.5, -(s + w * 0.5)),
				MeshKit.mat(Color.WHITE, 0.9, 0.0, f, Vector3(0.18, 0.18, 0.18), true))
			# shops on the ground floor, facing the street
			var shop := StationProps.shop_front(w - 0.8)
			shop.position = Vector3(side * (HALF_W + 2.5), y, -(s + w * 0.5))
			shop.rotation.y = -side * PI / 2
			add_child(shop)
			s += 0.0
		s += 9.0
	# utility poles with their wires, vending machines on the pavement
	var pole_s := s0 - 6.0
	var prev_top := Vector3.ZERO
	while pole_s < s1 - 1.0:
		var pole := StationProps.utility_pole(9.0)
		pole.position = Vector3(HALF_W + 1.2, y, -pole_s)
		add_child(pole)
		var top := Vector3(HALF_W + 1.2, y + 8.4, -pole_s)
		if prev_top != Vector3.ZERO:
			for dx in [-0.7, 0.0, 0.7]:
				var a := prev_top + Vector3(dx, 0, 0)
				var b := top + Vector3(dx, 0, 0)
				var wire := MeshKit.add(self, MeshKit.box(Vector3(0.02, 0.02, a.distance_to(b))), ArtStyle.painted(Color("202428")),
					(a + b) * 0.5 + Vector3(0, -0.25, 0))
				wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prev_top = top
		pole_s += 14.0
	var vm := StationProps.vending_machine(Color("d94a4a"))
	vm.position = Vector3(-(HALF_W + 2.4), y, -(s0 + 6.0))
	vm.rotation.y = PI / 2
	add_child(vm)
	# street lamps
	s = s0 + 2.0
	while s < s1:
		for side in [-1.0, 1.0]:
			_box(Vector3(0.1, 3.6, 0.1), Vector3(side * (HALF_W + 0.6), y + 1.8, -s), MeshKit.mat(Color("4a4f57"), 0.5, 0.4))
			_box(Vector3(0.5, 0.1, 0.25), Vector3(side * (HALF_W + 0.4), y + 3.6, -s), MeshKit.emissive(Color("ffeec8"), 1.5))
		s += 9.0
	# station entrance: wall with the opening, roof and the name over the door
	var wall_mat := MeshKit.mat(Color("e9e6df"), 0.85)
	_box(Vector3(14, 6, 0.4), Vector3(-HALF_W - 7, y + 3, -s1), wall_mat)
	_box(Vector3(14, 6, 0.4), Vector3(HALF_W + 7, y + 3, -s1), wall_mat)
	_box(Vector3(HALF_W * 2 + 0.2, 6 - CEIL, 0.4), Vector3(0, y + CEIL + (6 - CEIL) * 0.5, -s1), wall_mat)
	_box(Vector3(HALF_W * 2 + 2, 0.15, 2.2), Vector3(0, y + CEIL + 0.1, -s1 + 1.0), MeshKit.mat(Color("2f3b46"), 0.6))
	_box(Vector3(5.2, 0.8, 0.08), Vector3(0, y + 4.4, -s1 + 0.25), MeshKit.mat(Color("1b9a5a"), 0.6))
	_label("%s駅  %s Sta." % [level.station.ja, level.station.en], Vector3(0, y + 4.4, -s1 + 0.3), 0.004, Color.WHITE)


func _gate(g: Dictionary) -> void:
	var y := _y(g.s0)
	var s0: float = g.s0
	var body := MeshKit.mat(Color("dfe3e6"), 0.5)
	var top := MeshKit.mat(Color("2f5f9e"), 0.4)
	var reader := MeshKit.emissive(Color("4fb3ff"), 1.4)
	for cx in [-1.95, -0.65, 0.65, 1.95]:
		var c := Vector3(cx, y + 0.5, -(s0 + 0.5))
		_box(Vector3(0.26, 1.0, 1.4), c, body)
		_box(Vector3(0.28, 0.05, 1.42), c + Vector3(0, 0.52, 0), top)
		_box(Vector3(0.18, 0.02, 0.18), c + Vector3(0, 0.555, 0.55), reader)
	for ln in [-1, 0, 1]:
		var x: float = ln * KakekomiLevel.LANE_W
		var broken: bool = ln in g.get("broken", [])
		var flaps := []
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(x + side * 0.52, y + 0.55, -(s0 + 0.5))
			add_child(pivot)
			MeshKit.add(pivot, MeshKit.box(Vector3(0.34, 0.32, 0.03)), MeshKit.mat(Color("e0565b") if broken else Color("f2a03d"), 0.4),
				Vector3(-side * 0.17, 0, 0))
			pivot.rotation.y = 0.0 if broken else side * PI / 2  # closed across the lane / folded away
			flaps.append(pivot)
		gate_flaps["%d:%d" % [int(s0), ln]] = flaps
		# small sign on the entry face of the cabinet: green arrow or red no-entry
		_label("✕" if broken else "↑", Vector3(x, y + 1.25, -(s0 - 0.25)), 0.006,
			Color("ff4d4d") if broken else Color("4be38a"), Vector3.ZERO, 12)
	# overhead sign
	_sign_board("改札口  Ticket Gates", Vector3(0, y + CEIL - 0.3, -(s0 - 3.0)), 4.2)
	# ticket machines with the fare chart on the right, lockers and the route map on the left
	_on_wall(StationProps.ticket_machines(3), s0 - 4.6, 1.0, y)
	_on_wall(StationProps.lockers(), s0 - 7.8, -1.0, y)
	_on_wall(StationProps.route_map(), s0 - 4.4, -1.0, y)
	_on_wall(StationProps.extinguisher(), s0 - 1.6, -1.0, y)
	_hang(StationProps.clock(0.2), s0 - 1.5, -2.15, y + CEIL)
	# the station staff window next to the gates (right)
	_box(Vector3(0.5, 1.0, 1.8), Vector3(HALF_W - 0.25, y + 0.5, -(s0 + 0.6)), ArtStyle.painted(Color("dfe3e6")))
	_box(Vector3(0.04, 0.9, 1.6), Vector3(HALF_W - 0.5, y + 1.55, -(s0 + 0.6)), ArtStyle.glass_dark())
	_label("窓口  Staff", Vector3(HALF_W - 0.52, y + 2.15, -(s0 + 0.6)), 0.0022, Color.WHITE, Vector3(0, -PI / 2, 0), 8)


func _sign_board(text: String, pos: Vector3, width: float, bg := Color("1f2933"), fg := Color.WHITE) -> void:
	_box(Vector3(width, 0.42, 0.08), pos, MeshKit.mat(bg, 0.5))
	_label(text, pos + Vector3(0, 0, 0.05), 0.0032, fg)


func _stairs(g: Dictionary) -> void:
	var s0: float = g.s0
	var s1: float = g.s1
	var rise: float = g.rise
	var y0 := _y(s0)
	var y1 := y0 + rise
	var n := maxi(4, int(ceil(absf(rise) / 0.16)))
	var depth := (s1 - s0) / n
	var lo := minf(y0, y1) - 0.3
	var step_mat := MeshKit.mat(Color("cfccc4"), 0.8)
	var nose := MeshKit.mat(Color("3a3f45"), 0.6)
	for k in n:
		var top: float = y0 + rise * float(k + (1 if rise > 0.0 else 0)) / n
		var sa := s0 + k * depth
		var h := top - lo
		_box(Vector3(HALF_W * 2, h, depth), Vector3(0, lo + h * 0.5, -(sa + depth * 0.5)), step_mat)
		_box(Vector3(HALF_W * 2, 0.012, 0.05), Vector3(0, top + 0.006, -(sa + (0.03 if rise > 0.0 else depth - 0.03))), nose)
	var ylo := minf(y0, y1)
	var yhi := maxf(y0, y1)
	_walls(s0, s1, ylo, yhi + CEIL, true, true, false)
	_sloped_deco(s0, s1, y0, y1)
	# sloped ceiling
	var len_ := sqrt(pow(s1 - s0, 2) + rise * rise)
	var ang := atan2(rise, s1 - s0)
	_box(Vector3(HALF_W * 2 + 0.4, 0.12, len_), Vector3(0, (y0 + y1) * 0.5 + CEIL + 0.06, -(s0 + s1) * 0.5), _m_ceil, Vector3(ang, 0, 0))
	# handrails on the walls and between the "up" and "down" sides
	var rail := MeshKit.mat(Color("b8bec4"), 0.3, 0.3)
	var ok: Array = g.ok
	var xs := [-HALF_W + 0.08, HALF_W - 0.08]
	for b in [-1, 0]:
		if (b in ok) != ((b + 1) in ok):
			xs.append((b + 0.5) * KakekomiLevel.LANE_W)
	for x in xs:
		_box(Vector3(0.05, 0.05, len_), Vector3(x, (y0 + y1) * 0.5 + 0.9, -(s0 + s1) * 0.5), rail, Vector3(ang, 0, 0))
		if absf(x) < HALF_W - 0.2:
			for f in [0.0, 0.5, 1.0]:
				var ss := lerpf(s0 + 0.2, s1 - 0.2, f)
				_box(Vector3(0.04, 0.9, 0.04), Vector3(x, _y(ss) + 0.45, -ss), rail)
	# arrows: follow them (green), the others are for people coming the other way
	for ln in [-1, 0, 1]:
		var x: float = ln * KakekomiLevel.LANE_W
		if ln in ok:
			_floor_label("↑", s0 - 2.2, x, Color("2fb36a"), 0.016)
		else:
			_floor_label("↓", s0 - 2.2, x, Color("e0565b"), 0.016)
	var where := "ホーム  Platform" if rise < 0.0 else "ホーム  Platform  ↑"
	_sign_board("%s  ↓" % where if rise < 0.0 else where, Vector3(0, y0 + CEIL - 0.3, -(s0 - 3.0)), 4.0)


func _escalator(g: Dictionary) -> void:
	var s0: float = g.s0
	var s1: float = g.s1
	var rise: float = g.rise
	var y0 := _y(s0)
	var y1 := y0 + rise
	var len_ := sqrt(pow(s1 - s0, 2) + rise * rise)
	var ang := atan2(rise, s1 - s0)
	var mid := Vector3(0, (y0 + y1) * 0.5, -(s0 + s1) * 0.5)
	var ylo := minf(y0, y1)
	var yhi := maxf(y0, y1)
	# floor/pit under everything, walls and sloped ceiling
	_box(Vector3(HALF_W * 2, 0.2, s1 - s0), Vector3(0, ylo - 0.6, mid.z), MeshKit.mat(Color("3a3f45"), 0.9))
	_walls(s0, s1, ylo - 0.6, yhi + CEIL, true, true, false)
	_sloped_deco(s0, s1, y0, y1)
	_box(Vector3(HALF_W * 2 + 0.4, 0.12, len_), mid + Vector3(0, CEIL + 0.06, 0), _m_ceil, Vector3(ang, 0, 0))
	var s := s0 + 1.0
	while s < s1:
		_box(Vector3(0.16, 0.05, 1.4), Vector3(0, _y(s) + CEIL - 0.05, -s), _m_light, Vector3(ang, 0, 0))
		s += 3.0
	# opaque panel: a transparent one sorted badly and rendered as a black wedge
	var glass := MeshKit.mat(Color("cbd8df"), 0.3, 0.05)
	var handrail := MeshKit.mat(Color("15171a"), 0.35)
	var steel := MeshKit.mat(Color("b4bac0"), 0.35, 0.25)
	for ln in [-1, 1]:
		var x: float = ln * KakekomiLevel.LANE_W
		# moving steps: a plane with a scrolling texture
		var steps := StandardMaterial3D.new()
		steps.albedo_texture = MeshKit.tex("res://assets/textures/escalator_steps.png")
		steps.uv1_scale = Vector3(1, len_ / 0.42, 1)
		steps.roughness = 0.6
		steps.metallic = 0.3
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, len_)
		MeshKit.add(self, plane, steps, mid + Vector3(x, 0.02, 0), Vector3(ang, 0, 0))
		var speed := KakekomiSim.ESC_SPEED * signf(rise)
		escalator_mats.append({"mat": steps, "speed": speed / 0.42 * (1.0 if rise > 0.0 else -1.0)})
		# comb plates at both ends
		for e in [s0 - 0.6, s1 + 0.6]:
			_box(Vector3(1.0, 0.03, 1.2), Vector3(x, _y(e) + 0.01, -e), steel)
		# balustrades: glass + handrail on both sides of each escalator
		for side in [-1.0, 1.0]:
			var bx: float = x + side * 0.58
			_box(Vector3(0.03, 0.85, len_), mid + Vector3(bx, 0.5, 0), glass, Vector3(ang, 0, 0))
			_box(Vector3(0.09, 0.06, len_), mid + Vector3(bx, 0.95, 0), handrail, Vector3(ang, 0, 0))
			_box(Vector3(0.12, 0.25, len_), mid + Vector3(bx, -0.02, 0), steel, Vector3(ang, 0, 0))
	# the divider between the two escalators (lane 0 is a wall here)
	var div := MeshKit.mat(Color("cfd4d9"), 0.45, 0.15)
	_box(Vector3(0.9, 1.0, len_ + 1.2), mid + Vector3(0, 0.45, 0), div, Vector3(ang, 0, 0))
	_box(Vector3(0.9, 1.1, 0.3), Vector3(0, y0 + 0.55, -(s0 - 0.75)), div)
	_label("⇦  ⇨", Vector3(0, y0 + 0.75, -(s0 - 0.92)), 0.004, Color("f2c230"), Vector3.ZERO, 10)
	# stickers: left = stand (rest), right = walk
	_floor_label("STAND\n立ち止まる", s0 - 2.4, -KakekomiLevel.LANE_W, Color("2f9be0"), 0.0042)
	_floor_label("WALK\n歩く", s0 - 2.4, KakekomiLevel.LANE_W, Color("f29b30"), 0.0042)
	_sign_board("ホーム Platform  %s" % ("↑" if rise > 0.0 else "↓"), Vector3(0, y0 + CEIL - 0.3, -(s0 - 3.2)), 4.0)


func _branch(g: Dictionary) -> void:
	var y := _y(g.s0)
	var s0: float = g.s0
	var s1: float = g.s1
	# the wall that splits the corridor (lane 0 is blocked)
	_box(Vector3(0.9, CEIL, s1 - s0 + 4.0), Vector3(0, y + CEIL * 0.5, -((s0 + s1) * 0.5 + 2.0)), _m_wall)
	_box(Vector3(0.92, 0.12, s1 - s0 + 4.0), Vector3(0, y + 0.06, -((s0 + s1) * 0.5 + 2.0)), MeshKit.mat(Color("8a8f95"), 0.6))
	# sign on the front of the wall + arrows on the floor of both sides
	var face := Vector3(0, y + 1.75, -(s0 - 0.02))
	_box(Vector3(0.9, 0.9, 0.04), face, MeshKit.mat(Color("15191d"), 0.5))
	for side in [-1, 1]:
		var info2: Dictionary = g.left if side < 0 else g.right
		var col2 := Color("ffa630") if info2.ja == "急行" else Color("5df29b")
		_label(("←" if side < 0 else "→") + "\n" + info2.ja, face + Vector3(side * 0.22, 0, 0.03), 0.0024, col2)
		for k in 3:
			_floor_label(("←" if side < 0 else "→") + " " + info2.ja, s0 - 3.0 - k * 6.0, side * KakekomiLevel.LANE_W, col2, 0.0055)
	# hanging LED boards above both sides
	for side in [-1, 1]:
		var info: Dictionary = g.left if side < 0 else g.right
		var pos := Vector3(side * 1.45, y + CEIL - 0.3, -(s0 - 6.0))
		_box(Vector3(2.5, 0.55, 0.1), pos, MeshKit.mat(Color("15191d"), 0.5))
		var arrow := "←" if side < 0 else "→"
		var col := Color("ffa630") if info.ja == "急行" else Color("5df29b")
		_label("%s %s  %s" % [arrow, info.ja, info.en], pos + Vector3(0, 0, 0.06), 0.0028, col)


func _platform(g: Dictionary) -> void:
	var s0: float = g.s0
	var s1: float = g.s1
	var y := _y(s0)
	var len_ := s1 - s0
	var mid_z := -(s0 + s1) * 0.5
	var floor_w := EDGE_X + HALF_W
	var concrete := MeshKit.mat(Color("c8c6c0") if not level.wet else Color("9a9893"), 0.85 if not level.wet else 0.2,
		0.0, "res://assets/textures/concrete.png", Vector3(0.4, 0.4, 0.4), true)
	_box(Vector3(floor_w, 0.4, len_), Vector3((EDGE_X - HALF_W) * 0.5, y - 0.2, mid_z), concrete)
	# yellow tactile line (lane +1) and the white edge line
	var tac := MeshKit.mat(Color.WHITE, 0.7, 0.0, "res://assets/textures/tactile.png")
	var tq := PlaneMesh.new()
	tq.size = Vector2(0.62, len_ - 0.4)
	tac.uv1_scale = Vector3(1, (len_ - 0.4) / 0.62, 1)
	MeshKit.add(self, tq, tac, Vector3(KakekomiLevel.LANE_W, y + 0.012, mid_z))
	_box(Vector3(0.1, 0.01, len_), Vector3(EDGE_X - 0.12, y + 0.006, mid_z), MeshKit.mat(Color("f4f4f0"), 0.7))
	# track bed beside the train
	_box(Vector3(8, 0.2, len_ + 60), Vector3(EDGE_X + 4, y - 1.2, mid_z - 10), MeshKit.mat(Color("6b6560"), 0.95, 0.0,
		"res://assets/textures/ballast.png", Vector3(0.5, 0.5, 0.5), true))
	if open_air:
		# canopy on columns (outside the lanes), open toward the sky on the left
		_box(Vector3(floor_w + 0.6, 0.2, len_), Vector3((EDGE_X - HALF_W) * 0.5, y + CEIL + 0.4, mid_z), MeshKit.mat(Color("e4e6e8"), 0.7))
		var s := s0 + 2.0
		while s < s1:
			_box(Vector3(0.22, CEIL + 0.4, 0.22), Vector3(-HALF_W + 0.4, y + (CEIL + 0.4) * 0.5, -s), MeshKit.mat(Color("2f6f8f"), 0.5, 0.3))
			_box(Vector3(0.16, 0.05, 1.8), Vector3(0.3, y + CEIL + 0.28, -s - 3.0), _m_light)
			s += 8.0
		# low fence on the left edge
		_box(Vector3(0.05, 1.1, len_), Vector3(-HALF_W - 0.02, y + 0.55, mid_z), MeshKit.mat(Color("9aa3ab"), 0.4, 0.6))
		_scenery_left(s0, s1, y)
		_platform_open(s0, s1, y)
	else:
		_walls(s0, s1, y, y + CEIL + 0.6, true, false)
		# end wall behind the last car (otherwise you look into the void)
		# (platform side only, and above the train, which runs on past the platform)
		var x_a := -HALF_W - 0.2
		var x_b := TRAIN_X0 - 0.05
		_box(Vector3(x_b - x_a, CEIL + 0.6, 0.3), Vector3((x_a + x_b) * 0.5, y + (CEIL + 0.6) * 0.5, -(s1 + 0.15)), _m_wall)
		_box(Vector3(8.0, 1.6, 0.3), Vector3(x_b + 4.0, y + CEIL + 0.6 - 0.8 + 0.4, -(s1 + 0.15)), _m_wall)
		_box(Vector3(floor_w + 8, 0.12, len_), Vector3((EDGE_X - HALF_W) * 0.5 + 3, y + CEIL + 0.66, mid_z), _m_ceil)
		# header wall where the platform ceiling meets the stairs/escalator above it
		_box(Vector3(floor_w + 8, 8.0, 0.3), Vector3((EDGE_X - HALF_W) * 0.5 + 3, y + CEIL + 0.6 + 4.0, -s0 + 0.15), _m_ceil)
		var s := s0 + 1.5
		while s < s1:
			for lx in [-1.25, 1.25]:
				_box(Vector3(0.16, 0.05, 1.6), Vector3(lx, y + CEIL + 0.58, -s), _m_light)
			s += 3.4
		_platform_wall(s0, s1, y)
	# station name board (駅名標) on the left, benches, vending machine
	_station_board(s0 + 7.0, y)
	_station_board(s1 - 14.0, y)
	for bs in [s0 + 14.0, s0 + 30.0]:
		if bs < s1 - 6.0:
			_on_wall(StationProps.bench(1.8), bs, -1.0, y, 0.1)
			_on_wall(StationProps.bins(), bs + 1.8, -1.0, y, 0.1)
	_on_wall(StationProps.vending_machine(Color("2f9be0")), s0 + 21.0, -1.0, y, 0.1)
	_on_wall(StationProps.vending_machine(Color("d94a4a")), s0 + 22.1, -1.0, y, 0.1)
	# hanging: platform number, clocks, speakers
	var ceil_y := y + (CEIL + 0.6 if not open_air else CEIL + 0.3)
	_hang(StationProps.platform_number(1, 0.4), s0 + 5.0, -2.0, ceil_y)
	for cs in [s0 + 18.0, s0 + 46.0]:
		if cs < s1 - 4.0:
			_hang(StationProps.clock(0.35), cs, -2.15, ceil_y)
	var sp := s0 + 9.0
	while sp < s1 - 2.0:
		_hang(StationProps.speaker(), sp, 0.6, ceil_y)
		sp += 12.0
	# departure board over the platform
	var db := Vector3(0.0, y + CEIL - 0.3, -(s0 + 3.0))
	_box(Vector3(2.8, 0.55, 0.1), db, MeshKit.mat(Color("15191d"), 0.5))
	_label("%s  %s" % [tr(level.train_key), "新宿 Shinjuku" if level.number != 5 else "池袋 Ikebukuro"],
		db + Vector3(0, 0, 0.06), 0.0028, UI.LED_ORANGE)


## Underground platform: the long left wall gets ads, timetable, emergency buttons...
## Where the platform's own furniture stands on the left side (name boards, benches, bins, machines).
func _platform_busy(s0: float, s1: float, s: float, gap: float) -> bool:
	for b in [s0 + 7.0, s1 - 14.0, s0 + 14.0, s0 + 15.8, s0 + 21.0, s0 + 22.1, s0 + 30.0, s0 + 31.8]:
		if absf(b - s) < gap:
			return true
	return false


func _platform_wall(s0: float, s1: float, y: float) -> void:
	var s := s0 + 2.5
	var k := 0
	while s < s1 - 2.0:
		if not _platform_busy(s0, s1, s, 1.6):
			var item: Node3D
			match k % 6:
				1:
					item = StationProps.timetable()
				3:
					item = StationProps.emergency_button()
				5:
					item = StationProps.extinguisher() if k % 12 == 5 else StationProps.poster(POSTERS[k % POSTERS.size()])
				_:
					item = StationProps.lightbox_ad(_next_ad(), 1.6, 0.8, 1.7)
			_on_wall(item, s, -1.0, y)
			k += 1
		s += 2.6


## Open-air platform: ads on the fence, timetable and emergency buttons on the canopy columns.
func _platform_open(s0: float, s1: float, y: float) -> void:
	var s := s0 + 2.0
	var k := 0
	while s < s1:
		# columns are at x = -HALF_W + 0.4 (see _platform); face +X
		if k % 3 == 1:
			var tt := StationProps.timetable()
			tt.position = Vector3(-HALF_W + 0.52, y, -s)
			tt.rotation.y = PI / 2
			add_child(tt)
		elif k % 3 == 2:
			var eb := StationProps.emergency_button()
			eb.position = Vector3(-HALF_W + 0.52, y, -s)
			eb.rotation.y = PI / 2
			add_child(eb)
		# a backlit ad standing on the fence between two columns
		if s + 4.0 < s1 - 2.0 and not _platform_busy(s0, s1, s + 4.0, 2.0):
			var ad := StationProps.lightbox_ad(_next_ad(), 1.6, 0.8, 1.55)
			ad.position = Vector3(-HALF_W - 0.06, y, -(s + 4.0))
			ad.rotation.y = PI / 2
			add_child(ad)
			for px in [-0.7, 0.7]:
				_box(Vector3(0.06, 1.15, 0.06), Vector3(-HALF_W - 0.02, y + 0.6, -(s + 4.0 + px)), ArtStyle.painted(ArtStyle.STEEL_PAINT))
		s += 8.0
		k += 1


func _station_board(s: float, y: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(-HALF_W + 0.25, y, -s)
	n.rotation.y = PI / 2  # face the lanes
	add_child(n)
	MeshKit.add(n, MeshKit.box(Vector3(2.6, 1.0, 0.06)), MeshKit.mat(Color("fbfbf8"), 0.6), Vector3(0, 2.1, 0))
	MeshKit.add(n, MeshKit.box(Vector3(2.6, 0.1, 0.07)), MeshKit.mat(Color("1b9a5a"), 0.6), Vector3(0, 1.75, 0))
	for px in [-1.1, 1.1]:
		MeshKit.add(n, MeshKit.box(Vector3(0.06, 2.6, 0.06)), MeshKit.mat(Color("6b737a"), 0.4, 0.5), Vector3(px, 1.3, -0.02))
	_label(level.station.ja, Vector3(0, 2.28, 0.04), 0.0048, UI.INK, Vector3.ZERO, 0, n)
	_label(level.station.en, Vector3(0, 1.95, 0.04), 0.0022, UI.INK_SOFT, Vector3.ZERO, 0, n)


func _scenery_left(s0: float, s1: float, y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + level.number
	if level.theme == "river":
		# high above the river: water far below, hills on the other bank
		_box(Vector3(220, 0.2, s1 - s0 + 160), Vector3(-HALF_W - 0.3 - 110, y - 14, -(s0 + s1 + 160) * 0.5), MeshKit.mat(Color("5d8fb0"), 0.15, 0.2))
		_box(Vector3(60, 0.2, s1 - s0 + 160), Vector3(-160, y - 10, -(s0 + s1 + 160) * 0.5),
			MeshKit.mat(Color.WHITE, 0.95, 0.0, "res://assets/textures/grass.png", Vector3(0.1, 0.1, 0.1), true))
	else:
		_box(Vector3(120, 0.2, s1 - s0 + 80), Vector3(-HALF_W - 0.3 - 60, y - 1.3, -(s0 + s1 + 80) * 0.5),
			MeshKit.mat(Color("8f8a82"), 0.95, 0.0, "res://assets/textures/ballast.png", Vector3(0.4, 0.4, 0.4), true))
		# the other platform
		_box(Vector3(5, 1.1, s1 - s0), Vector3(-HALF_W - 6.0, y - 0.55, -(s0 + s1) * 0.5), MeshKit.mat(Color("c8c6c0"), 0.85))
	var s := s0 - 30.0
	while s < s1 + 60.0:
		var d := rng.randf_range(30.0, 70.0)
		var h := rng.randf_range(8.0, 30.0)
		var w := rng.randf_range(8.0, 16.0)
		var f := "res://assets/textures/facade_office.png" if rng.randf() < 0.6 else "res://assets/textures/facade_apartment.png"
		_box(Vector3(10, h, w), Vector3(-d - 10, y - 8.0 + h * 0.5, -s), MeshKit.mat(Color.WHITE, 0.9, 0.0, f,
			Vector3(0.15, 0.15, 0.15), true))
		s += w + rng.randf_range(2.0, 10.0)


func _train() -> void:
	var g := level.first("platform")
	if g.is_empty():
		return
	train = Node3D.new()
	add_child(train)
	var y := _y(g.s0)
	var body := MeshKit.mat(Color("dfe3e6"), 0.35, 0.6)
	var stripe := MeshKit.mat(Color("1b9a5a"), 0.5)
	var stripe2 := MeshKit.mat(Color("f2c230"), 0.5)
	var glass := MeshKit.mat(Color("1b2630"), 0.1, 0.3)
	var inside := MeshKit.emissive(Color("f6f0df"), 0.7)
	var s_first: float = level.length - floor((level.length - g.s0 + 8.0) / DOOR_PITCH) * DOOR_PITCH
	var s_last: float = g.s1 + 10.0
	var cx := TRAIN_X0 + TRAIN_W * 0.5
	var len_ := s_last - (s_first - 3.0)
	var mid_z := -((s_first - 3.0) + s_last) * 0.5
	# body (two long walls + roof), with door openings cut by building it in pieces
	MeshKit.add(train, MeshKit.box(Vector3(TRAIN_W, 0.25, len_)), MeshKit.mat(Color("3a3f45"), 0.7), Vector3(cx, y - 0.05, mid_z))
	MeshKit.add(train, MeshKit.box(Vector3(TRAIN_W, 0.25, len_)), MeshKit.mat(Color("c9ced3"), 0.5, 0.5), Vector3(cx, y + 3.05, mid_z))
	MeshKit.add(train, MeshKit.box(Vector3(0.1, 3.0, len_)), body, Vector3(TRAIN_X0 + TRAIN_W - 0.05, y + 1.5, mid_z))
	MeshKit.add(train, MeshKit.box(Vector3(TRAIN_W - 0.3, 2.4, len_)), inside, Vector3(cx + 0.2, y + 1.2, mid_z))
	var ds := s_first
	var prev_end := s_first - 3.0
	while ds <= s_last:
		# wall piece between doors (with a window)
		var a := prev_end
		var b := ds - DOOR_W * 0.5 - 0.1
		if b > a:
			var wz := -(a + b) * 0.5
			MeshKit.add(train, MeshKit.box(Vector3(0.12, 3.0, b - a)), body, Vector3(TRAIN_X0, y + 1.5, wz))
			MeshKit.add(train, MeshKit.box(Vector3(0.02, 0.85, maxf(0.2, b - a - 0.7))), glass, Vector3(TRAIN_X0 - 0.065, y + 1.75, wz))
			MeshKit.add(train, MeshKit.box(Vector3(0.02, 0.14, b - a)), stripe, Vector3(TRAIN_X0 - 0.07, y + 2.55, wz))
			MeshKit.add(train, MeshKit.box(Vector3(0.02, 0.06, b - a)), stripe2, Vector3(TRAIN_X0 - 0.07, y + 2.43, wz))
		# door frame + two sliding panels
		var dz := -ds
		MeshKit.add(train, MeshKit.box(Vector3(0.14, 0.4, DOOR_W + 0.2)), body, Vector3(TRAIN_X0, y + 2.75, dz))
		var target := absf(ds - level.length) < 0.01
		for side in [-1.0, 1.0]:
			var panel := MeshKit.add(train, MeshKit.box(Vector3(0.05, 2.0, DOOR_W * 0.5)), MeshKit.mat(Color("c3c8cd"), 0.3, 0.8),
				Vector3(TRAIN_X0 + 0.02, y + 1.0, dz + side * DOOR_W * 0.25))
			MeshKit.add(panel, MeshKit.box(Vector3(0.02, 0.7, DOOR_W * 0.3)), glass, Vector3(-0.03, 0.35, 0))
			door_panels.append({"node": panel, "home": panel.position, "dir": side})
		if target:
			for side in [-1.0, 1.0]:
				var glow := MeshKit.add(train, MeshKit.box(Vector3(0.04, 2.3, 0.06)), MeshKit.emissive(Color("4be38a"), 2.2),
					Vector3(TRAIN_X0 - 0.08, y + 1.15, dz + side * (DOOR_W * 0.5 + 0.06)))
				target_glow.append(glow)
			var top := MeshKit.add(train, MeshKit.box(Vector3(0.04, 0.06, DOOR_W + 0.18)), MeshKit.emissive(Color("4be38a"), 2.2),
				Vector3(TRAIN_X0 - 0.08, y + 2.3, dz))
			target_glow.append(top)
			var arrow := _label("▼", Vector3(TRAIN_X0 - 0.6, y + 2.9, dz), 0.006, Color("4be38a"), Vector3(0, -PI / 2, 0), 12, train)
			target_glow.append(arrow)
			# boarding mark on the platform
			var mark := MeshKit.add(self, MeshKit.box(Vector3(0.7, 0.01, DOOR_W)), MeshKit.emissive(Color("4be38a"), 0.6),
				Vector3(EDGE_X - 0.5, y + 0.008, dz))
			target_glow.append(mark)
		prev_end = ds + DOOR_W * 0.5 + 0.1
		ds += DOOR_PITCH
	# people inside the train (more in rush hour), seen through the open doors
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + level.number
	ds = s_first
	while ds <= s_last:
		var n := int(round(level.crowd * 4.0))
		for i in n:
			var pp := Passenger.new()
			pp.facing = rng.randf_range(-PI, PI)
			pp.build(Scenery._random_commuter(rng))
			pp.position = Vector3(TRAIN_X0 + 0.55 + rng.randf() * 1.6, y + 0.08, -ds + rng.randf_range(-1.6, 1.6))
			train.add_child(pp)
		ds += DOOR_PITCH


## 1 = open, 0 = closed.
func set_doors(gap: float) -> void:
	for d in door_panels:
		var n: Node3D = d.node
		n.position = d.home + Vector3(0, 0, d.dir * DOOR_W * 0.5 * gap)


func animate(delta: float) -> void:
	for e in escalator_mats:
		var m: StandardMaterial3D = e.mat
		m.uv1_offset.y = fposmod(m.uv1_offset.y - e.speed * delta, 1.0)
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006)
	for gnode in target_glow:
		if gnode is Label3D:
			(gnode as Label3D).modulate.a = pulse


## Close / open the flaps of one gate lane (ピンポーン).
func gate_error(s0: float, lane: int) -> void:
	var flaps: Array = gate_flaps.get("%d:%d" % [int(s0), lane], [])
	for i in flaps.size():
		var f: Node3D = flaps[i]
		var side := -1.0 if i == 0 else 1.0
		var tw := create_tween()
		tw.tween_property(f, "rotation:y", 0.0, 0.12)
		tw.tween_interval(0.9)
		tw.tween_property(f, "rotation:y", side * PI / 2, 0.2)
