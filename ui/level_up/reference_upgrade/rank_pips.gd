class_name ReferenceUpgradeRank
extends HBoxContainer
## Five atlas-backed rank pips; the parent provides the actual choice level.

const FILLED: Texture2D = preload("res://ui/level_up/reference_upgrade/art/rank_filled.tres")
const EMPTY: Texture2D = preload("res://ui/level_up/reference_upgrade/art/rank_empty.tres")

var rank: int = 2

@onready var _pips: Array[TextureRect] = [$One, $Two, $Three, $Four, $Five]


func _ready() -> void:
	present(rank)


func present(value: int) -> void:
	rank = clampi(value, 0, 5)
	for index: int in range(_pips.size()):
		_pips[index].texture = FILLED if index < rank else EMPTY
	accessibility_name = "等级 %d，共 5 级" % rank
