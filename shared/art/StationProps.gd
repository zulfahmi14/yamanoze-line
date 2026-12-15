class_name StationProps
extends RefCounted
## Shared station furniture for every yamanoze-line game (docs/ASSET_GUIDE.md §6).
##
## Conventions for every builder here:
##  - returns a Node3D; units are metres
##  - the front faces +Z; the origin is on the floor, at the centre of the back
##    (so a wall prop is placed on the wall line and rotated to face the room:
##     left wall -> rotation.y = PI / 2, right wall -> -PI / 2)
##  - hanging things (signs, clocks, cameras) have their origin at the ceiling mount point
##  - small props get distance culling (ArtStyle.finish_prop)


## The fictional ad set for backlit panels (assets/textures/adl_*.png). Rotate through it.
const ADS := ["adl_phone", "adl_soda", "adl_museum", "adl_island", "adl_juku", "adl_bakery", "adl_game", "adl_homes"]
## Printed posters (portrait 0.7 x 1.05 m).
const POSTERS := ["poster_manners", "poster_mountain", "poster_festival"]


static func _add(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(parent, MeshKit.box(size), mat, pos, rot)


static func _quad(parent: Node3D, w: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := MeshKit.add(parent, q, mat, pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _text(parent: Node3D, text: String, height_m: float, color: Color, pos: Vector3) -> Label3D:
	var l := ArtStyle.label_h(text, height_m, color)
	l.position = pos
	parent.add_child(l)
	return l


# ------------------------------------------------------------------ wall pieces

## Backlit advertising panel (the big ads on station walls). tex: an adl_* texture.
static func lightbox_ad(tex: String, w := 1.6, h := 0.8, center_y := ArtStyle.POSTER_Y) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(w + 0.12, h + 0.12, 0.1), ArtStyle.stainless(), Vector3(0, center_y, 0.05))
	_quad(n, w, h, ArtStyle.backlit(tex), Vector3(0, center_y, 0.102))
	ArtStyle.finish_prop(n)
	return n


## Framed printed poster (not lit).
static func poster(tex: String, w := 0.7, h := 1.05, center_y := ArtStyle.POSTER_Y) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(w + 0.06, h + 0.06, 0.025), ArtStyle.painted(ArtStyle.STEEL_PAINT), Vector3(0, center_y, 0.012))
	_quad(n, w, h, ArtStyle.printed(tex), Vector3(0, center_y, 0.026))
	ArtStyle.finish_prop(n)
	return n


## Route map of the Yamanoze loop line (2.0 x 1.0 m).
static func route_map() -> Node3D:
	return poster("route_map", 2.0, 1.0, 1.6)


## Timetable (0.6 x 0.9 m).
static func timetable() -> Node3D:
	return poster("timetable", 0.6, 0.9, 1.5)


## Fire extinguisher cabinet (red, on the wall).
static func extinguisher() -> Node3D:
	var n := Node3D.new()
	var red := ArtStyle.painted(ArtStyle.FIRE_RED)
	_add(n, Vector3(0.42, 0.62, 0.18), red, Vector3(0, 0.55, 0.09))
	_add(n, Vector3(0.34, 0.4, 0.01), ArtStyle.plastic(Color("f4f1ea")), Vector3(0, 0.52, 0.185))
	_text(n, "消火器", 0.07, ArtStyle.FIRE_RED, Vector3(0, 0.6, 0.192))
	_text(n, "FIRE EXT.", 0.035, ArtStyle.FIRE_RED, Vector3(0, 0.46, 0.192))
	# red lamp above (fire alarm)
	MeshKit.add(n, MeshKit.sphere(0.05, 10), ArtStyle.led(Color("ff3b2e")), Vector3(0, 1.02, 0.05))
	ArtStyle.finish_prop(n)
	return n


## AED cabinet.
static func aed() -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.42, 0.5, 0.2), ArtStyle.plastic(Color("f7f7f4")), Vector3(0, 1.25, 0.1))
	_add(n, Vector3(0.42, 0.12, 0.205), ArtStyle.plastic(Color("e8743b")), Vector3(0, 1.44, 0.1))
	_text(n, "AED", 0.1, Color("e8743b"), Vector3(0, 1.2, 0.205))
	_text(n, "♥", 0.08, ArtStyle.FIRE_RED, Vector3(0, 1.08, 0.205))
	ArtStyle.finish_prop(n)
	return n


## Coin lockers (1.8 m wide block).
static func lockers() -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(1.84, 1.9, 0.55), ArtStyle.painted(Color("5a78a0")), Vector3(0, 0.95, 0.275))
	_quad(n, 1.76, 1.76, ArtStyle.printed("lockers", 0.45), Vector3(0, 0.98, 0.552))
	_add(n, Vector3(1.84, 0.12, 0.6), ArtStyle.painted(Color("2f3b46")), Vector3(0, 1.96, 0.3))
	_text(n, "コインロッカー  Lockers", 0.06, Color.WHITE, Vector3(0, 1.96, 0.602))
	ArtStyle.finish_prop(n)
	return n


## Row of ticket machines with the fare chart above. n = how many machines (0.78 m each).
static func ticket_machines(count := 3) -> Node3D:
	var n := Node3D.new()
	var w := count * 0.78
	for i in count:
		var x := -w * 0.5 + 0.39 + i * 0.78
		_add(n, Vector3(0.74, 1.5, 0.6), ArtStyle.painted(Color("c9d0d6")), Vector3(x, 0.75, 0.3))
		_quad(n, 0.66, 1.32, ArtStyle.printed("ticket_machine", 0.4), Vector3(x, 0.78, 0.602))
		# lit touch screen on top of the printed face
		MeshKit.add(n, MeshKit.box(Vector3(0.4, 0.34, 0.01)), MeshKit.emissive(Color("7fc4f0"), 0.55), Vector3(x, 0.98, 0.606))
	# fare chart (backlit) and the header
	_add(n, Vector3(w + 0.2, 0.84, 0.08), ArtStyle.stainless(), Vector3(0, 2.15, 0.04))
	_quad(n, w + 0.08, 0.72, ArtStyle.backlit("fare_chart", 1.0), Vector3(0, 2.15, 0.082))
	_add(n, Vector3(w + 0.2, 0.22, 0.1), ArtStyle.painted(ArtStyle.LINE_GREEN), Vector3(0, 2.68, 0.05))
	_text(n, "きっぷうりば  Tickets", 0.09, Color.WHITE, Vector3(0, 2.68, 0.102))
	ArtStyle.finish_prop(n, ArtStyle.PROP_RANGE + 10.0)
	return n


## Drinks vending machine (0.95 m wide). body: the brand colour of the machine.
static func vending_machine(body := Color("2f9be0")) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.95, 1.83, 0.72), ArtStyle.painted(body), Vector3(0, 0.915, 0.36))
	_quad(n, 0.82, 1.62, ArtStyle.backlit("vending_front", ArtStyle.E_SCREEN), Vector3(0, 0.93, 0.722))
	_add(n, Vector3(0.95, 0.08, 0.76), ArtStyle.painted(Color("e9ecef")), Vector3(0, 1.87, 0.38))
	# recycling bin for empty cans next to it
	_add(n, Vector3(0.32, 0.7, 0.32), ArtStyle.plastic(Color("2f6f8f")), Vector3(0.68, 0.35, 0.2))
	MeshKit.add(n, MeshKit.cyl(0.07, 0.07, 0.02, 12), ArtStyle.plastic(ArtStyle.RUBBER), Vector3(0.68, 0.71, 0.2))
	ArtStyle.finish_prop(n)
	return n


## Three recycling bins (燃えるゴミ / びん・かん / ペットボトル).
static func bins() -> Node3D:
	var n := Node3D.new()
	var kinds := [["もえるゴミ", "Burnable", Color("d94a4a")], ["びん・かん", "Cans", Color("2f9be0")],
		["ペットボトル", "PET", Color("1b9a5a")]]
	_add(n, Vector3(1.32, 0.95, 0.42), ArtStyle.stainless(), Vector3(0, 0.475, 0.21))
	for i in 3:
		var x := (i - 1) * 0.44
		var k: Array = kinds[i]
		_add(n, Vector3(0.36, 0.1, 0.02), ArtStyle.plastic(k[2]), Vector3(x, 0.82, 0.425))
		_add(n, Vector3(0.22, 0.06, 0.01), ArtStyle.plastic(ArtStyle.RUBBER), Vector3(x, 0.72, 0.425))
		_text(n, k[0], 0.04, Color.WHITE, Vector3(x, 0.825, 0.437))
		_text(n, k[1], 0.035, ArtStyle.INK, Vector3(x, 0.55, 0.427))
	ArtStyle.finish_prop(n)
	return n


## Platform bench: slats on stainless legs (len_ metres long). Seat faces +Z.
static func bench(len_ := 1.8, seat := ArtStyle.BENCH_GREEN) -> Node3D:
	var n := Node3D.new()
	var m := ArtStyle.plastic(seat)
	for k in 3:
		_add(n, Vector3(len_, 0.035, 0.12), m, Vector3(0, 0.44, 0.18 + k * 0.14))
	for k in 2:
		_add(n, Vector3(len_, 0.11, 0.03), m, Vector3(0, 0.62 + k * 0.15, 0.1), Vector3(-0.15, 0, 0))
	for x in [-len_ * 0.5 + 0.15, len_ * 0.5 - 0.15]:
		_add(n, Vector3(0.05, 0.42, 0.42), ArtStyle.stainless(), Vector3(x, 0.21, 0.32))
	ArtStyle.finish_prop(n)
	return n


## Emergency stop button for the platform (非常停止ボタン), on a pillar or wall.
static func emergency_button() -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.3, 0.42, 0.1), ArtStyle.plastic(Color("f2c230")), Vector3(0, 1.3, 0.05))
	_add(n, Vector3(0.24, 0.06, 0.104), ArtStyle.plastic(ArtStyle.INK), Vector3(0, 1.46, 0.05))
	MeshKit.add(n, MeshKit.cyl(0.07, 0.06, 0.05, 14), ArtStyle.led(Color("ff3b2e")), Vector3(0, 1.28, 0.12),
		Vector3(PI / 2, 0, 0))
	_text(n, "非常停止", 0.035, Color.WHITE, Vector3(0, 1.462, 0.103))
	_text(n, "EMERGENCY", 0.026, ArtStyle.INK, Vector3(0, 1.15, 0.101))
	ArtStyle.finish_prop(n)
	return n


## Square pillar with stainless corner guards, optionally wrapped with a lightbox ad on the front.
static func pillar(w := 0.6, h := ArtStyle.CEILING_H, ad := "", tint := ArtStyle.TILE_WALL) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(w, h, w), ArtStyle.surface("wall_tile", tint, 1.2, 0.5), Vector3(0, h * 0.5, w * 0.5))
	for cx in [-1.0, 1.0]:
		for cz in [0.0, 1.0]:
			_add(n, Vector3(0.05, 1.6, 0.05), ArtStyle.stainless(), Vector3(cx * (w * 0.5 + 0.005), 0.8, cz * w + (0.005 if cz > 0 else -0.005)))
	if ad != "":
		var a := lightbox_ad(ad, w - 0.1, (w - 0.1) * 1.5, 1.6)
		a.position = Vector3(0, 0, w)
		n.add_child(a)
	return n


# ------------------------------------------------------------------ hanging things (origin = ceiling)

## Hanging sign board on two rods. drop = distance from the ceiling to the top of the board.
static func hanging_sign(text: String, width := 2.4, bg := ArtStyle.SIGN_DARK, fg := ArtStyle.SIGN_TEXT,
		drop := 0.25, height := 0.42) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(width, height, 0.08), ArtStyle.painted(bg), Vector3(0, -drop - height * 0.5, 0))
	for x in [-width * 0.35, width * 0.35]:
		_add(n, Vector3(0.025, drop, 0.025), ArtStyle.painted(ArtStyle.STEEL_PAINT), Vector3(x, -drop * 0.5, 0))
	var l := _text(n, text, height * 0.42, fg, Vector3(0, -drop - height * 0.5, 0.045))
	l.width = width / l.pixel_size
	return n


## Yellow exit sign (出口). text e.g. "出口 A1  Exit A1 →".
static func exit_sign(text: String, width := 2.0) -> Node3D:
	return hanging_sign(text, width, ArtStyle.SIGN_EXIT, ArtStyle.SIGN_EXIT_TEXT)


## Double-faced hanging clock (8:12, the morning rush).
static func clock(drop := 0.35) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.03, drop, 0.03), ArtStyle.painted(ArtStyle.STEEL_PAINT), Vector3(0, -drop * 0.5, 0))
	var c := Vector3(0, -drop - 0.24, 0)
	MeshKit.add(n, MeshKit.cyl(0.24, 0.24, 0.08, 24), ArtStyle.painted(Color("3a3f45")), c, Vector3(PI / 2, 0, 0))
	for side in [-1.0, 1.0]:
		var face := MeshKit.add(n, MeshKit.cyl(0.21, 0.21, 0.01, 24), ArtStyle.plastic(Color("fbfbf8")),
			c + Vector3(0, 0, side * 0.041), Vector3(PI / 2, 0, 0))
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for h in 12:
			var a := TAU * h / 12.0
			_add(n, Vector3(0.012, 0.035 if h % 3 == 0 else 0.02, 0.004), ArtStyle.plastic(ArtStyle.INK),
				c + Vector3(sin(a) * 0.18, cos(a) * 0.18, side * 0.048), Vector3(0, 0, -a))
		# hands: 8:12
		var hour_a := TAU * (8.0 + 12.0 / 60.0) / 12.0
		var min_a := TAU * 12.0 / 60.0
		# seen from behind the face is mirrored: x flips, and so does the rotation
		for hand in [[hour_a, 0.11, 0.022], [min_a, 0.17, 0.014]]:
			var a2: float = hand[0]
			var len_: float = hand[1]
			_add(n, Vector3(hand[2], len_, 0.004), ArtStyle.plastic(ArtStyle.INK),
				c + Vector3(side * sin(a2) * len_ * 0.5, cos(a2) * len_ * 0.5, side * 0.052), Vector3(0, 0, -side * a2))
	ArtStyle.finish_prop(n)
	return n


## Ceiling security camera.
static func cctv() -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.04, 0.22, 0.04), ArtStyle.painted(Color("e9ecef")), Vector3(0, -0.11, 0))
	_add(n, Vector3(0.12, 0.11, 0.26), ArtStyle.painted(Color("e9ecef")), Vector3(0, -0.24, 0.06), Vector3(-0.35, 0, 0))
	MeshKit.add(n, MeshKit.cyl(0.035, 0.035, 0.02, 12), ArtStyle.glass_dark(), Vector3(0, -0.29, 0.19), Vector3(PI / 2 - 0.35, 0, 0))
	ArtStyle.finish_prop(n, 30.0)
	return n


## Ceiling loudspeaker for the announcements.
static func speaker() -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.3, 0.16, 0.22), ArtStyle.painted(Color("e9ecef")), Vector3(0, -0.08, 0))
	_add(n, Vector3(0.26, 0.12, 0.01), ArtStyle.plastic(Color("9aa3ab")), Vector3(0, -0.09, 0.111))
	ArtStyle.finish_prop(n, 30.0)
	return n


## Round platform number sign ("1", "2"...), hanging.
static func platform_number(num: int, drop := 0.3) -> Node3D:
	var n := Node3D.new()
	_add(n, Vector3(0.03, drop, 0.03), ArtStyle.painted(ArtStyle.STEEL_PAINT), Vector3(0, -drop * 0.5, 0))
	var c := Vector3(0, -drop - 0.26, 0)
	MeshKit.add(n, MeshKit.cyl(0.26, 0.26, 0.05, 24), ArtStyle.painted(ArtStyle.LINE_GREEN), c, Vector3(PI / 2, 0, 0))
	for side in [-1.0, 1.0]:
		var l := _text(n, str(num), 0.3, Color.WHITE, c + Vector3(0, 0, side * 0.03))
		if side < 0.0:
			l.rotation.y = PI
	ArtStyle.finish_prop(n)
	return n


# ------------------------------------------------------------------ street

## Ground floor shops (6 m wide x 3 m high front, fictional shops) with an awning.
static func shop_front(w := 6.0) -> Node3D:
	var n := Node3D.new()
	_quad(n, w, 3.0, ArtStyle.backlit("shop_front", 0.9), Vector3(0, 1.5, 0.01))
	_add(n, Vector3(w, 0.08, 0.9), ArtStyle.painted(Color("3a3f45")), Vector3(0, 3.05, 0.45))
	return n


## Concrete utility pole with a cross-arm and a transformer (Japanese street look).
static func utility_pole(h := 9.0) -> Node3D:
	var n := Node3D.new()
	var conc := MeshKit.mat(Color("b9b6ae"), 0.9)
	MeshKit.add(n, MeshKit.cyl(0.16, 0.11, h, 10), conc, Vector3(0, h * 0.5, 0))
	_add(n, Vector3(1.6, 0.1, 0.1), ArtStyle.painted(ArtStyle.STEEL_PAINT), Vector3(0, h - 0.6, 0))
	MeshKit.add(n, MeshKit.cyl(0.22, 0.22, 0.6, 12), ArtStyle.painted(Color("8d96a0")), Vector3(0.3, h - 1.6, 0.2))
	# yellow-black guard at the bottom
	for k in 4:
		MeshKit.add(n, MeshKit.cyl(0.165, 0.165, 0.2, 10), ArtStyle.plastic(ArtStyle.LINE_YELLOW if k % 2 == 0 else ArtStyle.INK),
			Vector3(0, 0.3 + k * 0.2, 0))
	return n
