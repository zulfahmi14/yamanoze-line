class_name LevelData
extends Resource
## One ride (level) of Tsurikawa!. All tuning numbers live here.

enum Ev { CURVE, PUSH, BRAKE, EXPRESS, EMERGENCY, WIND }

@export var number := 1
@export var title_key := ""
@export var tip_key := ""
@export var train_type_key := "TRAIN_LOCAL"
@export var from_station := {"ja": "", "en": ""}
@export var to_station := {"ja": "", "en": ""}
@export var duration := 40.0
@export var difficulty := 1
@export var scenery := "city"  # city, river, suburb, rush

# --- balance model
@export var fall_angle_deg := 40.0
@export var gravity := 1.4  # G: how unstable standing is
@export var damping := 2.6  # D
@export var balance_strength := 1.6  # M: his own balance (legs). Bigger = more forgiving
@export var balance_width := 0.12  # W: lean (rad) at which his legs push back at full strength
@export var control := 6.0  # K: strength of the player's correction
@export var push_gain := 1.0  # C
@export var body_sway := 0.12  # S: small random sway of the body
@export var pitch_enabled := false
@export var strap_enabled := false

# --- train motion
@export var sway_waves: Array[Vector3] = []  # (amplitude, frequency Hz, phase)
@export var joint_interval := 2.2  # seconds between rail joints ("katan-koton"); 0 = none
@export var joint_strength := 0.6
@export var track_preview_sec := 3.0  # how far ahead the rails are visible
@export var crowd := 0.2  # 0..1 how full the car is (visual)
## Each event: {"t": start sec, "type": Ev, "dir": -1/1, "strength": float, "len": sec}
@export var events: Array[Dictionary] = []


func station_name(which: Dictionary) -> String:
	var lang: String = TranslationServer.get_locale().substr(0, 2)
	return str(which.get(lang, which.get("en", "")))
