class_name MiniGameInfo
extends Resource
## Describes one mini game "box" in the HUB. Add a new mini game by registering one of these.

@export var id: String
@export var title_key: String
@export var desc_key: String
@export var scene_path: String
@export var color: Color = Color.WHITE
@export var locked: bool = false
@export var level_count: int = 0
@export var icon: String = "strap"  # DrawIcon kind shown on the HUB box


static func create(p_id: String, p_title: String, p_desc: String, p_scene: String,
		p_color: Color, p_locked: bool, p_levels: int, p_icon := "strap") -> MiniGameInfo:
	var info := MiniGameInfo.new()
	info.id = p_id
	info.title_key = p_title
	info.desc_key = p_desc
	info.scene_path = p_scene
	info.color = p_color
	info.locked = p_locked
	info.level_count = p_levels
	info.icon = p_icon
	return info
