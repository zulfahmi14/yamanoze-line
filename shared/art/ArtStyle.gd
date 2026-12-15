class_name ArtStyle
extends RefCounted
## The shared art standard of yamanoze-line: colours, standard sizes and material presets.
## Every game builds its 3D scenes with these so the bundle looks like one product.
## Rules and reasons: docs/ASSET_GUIDE.md. Units: 1 = 1 metre.

# ------------------------------------------------------------------ colours

## Our own fictional loop railway, "Yamanoze line" (やまのぜ線), a play on the Yamanote Line.
## Lime green like a Tokyo loop line, but never a real company's logo or livery.
const LINE_GREEN := Color("7cc242")
const LINE_YELLOW := Color("f2c230")
const EXPRESS := Color("ffa630")  # 外回り Outer Loop (orange on boards and maps)
const LOCAL := Color("5df29b")  # 内回り Inner Loop (green on LED boards)

## Each station has its own colour band on the walls (like a theme colour). Cycled by station number.
const STATION_BANDS := [Color("2f9be0"), Color("e8743b"), Color("1b9a5a"), Color("8e5bb8"), Color("d94a4a"),
	Color("f2c230")]

## Signage (Japanese-station style): direction boards dark with white text, exits yellow with black,
## LED boards black with orange/green, emergency things red.
const SIGN_DARK := Color("1f2933")
const SIGN_TEXT := Color("ffffff")
const SIGN_EXIT := Color("f2c230")
const SIGN_EXIT_TEXT := Color("1f2933")
const LED_BG := Color("15191d")
const LED_ORANGE := Color("ffa630")
const LED_GREEN := Color("5df29b")
const FIRE_RED := Color("d83a2e")
const INK := Color("1f2933")
const INK_SOFT := Color("5f6b76")

## Surfaces
const TILE_WALL := Color("f1efe9")
const CEILING := Color("d9dbdc")
const CONCRETE := Color("c8c6c0")
const STEEL_PAINT := Color("6b737a")
const STAINLESS := Color("c3c8cd")
const RUBBER := Color("2b2f36")
const BENCH_GREEN := Color("2f7d58")
const CAR_BODY := Color("dfe3e6")
const GLASS_DARK := Color("1b2630")

# ------------------------------------------------------------------ standard sizes (m)

const PERSON_H := 1.7
const CEILING_H := 3.1  # concourse / corridor
const CAR_W := 2.9
const CAR_DOOR_W := 1.3
const CAR_DOOR_PITCH := 5.0
const POSTER_Y := 1.55  # centre of posters and ads
const SIGN_Y := 2.4  # bottom edge of hanging signs (people walk under them)
const WAINSCOT_H := 1.1  # lower wall panels
const BAND_H := 0.08  # station colour band, on top of the wainscot
const HANDRAIL_Y := 0.85

## Small props are not drawn past this distance (mobile GPUs).
const PROP_RANGE := 48.0

# ------------------------------------------------------------------ light levels

const E_LIGHT := 2.2  # ceiling light strips
const E_LIGHTBOX := 1.0  # backlit ads (unshaded: 1.0 = as printed)
const E_SCREEN := 0.95  # vending machine fronts (unshaded)
const E_LED := 1.6  # LED text and indicator lamps

# ------------------------------------------------------------------ materials

static var _cache := {}


static func station_band(n: int) -> Color:
	return STATION_BANDS[posmod(n - 1, STATION_BANDS.size())]


## Painted steel (frames, poles, machine bodies).
static func painted(c: Color) -> StandardMaterial3D:
	return MeshKit.mat(c, 0.55, 0.15)


## Stainless steel. Keep metallic low: there are no reflection probes, high metallic renders black.
static func stainless() -> StandardMaterial3D:
	return MeshKit.mat(STAINLESS, 0.3, 0.3)


static func plastic(c: Color) -> StandardMaterial3D:
	return MeshKit.mat(c, 0.45)


## Glass is opaque and dark: big transparent surfaces sort badly on mobile (black wedges).
static func glass_dark() -> StandardMaterial3D:
	return MeshKit.mat(GLASS_DARK, 0.1, 0.3)


static func light() -> StandardMaterial3D:
	return _emissive_cached("light", Color("fff8ea"), E_LIGHT)


static func led(c: Color) -> StandardMaterial3D:
	return _emissive_cached("led" + c.to_html(), c, E_LED)


## Printed paper / vinyl (posters, maps, timetables): texture name without folder or extension.
static func printed(tex_name: String, rough := 0.5) -> StandardMaterial3D:
	var key := "print:%s:%.2f" % [tex_name, rough]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = MeshKit.tex("res://assets/textures/%s.png" % tex_name)
		m.roughness = rough
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache[key] = m
	return _cache[key]


## Backlit face (lightbox ads, vending machine fronts): unshaded, so the print keeps its exact
## colours whatever the scene lighting is (an emissive + lit texture washes out to white).
## energy scales the brightness (1.0 = the texture as drawn).
static func backlit(tex_name: String, energy := E_LIGHTBOX) -> StandardMaterial3D:
	var key := "lit:%s:%.2f" % [tex_name, energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = MeshKit.tex("res://assets/textures/%s.png" % tex_name)
		m.albedo_color = Color(energy, energy, energy)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache[key] = m
	return _cache[key]


## World-space tiled surface: `tile_m` = how many metres one texture repeat covers.
static func surface(tex_name: String, tint := Color.WHITE, tile_m := 1.2, rough := 0.8) -> StandardMaterial3D:
	return MeshKit.mat(tint, rough, 0.0, "res://assets/textures/%s.png" % tex_name, Vector3.ONE / tile_m, true)


static func _emissive_cached(key: String, c: Color, energy: float) -> StandardMaterial3D:
	if not _cache.has(key):
		_cache[key] = MeshKit.emissive(c, energy)
	return _cache[key]


static func clear_cache() -> void:
	_cache.clear()


# ------------------------------------------------------------------ text

## Flat text in the world (signs, labels). Faces +Z. px = metres per font pixel (font size 96).
static func label(text: String, px: float, color: Color, outline := 0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.bold_font()
	l.font_size = 96
	l.pixel_size = px
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.double_sided = false
	l.shaded = false
	return l


## Text whose glyph height is about `height_m` metres.
static func label_h(text: String, height_m: float, color: Color) -> Label3D:
	return label(text, height_m / 70.0, color)


# ------------------------------------------------------------------ finishing

## Distance culling for small props (and their labels): call on the root of a prop.
static func finish_prop(root: Node, range_m := PROP_RANGE) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		g.visibility_range_end = range_m
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).visibility_range_end = range_m
