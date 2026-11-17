extends Node
## 平台服务抽象层：封装 Steam / 海外激励广告 / 去广告内购，不可用时自动降级。

signal rewarded_ad_completed(placement: String, rewarded: bool)


func is_steam_available() -> bool:
	return Engine.has_singleton("Steam")


func supports_rewarded_ads() -> bool:
	return OS.has_feature("mobile") and not GameState.ads_removed


func request_rewarded_ad(placement: String) -> void:
	# M1 灰盒原型期使用无阻塞模拟回调，M4 接入真实 AdMob SDK。
	rewarded_ad_completed.emit(placement, true)


func unlock_achievement(_achievement_id: String) -> void:
	if not is_steam_available():
		return
