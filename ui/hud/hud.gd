extends CanvasLayer
## 局内无状态 HUD：监听 EventBus 更新生命、灯油、经验、倒计时与击杀数。

signal pause_requested

@onready var _hp_label: Label = %HpLabel
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _fuel_label: Label = %FuelLabel
@onready var _fuel_bar: ProgressBar = %FuelBar
@onready var _timer_label: Label = %TimerLabel
@onready var _level_label: Label = %LevelLabel
@onready var _xp_bar: ProgressBar = %XpBar


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_player_health_changed)
	EventBus.player_fuel_changed.connect(_on_player_fuel_changed)
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.run_time_updated.connect(_on_run_time_updated)
	EventBus.kill_recorded.connect(_on_kill_recorded)
	EventBus.run_started.connect(_on_run_started)
	_refresh_level_and_kills()


func _on_run_started(_seed_value: int) -> void:
	_refresh_level_and_kills()


func _on_player_health_changed(current: int, maximum: int) -> void:
	_hp_bar.max_value = float(maxi(1, maximum))
	_hp_bar.value = float(clampi(current, 0, maximum))
	_hp_label.text = "生命 %d/%d" % [current, maximum]


func _on_player_fuel_changed(
		current_fuel: float,
		max_fuel: float,
		effective_radius: float
) -> void:
	_fuel_bar.max_value = maxf(1.0, max_fuel)
	_fuel_bar.value = clampf(current_fuel, 0.0, max_fuel)
	var pct: int = roundi(clampf(current_fuel / maxf(1.0, max_fuel), 0.0, 1.0) * 100.0)
	_fuel_label.text = "灯油 %d%% (%dm)" % [pct, roundi(effective_radius)]


func _on_xp_changed(current_xp: int, required_xp: int, _level: int) -> void:
	_xp_bar.max_value = float(maxi(1, required_xp))
	_xp_bar.value = float(clampi(current_xp, 0, required_xp))
	_refresh_level_and_kills()


func _on_run_time_updated(elapsed: float, target: float) -> void:
	var remain: int = maxi(0, ceili(target - elapsed))
	var mins: int = floori(float(remain) / 60.0)
	var secs: int = remain % 60
	_timer_label.text = "守夜倒计时 %02d:%02d" % [mins, secs]


func _on_kill_recorded(
		_total_kills: int,
		_world_pos: Vector2,
		_xp_value: int,
		_fuel_value: float
) -> void:
	_refresh_level_and_kills()


func _refresh_level_and_kills() -> void:
	_level_label.text = "Lv.%d  击杀: %d" % [GameState.level, GameState.kills]


func _on_pause_button_pressed() -> void:
	pause_requested.emit()
