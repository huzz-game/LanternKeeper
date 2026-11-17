extends Node
## 平台服务抽象层：封装 Steam（买断制无广告）、海外移动端（免费+激励视频+去广告内购）、国内 TapTap（无版号纯测试包，禁用商业化）。

signal rewarded_ad_completed(placement: String, rewarded: bool)
signal iap_completed(product_id: StringName, success: bool)


func is_steam_available() -> bool:
	return Engine.has_singleton("Steam") or OS.has_feature("steam")


func is_taptap_cn_playtest() -> bool:
	return OS.has_feature("taptap_cn")


func is_rewarded_placement_available() -> bool:
	if is_taptap_cn_playtest():
		return false
	# An SDK completion callback is required for mobile ad rewards.
	# No mobile ad provider is connected in this project yet.
	return not OS.has_feature("mobile") or GameState.ads_removed


func uses_ad_for_blessing() -> bool:
	return OS.has_feature("mobile") and not is_taptap_cn_playtest() and not GameState.ads_removed


func request_rewarded_ad(placement: String) -> void:
	# PC and existing no-ad entitlements retain their free blessing.
	rewarded_ad_completed.emit(placement, is_rewarded_placement_available())


func purchase_remove_ads() -> bool:
	# No store provider or verified receipt is available. Never fabricate a
	# successful purchase or persist an entitlement from a button press.
	iap_completed.emit(&"remove_ads", false)
	return false


func unlock_achievement(achievement_id: String) -> void:
	if not Engine.has_singleton("Steam"):
		return
	var steam_singleton: Object = Engine.get_singleton("Steam")
	if steam_singleton != null and steam_singleton.has_method(&"setAchievement"):
		steam_singleton.call(&"setAchievement", achievement_id)
		if steam_singleton.has_method(&"storeStats"):
			steam_singleton.call(&"storeStats")
