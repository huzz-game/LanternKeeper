class_name NightShell
extends Control
## 无状态界面：展示控制器传入的数据，按钮仅发出意图。

signal command_requested(action: String, value: String)

const CARD: PackedScene = preload("res://ui/night/night_card.tscn")
const UPGRADE_CARD: PackedScene = preload("res://ui/night/upgrade_card.tscn")

var _pages: Dictionary[String, Control] = {}
var _notice_left: float = 0.0
var _slots: Array[NightAbilitySlot] = []
var _flight_tween: Tween
var _active_page: String = "menu"

@onready var backdrop: TextureRect = $Backdrop
@onready var currency: Label = %Currency
@onready var status: Label = %Status
@onready var shop_cards: GridContainer = %ShopCards
@onready var codex: RichTextLabel = %Codex
@onready var health_bar: ProgressBar = %HealthBar
@onready var fuel_bar: ProgressBar = %FuelBar
@onready var xp_bar: ProgressBar = %XPBar
@onready var dawn_bar: ProgressBar = %DawnBar
@onready var stats: Label = %Stats
@onready var build_label: Label = %BuildLabel
@onready var skill_button: Button = %SkillButton
@onready var ultimate_button: Button = %UltimateButton
@onready var boss_bar: ProgressBar = %BossBar
@onready var boss_label: Label = %BossLabel
@onready var notice: Label = %Notice
@onready var pause_info: Label = %PauseInfo
@onready var result_title: Label = %ResultTitle
@onready var result_info: Label = %ResultInfo
@onready var revive_button: Button = %ReviveButton
@onready var retry_button: Button = %RetryButton
@onready var return_button: Button = %ReturnButton
@onready var discard_button: Button = %DiscardButton
@onready var photo_button: Button = %PhotoButton
@onready var master_slider: HSlider = %MasterSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var effects_slider: HSlider = %EffectsSlider
@onready var shake_slider: HSlider = %ShakeSlider
@onready var flash_check: CheckButton = %FlashCheck
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var flower_map: NightFlowerMap = %FlowerMap
@onready var card_flight: TextureRect = $CardFlight
@onready var reference_hud: TextureRect = $HUD/ReferenceLayout/Artwork
@onready var level_badge: Label = $HUD/ReferenceLayout/LevelBadge
@onready var bloom_badge: Label = $HUD/ReferenceLayout/BloomBadge
@onready var active_key: Label = $HUD/ReferenceLayout/ActiveKey
@onready var ultimate_key: Label = $HUD/ReferenceLayout/UltimateKey
@onready var active_cooldown: Label = $HUD/ReferenceLayout/ActiveCooldown
@onready var touch_controls: Control = $HUD/NightTouchControls
@onready var touch_actions: Node2D = $HUD/ReferenceLayout/TouchActions


func _ready() -> void:
	for child: Node in $HUD/ReferenceLayout/BuildSlots.get_children():
		_slots.append(child as NightAbilitySlot)
	_pages = {"menu": $Menu, "prepare": $Prepare, "shop": $Shop,
		"codex": $Book, "settings": $Options, "hud": $HUD,
		"upgrade": $Upgrade, "pause": $Pause, "result": $Result}
	show_page("menu")


func _process(delta: float) -> void:
	touch_actions.visible = touch_controls.is_visible_in_tree()
	_notice_left = maxf(0.0, _notice_left - delta)
	notice.visible = _notice_left > 0.0 and _active_page not in [
		"upgrade", "pause", "result", "settings"]


func show_page(page: String, keep_world: bool = false) -> void:
	_active_page = page
	touch_controls.call("set_gameplay_enabled", page == "hud")
	if page in ["upgrade", "pause", "result", "settings"]:
		notice.hide()
	for key: String in _pages:
		_pages[key].visible = key == page or (keep_world and key == "hud")
	backdrop.visible = not keep_world and page not in ["hud", "menu", "prepare"]
	currency.visible = backdrop.visible
	status.visible = backdrop.visible
	match page:
		"menu":
			$Menu.call("focus_default")
		"prepare":
			$Prepare.call("focus_default")
		"pause":
			%ResumeButton.grab_focus()
		"result":
			if revive_button.visible:
				revive_button.grab_focus()
			else:
				retry_button.grab_focus()
		"settings":
			master_slider.grab_focus()
		"codex":
			%BookBack.grab_focus()
		"shop":
			%ShopBack.grab_focus()


func post_notice(text: String) -> void:
	notice.text = text
	_notice_left = 5.0
	notice.visible = true


func present_profile(stardust: int, shards: int) -> void:
	currency.text = "✦ %d 星砂     ◇ %d 灯芯碎片" % [stardust, shards]
	$Menu.call("present_profile", stardust, shards)


func present_prepare(data: Dictionary) -> void:
	$Prepare.call("fill", data)


func present_choices(cards: Array[Dictionary], rerolls: int) -> void:
	$Upgrade.call("fill", cards, rerolls)


func _on_page_command_requested(action: String, value: String) -> void:
	command_requested.emit(action, value)


func populate(container: Container, cards: Array[Dictionary], action: String) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()
	for entry: Dictionary in cards:
		var scene: PackedScene = UPGRADE_CARD if action == "upgrade" else CARD
		var card: NightCard = scene.instantiate() as NightCard
		container.add_child(card)
		card.setup(str(entry.id), str(entry.heading), str(entry.body), bool(entry.get("enabled", true)))
		card.set_art(str(entry.get("art_id", "")))
		card.selected.connect(_on_card_selected.bind(action, card))
		if action == "upgrade":
			card.reveal(float(card.get_index()) * 0.08)
	if action == "upgrade" and container.get_child_count() > 0:
		(container.get_child(0) as Control).grab_focus()


func update_hud(data: Dictionary) -> void:
	health_bar.max_value = float(data.max_health)
	health_bar.value = float(data.health)
	fuel_bar.max_value = float(data.max_fuel)
	fuel_bar.value = float(data.fuel)
	xp_bar.max_value = float(data.xp_required)
	xp_bar.value = float(data.xp)
	dawn_bar.value = float(data.dawn) * 100.0
	stats.text = str(data.stats)
	build_label.text = str(data.build)
	skill_button.tooltip_text = str(data.skill)
	skill_button.disabled = not bool(data.skill_ready)
	ultimate_button.tooltip_text = str(data.ultimate)
	ultimate_button.disabled = not bool(data.ultimate_ready)
	boss_bar.visible = float(data.boss_hp) > 0.0
	boss_label.visible = boss_bar.visible
	boss_bar.max_value = maxf(1.0, float(data.boss_max))
	boss_bar.value = float(data.boss_hp)
	boss_label.text = str(data.boss_name)
	var skin: ShaderMaterial = reference_hud.material as ShaderMaterial
	skin.set_shader_parameter("health", float(data.health) / maxf(1.0, float(data.max_health)))
	skin.set_shader_parameter("fuel", float(data.fuel) / maxf(1.0, float(data.max_fuel)))
	skin.set_shader_parameter("experience", float(data.xp) / maxf(1.0, float(data.xp_required)))
	skin.set_shader_parameter("dawn", float(data.dawn))
	var cooldown_left: float = float(data.get("active_left", 0.0))
	var cooldown_total: float = maxf(1.0, float(data.get("active_cooldown", 8.0)))
	skin.set_shader_parameter("active_ready", 1.0 - cooldown_left / cooldown_total)
	skin.set_shader_parameter("ultimate_charge", float(data.get("charge_fraction", 0.0)))
	level_badge.text = str(data.get("level", 1))
	bloom_badge.text = "%d%%" % roundi(float(data.get("bloom_ratio", 0.0)) * 100.0)
	active_key.text = Settings.key_label(&"flare").split("/")[0].strip_edges()
	ultimate_key.text = Settings.key_label(&"ultimate").split("/")[0].strip_edges()
	active_cooldown.text = "%.1f" % cooldown_left if cooldown_left > 0.0 else ""
	%PauseButton.tooltip_text = Settings.key_label(&"pause")
	var arts: Dictionary = data.get("arts", {})
	var awakened: Dictionary = data.get("awakened", {})
	var ids: Array = arts.keys()
	for index: int in range(_slots.size()):
		var id: String = str(ids[index]) if index < ids.size() else ""
		_slots[index].present(id, int(arts.get(id, 0)), awakened.has(id))


func fill_settings(data: Dictionary) -> void:
	master_slider.set_value_no_signal(float(data.master))
	music_slider.set_value_no_signal(float(data.music))
	effects_slider.set_value_no_signal(float(data.effects))
	shake_slider.set_value_no_signal(float(data.shake))
	flash_check.set_pressed_no_signal(bool(data.flash))
	fullscreen_check.set_pressed_no_signal(bool(data.fullscreen))
	%GuidanceCheck.set_pressed_no_signal(bool(data.get("guidance", true)))


func _on_pressed(action: String) -> void:
	command_requested.emit(action, "")


func _on_card_selected(id: String, action: String, card: NightCard) -> void:
	if action == "upgrade" and card.icon != null:
		if _flight_tween != null:
			_flight_tween.kill()
		card_flight.texture = card.icon
		card_flight.global_position = card.get_global_rect().get_center() - Vector2(32, 32)
		card_flight.scale = Vector2.ONE
		card_flight.modulate = Color.WHITE
		card_flight.visible = true
		var target: Vector2 = _slots[0].get_global_rect().get_center() - Vector2(32, 32)
		_flight_tween = create_tween().set_ignore_time_scale(true)
		_flight_tween.tween_property(card_flight, "global_position", target, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_flight_tween.parallel().tween_property(card_flight, "scale", Vector2(0.75, 0.75), 0.3)
		_flight_tween.tween_property(card_flight, "modulate:a", 0.0, 0.12)
		_flight_tween.tween_callback(card_flight.hide)
	command_requested.emit(action, id)


func _on_slider_changed(value: float, action: String) -> void:
	command_requested.emit(action, str(value))


func _on_toggled(value: bool, action: String) -> void:
	command_requested.emit(action, "1" if value else "0")
