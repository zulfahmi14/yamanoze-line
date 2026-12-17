extends Node
## Profile, settings and progress. Everything is saved to user://save.cfg.

signal language_changed(lang: String)

const SAVE_PATH := "user://save.cfg"
const LANGUAGES := ["ja", "en"]

## Avatar = stick man colors (shirt, tie).
const AVATARS := [
	{"shirt": Color("2f3b52"), "tie": Color("d94a4a")},  # navy suit, red tie
	{"shirt": Color("4d4d4d"), "tie": Color("2f8fdc")},  # grey suit, blue tie
	{"shirt": Color("1b9a5a"), "tie": Color("f2c230")},  # green, yellow
	{"shirt": Color("8a4fbf"), "tie": Color("f29bc1")},  # purple, pink
]

var profile := {"name": "", "avatar": 0}
var settings := {
	"language": "",
	"sensitivity": 1.0,
	"invert": false,
	"haptics": 1,  # Haptics.Mode: 0 off, 1 soft, 2 normal
	"music_volume": 0.7,
	"sfx_volume": 1.0,
	"norikae_relax": false,  # Norikae Dash!: the clock always stops while you plan
}
## progress[game_id][level_number as String] = best stars (0..3)
var progress := {}

var minigames: Array[MiniGameInfo] = []


func _ready() -> void:
	load_game()
	if settings.language not in LANGUAGES:
		settings.language = "ja" if OS.get_locale_language() == "ja" else "en"
	TranslationServer.set_locale(settings.language)
	get_tree().root.theme = UI.make_theme()
	_register_minigames()


func _register_minigames() -> void:
	minigames.clear()
	minigames.append(MiniGameInfo.create("tsurikawa", "GAME_TSURIKAWA", "GAME_TSURIKAWA_DESC",
		"res://minigames/tsurikawa/LevelSelect.tscn", Color("1b9a5a"), false, 5, "strap"))
	minigames.append(MiniGameInfo.create("kakekomi", "GAME_KAKEKOMI", "GAME_KAKEKOMI_DESC",
		"res://minigames/kakekomi/LevelSelect.tscn", Color("e8743b"), false, 5, "door"))
	minigames.append(MiniGameInfo.create("seat", "GAME_SEAT", "GAME_SEAT_DESC",
		"res://minigames/seat/LevelSelect.tscn", Color("2f8fdc"), false, 5, "seat"))
	minigames.append(MiniGameInfo.create("transfer", "GAME_NORIKAE", "GAME_NORIKAE_DESC",
		"res://minigames/transfer/LevelSelect.tscn", Color("8b5cd6"), false, 5, "transfer"))


func has_profile() -> bool:
	return str(profile.name) != ""


func set_language(lang: String) -> void:
	if lang not in LANGUAGES:
		return
	settings.language = lang
	TranslationServer.set_locale(lang)
	language_changed.emit(lang)
	save_game()


func avatar_colors() -> Dictionary:
	return AVATARS[clampi(int(profile.avatar), 0, AVATARS.size() - 1)]


# ---------------------------------------------------------------- progress

func get_stars(game_id: String, level: int) -> int:
	return int(progress.get(game_id, {}).get(str(level), 0))


func set_stars(game_id: String, level: int, stars: int) -> bool:
	## Returns true if this is a new best.
	if not progress.has(game_id):
		progress[game_id] = {}
	var best := get_stars(game_id, level)
	if stars > best:
		progress[game_id][str(level)] = stars
		save_game()
		return true
	return false


func total_stars(game_id: String) -> int:
	var total := 0
	for v in progress.get(game_id, {}).values():
		total += int(v)
	return total


func is_level_unlocked(game_id: String, level: int) -> bool:
	return level <= 1 or get_stars(game_id, level - 1) > 0


# ---------------------------------------------------------------- save/load

func save_game() -> void:
	var cfg := ConfigFile.new()
	for k in profile:
		cfg.set_value("profile", k, profile[k])
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.set_value("progress", "data", progress)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for k in profile:
		profile[k] = cfg.get_value("profile", k, profile[k])
	for k in settings:
		settings[k] = cfg.get_value("settings", k, settings[k])
	var p = cfg.get_value("progress", "data", {})
	if p is Dictionary:
		progress = p


func reset_all() -> void:
	profile = {"name": "", "avatar": 0}
	progress = {}
	save_game()
