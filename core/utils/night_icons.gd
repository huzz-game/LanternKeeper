class_name NightIcons
extends RefCounted
## Shared atlas resources, no runtime texture allocation in HUD updates.

const ARTS: Dictionary[String, Texture2D] = {
	"long_wick": preload("res://assets/vfx/icons/long_wick.tres"),
	"glass": preload("res://assets/vfx/icons/glass.tres"),
	"oil": preload("res://assets/vfx/icons/oil.tres"),
	"bottle": preload("res://assets/vfx/icons/bottle.tres"),
	"bell": preload("res://assets/vfx/icons/bell.tres"),
	"chart": preload("res://assets/vfx/icons/chart.tres"),
	"shears": preload("res://assets/vfx/icons/shears.tres"),
	"wind": preload("res://assets/vfx/icons/wind.tres"),
	"ribbon": preload("res://assets/vfx/icons/ribbon.tres"),
	"hearth": preload("res://assets/vfx/icons/hearth.tres"),
	"firefly": preload("res://assets/vfx/icons/firefly.tres"),
	"orbit": preload("res://assets/vfx/icons/orbit.tres"),
	"pulse": preload("res://assets/vfx/icons/pulse.tres"),
	"star": preload("res://assets/vfx/icons/star.tres"),
	"prism": preload("res://assets/vfx/icons/prism.tres"),
	"thorn": preload("res://assets/vfx/icons/thorn.tres"),
	"lantern": preload("res://assets/vfx/icons/lantern.tres"),
	"dandelion": preload("res://assets/vfx/icons/dandelion.tres"),
}

const WICKS: Dictionary[String, String] = {
	"bottle": "firefly", "long_wick": "orbit", "bell": "pulse", "chart": "star",
	"glass": "prism", "shears": "thorn", "ribbon": "lantern", "wind": "dandelion",
	"oil": "lantern", "hearth": "firefly", "wide": "prism", "focus": "prism",
	"heal": "hearth",
}


static func texture_for(id: String) -> Texture2D:
	return ARTS.get(id, ARTS.get(WICKS.get(id, id), null))
