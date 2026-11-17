class_name MetaTalentData
extends Resource
## 局外圣所永久天赋配置资源。

@export var id: StringName = &""
@export var title: String = ""
@export var description: String = ""
@export var base_cost: int = 10
@export var cost_step: int = 8
@export var max_rank: int = 5
@export var stat_key: StringName = &""
@export var stat_delta_per_rank: float = 0.0


func get_cost_for_rank(current_rank: int) -> int:
	return maxi(1, base_cost + maxi(0, current_rank) * cost_step)
