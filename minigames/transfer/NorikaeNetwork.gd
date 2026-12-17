class_name NorikaeNetwork
extends RefCounted
## The rail network of Norikae Dash!: made-up lines through real places in south-west Tokyo.
## Line names, colours and timetables are original (docs/PLAN.md §8: no official names or logos).
## Every line is listed in the morning "inbound" direction (toward the city), and trains only run
## that way: a commute puzzle never needs to go back.
##
## Times are whole minutes. `seg[i]` = minutes a Local needs from stations[i] to stations[i + 1],
## stop included. Faster kinds skip stations and multiply the time by their factor.

## id -> {ja, en, pos (map units: x 0..11 left→right, y 0..16 top→bottom)}
const STATIONS := {
	"shibuya": {"ja": "渋谷", "en": "Shibuya", "pos": Vector2(3.0, 2.0)},
	"ikejiri": {"ja": "池尻大橋", "en": "Ikejiri-Ohashi", "pos": Vector2(2.4, 3.8)},
	"sangenjaya": {"ja": "三軒茶屋", "en": "Sangen-jaya", "pos": Vector2(2.0, 5.5)},
	"komazawa": {"ja": "駒沢大学", "en": "Komazawa-daigaku", "pos": Vector2(2.0, 7.0)},
	"sakura": {"ja": "桜新町", "en": "Sakura-shimmachi", "pos": Vector2(2.0, 8.5)},
	"yoga": {"ja": "用賀", "en": "Yoga", "pos": Vector2(2.0, 10.0)},
	"futako": {"ja": "二子玉川", "en": "Futako-tamagawa", "pos": Vector2(2.0, 11.5)},
	"mizonokuchi": {"ja": "溝の口", "en": "Mizonokuchi", "pos": Vector2(1.2, 13.0)},
	"saginuma": {"ja": "鷺沼", "en": "Saginuma", "pos": Vector2(0.6, 15.0)},
	"kaminoge": {"ja": "上野毛", "en": "Kaminoge", "pos": Vector2(3.5, 12.0)},
	"jiyugaoka": {"ja": "自由が丘", "en": "Jiyugaoka", "pos": Vector2(5.0, 12.0)},
	"hatanodai": {"ja": "旗の台", "en": "Hatanodai", "pos": Vector2(6.5, 12.5)},
	"togoshi": {"ja": "戸越公園", "en": "Togoshi-koen", "pos": Vector2(7.7, 13.0)},
	"oimachi": {"ja": "大井町", "en": "Oimachi", "pos": Vector2(9.2, 13.0)},
	"shinagawa": {"ja": "品川", "en": "Shinagawa", "pos": Vector2(9.2, 10.5)},
	"tamachi": {"ja": "田町", "en": "Tamachi", "pos": Vector2(10.0, 7.5)},
	"shimbashi": {"ja": "新橋", "en": "Shimbashi", "pos": Vector2(10.0, 4.5)},
	"ebisu": {"ja": "恵比寿", "en": "Ebisu", "pos": Vector2(4.6, 3.0)},
	"meguro": {"ja": "目黒", "en": "Meguro", "pos": Vector2(6.0, 4.8)},
	"gotanda": {"ja": "五反田", "en": "Gotanda", "pos": Vector2(7.0, 6.8)},
	"osaki": {"ja": "大崎", "en": "Osaki", "pos": Vector2(8.0, 8.8)},
	"kosugi": {"ja": "武蔵小杉", "en": "Musashi-kosugi", "pos": Vector2(4.2, 15.5)},
	"denenchofu": {"ja": "田園調布", "en": "Den-en-chofu", "pos": Vector2(4.4, 13.9)},
	"gakugei": {"ja": "学芸大学", "en": "Gakugei-daigaku", "pos": Vector2(5.0, 9.5)},
	"nakameguro": {"ja": "中目黒", "en": "Naka-meguro", "pos": Vector2(4.4, 6.4)},
}

## kinds: stops per train kind ("all" = every station). factor: time multiplier between its stops.
## cross: stations where Local ↔ Express is across the same platform (0 min instead of 1).
## wait: extra minutes Locals stand at a station to let the Express overtake (待避).
const LINES := {
	"G": {"key": "NK_LINE_G", "color": Color("1fa59a"), "letter": "G",
		"stations": ["saginuma", "mizonokuchi", "futako", "yoga", "sakura", "komazawa", "sangenjaya", "ikejiri", "shibuya"],
		"seg": [3, 3, 2, 2, 2, 2, 2, 2],
		"kinds": {"local": "all", "semi": ["saginuma", "mizonokuchi", "futako", "yoga", "sangenjaya", "shibuya"],
			"express": ["saginuma", "mizonokuchi", "futako", "sangenjaya", "shibuya"]},
		"cross": ["sangenjaya", "futako"]},
	"R": {"key": "NK_LINE_R", "color": Color("e8842c"), "letter": "R",
		"stations": ["mizonokuchi", "futako", "kaminoge", "jiyugaoka", "hatanodai", "togoshi", "oimachi"],
		"seg": [2, 3, 3, 3, 2, 2],
		"kinds": {"local": "all", "express": ["mizonokuchi", "futako", "jiyugaoka", "hatanodai", "oimachi"]},
		"cross": ["jiyugaoka"]},
	"B": {"key": "NK_LINE_B", "color": Color("2fa0e0"), "letter": "B",
		"stations": ["oimachi", "shinagawa", "tamachi", "shimbashi"],
		"seg": [3, 3, 3],
		"kinds": {"local": "all", "rapid": ["oimachi", "shinagawa", "shimbashi"]},
		"cross": []},
	"H": {"key": "NK_LINE_H", "color": Color("d6455a"), "letter": "H",
		"stations": ["kosugi", "denenchofu", "jiyugaoka", "gakugei", "nakameguro", "shibuya"],
		"seg": [3, 2, 3, 3, 3],
		"kinds": {"local": "all", "express": ["kosugi", "jiyugaoka", "nakameguro", "shibuya"]},
		"cross": ["jiyugaoka"]},
	"Y": {"key": "NK_LINE_Y", "color": Color("6cbb3c"), "letter": "Y",
		"stations": ["shibuya", "ebisu", "meguro", "gotanda", "osaki", "shinagawa", "tamachi", "shimbashi"],
		"seg": [2, 2, 2, 2, 3, 3, 3],
		"kinds": {"local": "all"},
		"cross": []},
}

const FACTOR := {"local": 1.0, "semi": 0.75, "express": 0.7, "rapid": 0.75}
const KIND_KEYS := {"local": "NK_KIND_LOCAL", "semi": "NK_KIND_SEMI", "express": "NK_KIND_EXPRESS", "rapid": "NK_KIND_RAPID"}

## Changing lines: minutes of walking and the car (1..10) nearest the stairs to the other line.
const TRANSFERS := {
	"shibuya:G:Y": {"walk": 5, "car": 9},
	"shibuya:H:Y": {"walk": 4, "car": 2},
	"shibuya:G:H": {"walk": 4, "car": 5},
	"futako:G:R": {"walk": 1, "car": 4},
	"mizonokuchi:G:R": {"walk": 2, "car": 8},
	"jiyugaoka:H:R": {"walk": 2, "car": 6},
	"oimachi:B:R": {"walk": 3, "car": 2},
	"shinagawa:B:Y": {"walk": 2, "car": 7},
	"tamachi:B:Y": {"walk": 1, "car": 5},
	"shimbashi:B:Y": {"walk": 1, "car": 5},
}
const CARS := 10
const MID_CAR := 5


static func station_name(id: String, lang := "") -> String:
	if lang == "":
		lang = TranslationServer.get_locale().substr(0, 2)
	var st: Dictionary = STATIONS.get(id, {})
	return str(st.get(lang, st.get("en", id)))


static func transfer(st: String, a: String, b: String) -> Dictionary:
	var pair := [a, b]
	pair.sort()
	return TRANSFERS.get("%s:%s:%s" % [st, pair[0], pair[1]], {})


## Minutes from getting off line `from_line` to standing on the platform of `to_line` at `st`.
## car: the car you rode in (stairs nearby = faster), 0 = the best car.
static func walk(st: String, from_line: String, to_line: String, car := MID_CAR) -> float:
	if from_line == "":
		return 0.0  # starting at home: you are already on the platform
	if from_line == to_line:
		return 0.0 if st in LINES[to_line].cross else 1.0
	var tr: Dictionary = transfer(st, from_line, to_line)
	if tr.is_empty():
		return 99.0
	return float(maxi(1, int(tr.walk) - car_bonus(st, from_line, to_line, car)))


## The car to ride for the next transfer (the one nearest the stairs), or MID_CAR.
static func best_car(st: String, from_line: String, to_line: String) -> int:
	var tr: Dictionary = transfer(st, from_line, to_line)
	return int(tr.car) if not tr.is_empty() else MID_CAR


## How many minutes the car saves (negative = costs) at this transfer.
static func car_bonus(st: String, from_line: String, to_line: String, car: int) -> int:
	var tr: Dictionary = transfer(st, from_line, to_line)
	if tr.is_empty() or int(tr.walk) < 2:
		return 0
	if car <= 0:
		return 2
	var d := absi(car - int(tr.car))
	if d == 0:
		return 2
	if d == 1:
		return 1
	if d >= 5:
		return -1
	return 0


static func stops_of(line: String, kind: String) -> Array:
	var k = LINES[line].kinds[kind]
	return LINES[line].stations if str(k) == "all" else k


## Minutes a train of `kind` needs between two of its consecutive stops.
static func travel(line: String, kind: String, a: String, b: String) -> int:
	var L: Dictionary = LINES[line]
	var i: int = L.stations.find(a)
	var j: int = L.stations.find(b)
	var sum := 0
	for k in range(i, j):
		sum += int(L.seg[k])
	if kind == "local":
		return sum
	return maxi(1, int(ceil(sum * float(FACTOR[kind]))))


## Lines that stop at a station.
static func lines_at(st: String, active: Array) -> Array:
	var out := []
	for l in active:
		if st in LINES[l].stations:
			out.append(l)
	return out


## Is `b` after `a` on this line (so a train can take you there)?
static func forward(line: String, a: String, b: String) -> bool:
	var s: Array = LINES[line].stations
	return s.find(a) >= 0 and s.find(b) > s.find(a)


static func clock(minutes: float) -> String:
	var m := int(floor(minutes + 0.0001))
	return "%d:%02d" % [m / 60, m % 60]
