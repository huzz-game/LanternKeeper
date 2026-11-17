extends Control
## Component specimen only. This is not a proposed pause-screen layout.

@onready var _detail: Label = $Center/Column/Detail


func _ready() -> void:
	$Center/Column/Slots/ArtOne.present({"id": "firefly", "name": "萤弹", "kind": "art",
		"rank": 5, "awakened": true, "description": "追踪最近影团，逐级增加萤弹",
		"recipe_id": "bottle", "recipe_name": "聚萤瓶"})
	$Center/Column/Slots/ArtTwo.present({"id": "dandelion", "name": "蒲公英", "kind": "art",
		"rank": 2, "description": "飘向暗处，落地伤敌并开花",
		"recipe_id": "wind", "recipe_name": "风铃"})
	$Center/Column/Slots/ArtThree.present({"id": "", "kind": "art"})
	$Center/Column/Slots/ArtFour.present({"id": "star", "name": "回旋星", "kind": "art",
		"rank": 1, "description": "贯穿影团，飞到远处后折返"})
	$Center/Column/Slots/WickOne.present({"id": "bottle", "name": "聚萤瓶", "kind": "wick",
		"rank": 1, "description": "萤火经验 +10%", "recipe_id": "firefly", "recipe_name": "萤弹"})
	$Center/Column/Slots/WickTwo.present({"id": "long_wick", "name": "长明芯", "kind": "wick",
		"rank": 5, "description": "光域 +8%"})
	$Center/Column/Slots/WickThree.present({"id": "", "kind": "wick"})
	$Center/Column/Slots/WickFour.present({"id": "chart", "name": "星图", "kind": "wick",
		"rank": 2, "description": "光迹持续 +0.4 秒"})
	$Center/Column/Slots/ArtOne.grab_focus()


func _on_detail_requested(data: Dictionary) -> void:
	var id: String = str(data.get("id", ""))
	_detail.text = str(data.get("name", "空槽")) + "\n" \
		+ str(data.get("description", "升级时选择新物品以填入此槽"))
	if not str(data.get("recipe_name", "")).is_empty():
		_detail.text += "\n觉醒搭配 · " + str(data.recipe_name)
	_detail.tooltip_text = id
