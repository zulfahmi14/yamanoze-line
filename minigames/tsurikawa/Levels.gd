class_name TsurikawaLevels
extends RefCounted
## The 5 first rides. Station names are real place names; everything else is original.

const COUNT := 5


static func get_level(n: int) -> LevelData:
	match n:
		1: return _lv1()
		2: return _lv2()
		3: return _lv3()
		4: return _lv4()
		5: return _lv5()
	return _lv1()


static func _ev(t: float, type: int, dir: int, strength: float, length: float) -> Dictionary:
	return {"t": t, "type": type, "dir": dir, "strength": strength, "len": length}


static func _lv1() -> LevelData:
	var L := LevelData.new()
	L.number = 1
	L.title_key = "LV1_TITLE"
	L.tip_key = "LV1_TIP"
	L.from_station = {"ja": "渋谷", "en": "Shibuya"}
	L.to_station = {"ja": "原宿", "en": "Harajuku"}
	L.duration = 40.0
	L.difficulty = 1
	L.scenery = "city"
	L.fall_angle_deg = 45
	L.gravity = 1.0
	L.balance_strength = 1.8
	L.body_sway = 0.10
	L.sway_waves = [Vector3(0.6, 0.22, 0.0), Vector3(0.3, 0.53, 1.3)]
	L.joint_interval = 2.6
	L.joint_strength = 0.5
	L.track_preview_sec = 3.0
	L.crowd = 0.15
	L.events = [
		_ev(16.0, LevelData.Ev.CURVE, 1, 2.6, 5.0),
		_ev(28.0, LevelData.Ev.CURVE, -1, 2.6, 5.0),
	]
	return L


static func _lv2() -> LevelData:
	var L := LevelData.new()
	L.number = 2
	L.title_key = "LV2_TITLE"
	L.tip_key = "LV2_TIP"
	L.from_station = {"ja": "高田馬場", "en": "Takadanobaba"}
	L.to_station = {"ja": "目白", "en": "Mejiro"}
	L.duration = 55.0
	L.difficulty = 2
	L.scenery = "city"
	L.fall_angle_deg = 43
	L.gravity = 1.1
	L.balance_strength = 1.8
	L.body_sway = 0.12
	L.strap_enabled = true
	L.sway_waves = [Vector3(0.7, 0.25, 0.4), Vector3(0.35, 0.61, 2.0)]
	L.joint_interval = 2.2
	L.joint_strength = 0.55
	L.track_preview_sec = 2.6
	L.crowd = 0.3
	L.events = [
		_ev(9.0, LevelData.Ev.CURVE, -1, 2.6, 5.0),
		_ev(20.0, LevelData.Ev.CURVE, 1, 2.8, 6.0),
		_ev(30.0, LevelData.Ev.CURVE, -1, 2.6, 4.0),
		_ev(36.0, LevelData.Ev.CURVE, 1, 2.6, 4.0),
		_ev(45.0, LevelData.Ev.CURVE, -1, 2.8, 5.0),
	]
	return L


static func _lv3() -> LevelData:
	var L := LevelData.new()
	L.number = 3
	L.title_key = "LV3_TITLE"
	L.tip_key = "LV3_TIP"
	L.from_station = {"ja": "秋葉原", "en": "Akihabara"}
	L.to_station = {"ja": "神田", "en": "Kanda"}
	L.duration = 65.0
	L.difficulty = 3
	L.scenery = "river"
	L.fall_angle_deg = 42
	L.gravity = 1.2
	L.balance_strength = 1.8
	L.body_sway = 0.14
	L.strap_enabled = true
	L.sway_waves = [Vector3(0.75, 0.27, 0.9), Vector3(0.4, 0.66, 0.2), Vector3(0.2, 1.3, 1.1)]
	L.joint_interval = 1.9
	L.joint_strength = 0.6
	L.track_preview_sec = 2.2
	L.crowd = 0.45
	L.events = [
		_ev(8.0, LevelData.Ev.CURVE, 1, 2.8, 5.0),
		_ev(17.0, LevelData.Ev.WIND, -1, 2.4, 4.0),
		_ev(24.0, LevelData.Ev.PUSH, 1, 3.2, 0.6),
		_ev(31.0, LevelData.Ev.WIND, 1, 2.4, 4.0),
		_ev(39.0, LevelData.Ev.CURVE, -1, 2.8, 5.0),
		_ev(47.0, LevelData.Ev.PUSH, -1, 3.4, 0.6),
		_ev(53.0, LevelData.Ev.CURVE, 1, 2.8, 4.0),
	]
	return L


static func _lv4() -> LevelData:
	var L := LevelData.new()
	L.number = 4
	L.title_key = "LV4_TITLE"
	L.tip_key = "LV4_TIP"
	L.train_type_key = "TRAIN_EXPRESS"
	L.from_station = {"ja": "池袋", "en": "Ikebukuro"}
	L.to_station = {"ja": "大塚", "en": "Otsuka"}
	L.duration = 80.0
	L.difficulty = 4
	L.scenery = "suburb"
	L.fall_angle_deg = 40
	L.gravity = 1.4
	L.balance_strength = 1.8
	L.body_sway = 0.15
	L.strap_enabled = true
	L.pitch_enabled = true
	L.sway_waves = [Vector3(0.9, 0.3, 0.1), Vector3(0.5, 0.7, 2.4), Vector3(0.25, 1.4, 0.6)]
	L.joint_interval = 1.6
	L.joint_strength = 0.7
	L.track_preview_sec = 1.8
	L.crowd = 0.6
	L.events = [
		_ev(10.0, LevelData.Ev.CURVE, -1, 3.2, 5.0),
		_ev(19.0, LevelData.Ev.EXPRESS, 1, 2.6, 2.5),
		_ev(27.0, LevelData.Ev.BRAKE, 1, 2.8, 3.0),
		_ev(35.0, LevelData.Ev.CURVE, 1, 3.4, 5.0),
		_ev(43.0, LevelData.Ev.PUSH, -1, 3.8, 0.6),
		_ev(50.0, LevelData.Ev.EXPRESS, -1, 2.8, 2.5),
		_ev(57.0, LevelData.Ev.CURVE, -1, 3.0, 4.0),
		_ev(64.0, LevelData.Ev.CURVE, 1, 3.0, 4.0),
		_ev(70.0, LevelData.Ev.BRAKE, 1, 2.8, 2.5),
	]
	return L


static func _lv5() -> LevelData:
	var L := LevelData.new()
	L.number = 5
	L.title_key = "LV5_TITLE"
	L.tip_key = "LV5_TIP"
	L.train_type_key = "TRAIN_RUSH"
	L.from_station = {"ja": "品川", "en": "Shinagawa"}
	L.to_station = {"ja": "渋谷", "en": "Shibuya"}
	L.duration = 100.0
	L.difficulty = 5
	L.scenery = "rush"
	L.fall_angle_deg = 39
	L.gravity = 1.45
	L.balance_strength = 1.75
	L.body_sway = 0.16
	L.strap_enabled = true
	L.pitch_enabled = true
	L.sway_waves = [Vector3(0.95, 0.31, 0.7), Vector3(0.5, 0.74, 1.9), Vector3(0.3, 1.5, 0.3)]
	L.joint_interval = 1.4
	L.joint_strength = 0.75
	L.track_preview_sec = 1.2
	L.crowd = 1.0
	L.events = [
		_ev(9.0, LevelData.Ev.CURVE, 1, 3.2, 5.0),
		_ev(16.0, LevelData.Ev.PUSH, -1, 3.6, 0.6),
		_ev(22.0, LevelData.Ev.EXPRESS, -1, 2.8, 2.5),
		_ev(29.0, LevelData.Ev.CURVE, -1, 3.4, 5.0),
		_ev(37.0, LevelData.Ev.BRAKE, 1, 3.0, 3.0),
		_ev(44.0, LevelData.Ev.PUSH, 1, 3.8, 0.6),
		_ev(49.0, LevelData.Ev.CURVE, 1, 3.0, 4.0),
		_ev(57.0, LevelData.Ev.CURVE, -1, 3.0, 4.0),
		_ev(62.0, LevelData.Ev.WIND, 1, 2.6, 4.0),
		_ev(70.0, LevelData.Ev.EXPRESS, 1, 3.0, 2.5),
		_ev(77.0, LevelData.Ev.EMERGENCY, 1, 3.8, 2.5),
		_ev(85.0, LevelData.Ev.CURVE, -1, 3.2, 5.0),
	]
	return L
