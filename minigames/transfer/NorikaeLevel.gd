class_name NorikaeLevel
extends RefCounted
## One morning of Norikae Dash!: get from `home` to the office near `office` before `deadline`.
## Each morning has several `variants` (start time + the day's events); one is picked per play.
##
## Events (Dictionaries, `type`):
##   delay:   {line, at, from, to, min, announce}  trains leaving `at` between from..to wait `min`
##   suspend: {line, at, from, to, announce}       trains reaching `at` between from..to end there
##   full:    {line, kind, at, from, to}           those trains are too packed to board at `at`
##            (always known: the departure board shows 満員)
## `announce` = when the LED / map tells you (minutes after midnight). Until then nobody knows,
## not even the route finder.

var number := 1
var title_key := ""
var tip_key := ""
var difficulty := 1
var theme := "city"  # city | river | rain | rush (background colours only)
var home := ""
var office := ""
var office_walk := 5  # minutes from the station to the office door
var deadline := 525  # 8:45
var lines: Array = []  # active lines (the map shows only these)
var cars := false  # choose your car (乗車位置) from this level on
var clock_running := false  # the clock keeps going while you plan on the platform
var variants: Array = []  # [{start, events}]


func station_name(id: String, lang := "") -> String:
	return NorikaeNetwork.station_name(id, lang)


func route_name() -> String:
	return "%s → %s" % [station_name(home), station_name(office)]
