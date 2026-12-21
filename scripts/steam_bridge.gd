extends Node
## Steamworks integration bridge.
## Automatically connects to GodotSteam when the GDExtension is installed
## (for Steam Achievements & Cloud Saves), and runs silently offline otherwise.

var steam_ready := false
var steam_api: Object = null


func _ready() -> void:
	if Engine.has_singleton("Steam"):
		steam_api = Engine.get_singleton("Steam")
		if steam_api and steam_api.has_method("steamInitEx"):
			var res = steam_api.call("steamInitEx")
			if typeof(res) == TYPE_DICTIONARY and int(res.get("status", 1)) == 0:
				steam_ready = true
				print("Steamworks initialized cleanly.")


func _process(_delta: float) -> void:
	if steam_ready and steam_api and steam_api.has_method("run_callbacks"):
		steam_api.call("run_callbacks")


func unlock_steam_achievement(ach_id: String) -> void:
	if not steam_ready or steam_api == null:
		return
	var api_name := "ACH_" + ach_id.to_upper()
	if steam_api.has_method("setAchievement"):
		steam_api.call("setAchievement", api_name)
	if steam_api.has_method("storeStats"):
		steam_api.call("storeStats")
