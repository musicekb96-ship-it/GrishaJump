extends Node
class_name GrishaSaveManager

const SAVE_PATH := "user://grishajump_save.cfg"
const SAVE_VERSION := 1

var data: Dictionary = {
	"wallet": 0,
	"best_distance": 0,
	"total_runs": 0,
	"total_distance": 0,
	"total_coins": 0,
	"selected_map": 0,
	"maps_visited": [0],
	"unlocked_achievements": [],
	"selected_character": "grisha",
	"jump_level": 0,
	"jetpack_level": 0,
	"coin_level": 0,
	"music_enabled": true,
	"sfx_enabled": true,
	"music_volume": 0.75,
	"sfx_volume": 0.9
}

func _ready() -> void:
	load_progress()

func load_progress() -> void:
	var config := ConfigFile.new()
	var err := config.load(SAVE_PATH)
	if err != OK:
		return
	var stored_version := int(config.get_value("meta", "version", 0))
	if stored_version != SAVE_VERSION:
		return
	var stored: Dictionary = config.get_value("progress", "data", {})
	var expected := str(config.get_value("meta", "checksum", ""))
	if stored.is_empty() or expected != _checksum(stored):
		return
	data = _sanitize(stored)

func save_progress() -> bool:
	var config := ConfigFile.new()
	config.set_value("meta", "version", SAVE_VERSION)
	config.set_value("meta", "checksum", _checksum(data))
	config.set_value("progress", "data", data)
	return config.save(SAVE_PATH) == OK

func get_value(key: String, fallback: Variant = null) -> Variant:
	return data.get(key, fallback)

func set_value(key: String, value: Variant) -> void:
	data[key] = value

func add_wallet(amount: int) -> void:
	data["wallet"] = maxi(0, int(data.get("wallet", 0)) + amount)

func _checksum(source: Dictionary) -> String:
	var keys := source.keys()
	keys.sort()
	var canonical := ""
	for key in keys:
		canonical += "%s=%s;" % [str(key), str(source[key])]
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(canonical.to_utf8_buffer())
	return context.finish().hex_encode()

func _sanitize(source: Dictionary) -> Dictionary:
	var clean := data.duplicate(true)
	clean["wallet"] = clampi(int(source.get("wallet", 0)), 0, 2000000000)
	clean["best_distance"] = clampi(int(source.get("best_distance", 0)), 0, 2000000000)
	clean["total_runs"] = clampi(int(source.get("total_runs", 0)), 0, 2000000000)
	clean["total_distance"] = clampi(int(source.get("total_distance", 0)), 0, 2000000000)
	clean["total_coins"] = clampi(int(source.get("total_coins", 0)), 0, 2000000000)
	clean["selected_map"] = clampi(int(source.get("selected_map", 0)), 0, 2)
	var visited: Array = []
	var raw_visited: Variant = source.get("maps_visited", [0])
	if raw_visited is Array:
		for map_value in raw_visited:
			var map_id := int(map_value)
			if map_id >= 0 and map_id <= 2 and not visited.has(map_id):
				visited.append(map_id)
	if visited.is_empty():
		visited.append(0)
	clean["maps_visited"] = visited
	var allowed_achievements := ["first_run", "distance_1000", "distance_5000", "coins_100", "runs_10", "all_maps"]
	var unlocked: Array = []
	var raw_unlocked: Variant = source.get("unlocked_achievements", [])
	if raw_unlocked is Array:
		for achievement_value in raw_unlocked:
			var achievement_id := str(achievement_value)
			if allowed_achievements.has(achievement_id) and not unlocked.has(achievement_id):
				unlocked.append(achievement_id)
	clean["unlocked_achievements"] = unlocked
	clean["selected_character"] = "grisha"
	clean["jump_level"] = clampi(int(source.get("jump_level", 0)), 0, 10)
	clean["jetpack_level"] = clampi(int(source.get("jetpack_level", 0)), 0, 10)
	clean["coin_level"] = clampi(int(source.get("coin_level", 0)), 0, 10)
	clean["music_enabled"] = bool(source.get("music_enabled", true))
	clean["sfx_enabled"] = bool(source.get("sfx_enabled", true))
	clean["music_volume"] = clampf(float(source.get("music_volume", 0.75)), 0.0, 1.0)
	clean["sfx_volume"] = clampf(float(source.get("sfx_volume", 0.9)), 0.0, 1.0)
	return clean
