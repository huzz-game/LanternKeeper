class_name NightIcons
extends RefCounted
## Shared atlas resources, no runtime texture allocation in HUD updates.

const ARTS: Dictionary[String, Texture2D] = {
	"sig_ying": preload("res://assets/vfx/icons/bottle.tres"),
	"sig_hua": preload("res://assets/vfx/icons/wind.tres"),
	"sig_xing": preload("res://assets/vfx/icons/chart.tres"),
	"sig_tong": preload("res://assets/vfx/icons/hearth.tres"),
	"beacon": preload("res://assets/vfx/icons/beacon.tres"),
	"firefly": preload("res://assets/vfx/icons/firefly.tres"),
	"orbit": preload("res://assets/vfx/icons/orbit.tres"),
	"pulse": preload("res://assets/vfx/icons/pulse.tres"),
	"star": preload("res://assets/vfx/icons/star.tres"),
	"prism": preload("res://assets/vfx/icons/prism.tres"),
	"thorn": preload("res://assets/vfx/icons/thorn.tres"),
	"lantern": preload("res://assets/vfx/icons/lantern.tres"),
	"dandelion": preload("res://assets/vfx/icons/dandelion.tres"),
	"split": preload("res://assets/vfx/icons/shears.tres"),
	"burn": preload("res://assets/vfx/icons/hearth.tres"),
	"pull": preload("res://assets/vfx/icons/oil.tres"),
	"scope": preload("res://assets/vfx/icons/glass.tres"),
	"haste": preload("res://assets/vfx/icons/bell.tres"),
	"guard": preload("res://assets/vfx/icons/long_wick.tres"),
	"bottle": preload("res://assets/vfx/icons/bottle.tres"),
	"lifesteal": preload("res://assets/vfx/icons/ribbon.tres"),
	"armor": preload("res://assets/vfx/icons/thorn.tres"),
	"barrier": preload("res://assets/vfx/icons/wind.tres"),
	"regen": preload("res://assets/vfx/icons/chart.tres"),
	"agile": preload("res://assets/vfx/icons/wind.tres"),
	"crit": preload("res://assets/vfx/icons/star.tres"),
	"fortune": preload("res://assets/vfx/icons/dandelion.tres"),
	"boon_power": preload("res://assets/vfx/icons/firefly.tres"),
	"boon_haste": preload("res://assets/vfx/icons/bell.tres"),
	"boon_dust": preload("res://assets/vfx/icons/star.tres"),
	"long_wick": preload("res://assets/vfx/icons/long_wick.tres"),
	"glass": preload("res://assets/vfx/icons/glass.tres"),
	"oil": preload("res://assets/vfx/icons/oil.tres"),
	"bell": preload("res://assets/vfx/icons/bell.tres"),
	"chart": preload("res://assets/vfx/icons/chart.tres"),
	"shears": preload("res://assets/vfx/icons/shears.tres"),
	"wind": preload("res://assets/vfx/icons/wind.tres"),
	"ribbon": preload("res://assets/vfx/icons/ribbon.tres"),
	"hearth": preload("res://assets/vfx/icons/hearth.tres"),
}

const TAGS: Dictionary[String, Texture2D] = {
	"link": preload("res://assets/vfx/icons/tag_link.tres"),
	"split": preload("res://assets/vfx/icons/tag_split.tres"),
	"burn": preload("res://assets/vfx/icons/tag_burn.tres"),
	"pull": preload("res://assets/vfx/icons/tag_pull.tres"),
	"scope": preload("res://assets/vfx/icons/tag_scope.tres"),
	"haste": preload("res://assets/vfx/icons/tag_haste.tres"),
	"guard": preload("res://assets/vfx/icons/tag_guard.tres"),
}

const TAG_NAMES: Dictionary[String, String] = {
	"link": "结界",
	"split": "投射",
	"burn": "爆燃",
	"pull": "牵引",
	"scope": "广域",
	"haste": "急速",
	"guard": "守御",
}

const HERO_PASSIVES: Dictionary[String, Texture2D] = {
	"ah_ying": preload("res://assets/vfx/icons/bottle.tres"),
	"hua_ling": preload("res://assets/vfx/icons/wind.tres"),
	"xing_chuan": preload("res://assets/vfx/icons/chart.tres"),
	"tong_hu": preload("res://assets/vfx/icons/hearth.tres"),
}

const FALLBACKS: Dictionary[String, String] = {
	"wide": "prism",
	"focus": "prism",
	"heal": "hearth",
}

const RANK_BADGES: Array[Texture2D] = [
	preload("res://assets/vfx/badges/rank_1.svg"),
	preload("res://assets/vfx/badges/rank_2.svg"),
	preload("res://assets/vfx/badges/rank_3.svg"),
	preload("res://assets/vfx/badges/rank_4.svg"),
	preload("res://assets/vfx/badges/rank_5.svg"),
]

const AWAKENED_CREST: Texture2D = preload("res://assets/vfx/badges/crest_awakened.svg")


static func texture_for(id: String) -> Texture2D:
	if ARTS.has(id):
		return ARTS[id]
	if HERO_PASSIVES.has(id):
		return HERO_PASSIVES[id]
	if TAGS.has(id):
		return TAGS[id]
	return ARTS.get(FALLBACKS.get(id, id), null)


static func tag_texture(tag: String) -> Texture2D:
	return TAGS.get(tag, null)


static func tag_label(tag: String) -> String:
	return TAG_NAMES.get(tag, tag)


static func hero_passive_texture(hero_id: String) -> Texture2D:
	return HERO_PASSIVES.get(hero_id, ARTS["firefly"])


static func rank_badge_texture(rank: int) -> Texture2D:
	if rank <= 0:
		return null
	var idx: int = clampi(rank - 1, 0, RANK_BADGES.size() - 1)
	return RANK_BADGES[idx]


static func awakened_crest_texture() -> Texture2D:
	return AWAKENED_CREST
