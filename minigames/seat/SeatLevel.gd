class_name SeatLevel
extends RefCounted
## One ride of Seat Hunter!: you stand in front of a 7-seat bench (seats 0..6, left to right on
## screen) while the train runs through `stations`. stations[0] = where you boarded,
## stations[-1] = your destination. Stops 1 .. stations.size() - 2 are the chances to sit.
##
## Each ride has several `variants` (who gets off where), one is chosen at random per play.
## A variant (built by SeatLevels from a seed, checked by tests) is a Dictionary:
##   start:   int, the seat you stand in front of at the beginning
##   sitters: Array of 7 Dictionaries, one per seat:
##            leave: stop (0 = rides past your destination)   style: cue script (SeatSim.STYLES)
##            fake: stop where they stand up and sit back down   partner: -1/+1, the neighbour who
##            slides over when they leave (so the neighbour's seat is the one that frees)
##            shiver: stop where they put a jacket on because the air-con is cold (not leaving)
##            look: int, visual seed
##   rivals:  Array of {pos: float, preset: String}  people standing in front of the bench
##   board:   Array of {stop, kind: "rival"|"elder"|"pregnant"|"injured", preset?, door: -1|1}

var number := 1
var title_key := ""
var tip_key := ""
var difficulty := 1
var theme := "city"  # city | river | rain | rush (sky, weather, scenery outside)
var stations: Array = []  # [{"ja", "en"}, ...]
var par := 2  # get a seat at or before this stop for the "fast" star
var run_time := 14.0  # seconds between two stations
var cue_scale := 1.0  # how visible the hints are (0..1, lower = subtler)
var lead_scale := 1.0  # how early before the doors open the hints start
var bubbles := 1.0  # 1 = big hint icons above heads, 0.5 = small and short, 0 = none
var noise := 0.0  # how many fidgets / LCD glances from people who are not getting off (0..1)
var crowd := 0.3  # visual
# Your legs (stamina, in points): standing drains them, sitting recharges them, empty = the ride is over.
var stamina_max := 100.0  # capacity (also the length of the bar: 100 = full width)
var drain := 1.0  # points per second while standing still
var walk_drain := 1.0  # extra points per second while walking to another seat
var brake_cost := 0.0  # points lost to each jolt when the train brakes into a station
var recharge := 6.0  # points per second while seated


## Seconds you can stand still from a full bar (shown on the intro card).
func stand_seconds() -> int:
	return int(stamina_max / maxf(drain, 0.01))
var variants: Array = []


func stop_count() -> int:
	return stations.size() - 1  # the last one is the destination


func station_name(i: int, lang := "") -> String:
	if lang == "":
		lang = TranslationServer.get_locale().substr(0, 2)
	var st: Dictionary = stations[clampi(i, 0, stations.size() - 1)]
	return str(st.get(lang, st.get("en", "")))


func route_name() -> String:
	return "%s → %s" % [station_name(0), station_name(stations.size() - 1)]
