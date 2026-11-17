extends CanvasLayer
## 局内无状态 HUD：监听 EventBus 更新生命、灯油、经验、4 把武器栏、燃灯过载按钮与首领血条。

signal pause_requested
signal flare_requested

var _boss_name: String = "永夜巨像"

@onready var _hp_label: Label = %HpLabel
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _fuel_label: Label = %FuelLabel
@onready var _fuel_bar: ProgressBar = %FuelBar
@onready var _timer_label: Label = %TimerLabel
@onready var _level_label: Label = %LevelLabel
@onready var _arsenal_label: Label = %ArsenalLabel
@onready var _flare_button: Button = %FlareButton
@onready var _xp_bar: ProgressBar = %XpBar
@onready var _boss_box: VBoxContainer = %BossBox
@onready var _boss_label: Label = %BossLabel
@onready var _boss_bar: ProgressBar = %BossBar


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_player_health_changed)
	EventBus.player_fuel_changed.connect(_on_player_fuel_changed)
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.run_time_updated.connect(_on_run_time_updated)
	EventBus.kill_recorded.connect(_on_kill_recorded)
	EventBus.run_started.connect(_on_run_started)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.weapon_evolved.connect(_on_weapon_evolved)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_health_changed.connect(_on_boss_health_changed)
	_refresh_level_and_kills()
	_refresh_arsenal_label()


func update_flare_cooldown(remaining: float, _total: float) -> void:
	if _flare_button == null:
		return
	if remaining > 0.05:
		_flare_button.text = "过载冷却 %.1fs" % remaining
		_flare_button.disabled = true
	else:
		_flare_button.text = "燃灯过载 [Space]"
		_flare_button.disabled = false


func _on_run_started(_seed_value: int) -> void:
	_boss_box.visible = false
	_refresh_level_and_kills()
	_refresh_arsenal_label()
	update_flare_cooldown(0.0, 8.0)


func _on_upgrade_chosen(_upgrade: UpgradeData) -> void:
	_refresh_arsenal_label()


func _on_weapon_evolved(_weapon_id: StringName, _evolved_name: String) -> void:
	_refresh_arsenal_label()


func _on_boss_spawned(boss_name: String, max_hp: int) -> void:
	_boss_name = boss_name
	_boss_bar.max_value = float(maxi(1, max_hp))
	_boss_bar.value = float(maxi(1, max_hp))
	_boss_label.text = "【首领降临】%s  %d/%d" % [_boss_name, max_hp, max_hp]
	_boss_box.visible = true


func _on_boss_health_changed(current_hp: int, max_hp: int) -> void:
	if current_hp <= 0:
		_boss_box.visible = false
		return
	_boss_bar.max_value = float(maxi(1, max_hp))
	_boss_bar.value = float(clampi(current_hp, 0, max_hp))
	_boss_label.text = "【首领】%s  %d/%d" % [_boss_name, current_hp, max_hp]
	_boss_box.visible = true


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


func _refresh_arsenal_label() -> void:
	if _arsenal_label == null:
		return
	var parts: Array[String] = []
	var bolt_rk: int = roundi(GameState.get_stat(&"lantern_bolt_rank", 1.0))
	if GameState.is_weapon_evolved(&"lantern_bolt"):
		parts.append("★曜阳圣裁")
	else:
		parts.append("提灯光弹Lv.%d" % bolt_rk)
	var orbit_rk: int = roundi(GameState.get_stat(&"cinder_orbit_rank", 0.0))
	if orbit_rk > 0:
		if GameState.is_weapon_evolved(&"cinder_orbit"):
			parts.append("★日冕火轮")
		else:
			parts.append("余烬环刃Lv.%d" % orbit_rk)
	var nova_rk: int = roundi(GameState.get_stat(&"sanctuary_nova_rank", 0.0))
	if nova_rk > 0:
		if GameState.is_weapon_evolved(&"sanctuary_nova"):
			parts.append("★破晓极光")
		else:
			parts.append("净火圣环Lv.%d" % nova_rk)
	var cross_rk: int = roundi(GameState.get_stat(&"solar_cross_rank", 0.0))
	if cross_rk > 0:
		if GameState.is_weapon_evolved(&"solar_cross"):
			parts.append("★审判天轮")
		else:
			parts.append("圣银十字Lv.%d" % cross_rk)
	_arsenal_label.text = "武装: " + " | ".join(parts)


func _on_flare_button_pressed() -> void:
	flare_requested.emit()


func _on_pause_button_pressed() -> void:
	pause_requested.emit()
