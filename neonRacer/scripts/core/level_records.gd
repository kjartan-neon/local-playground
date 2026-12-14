extends RefCounted
# Best results per level, saved to local storage (user://level_records.json):
#   const LevelRecords = preload("res://scripts/core/level_records.gd")
#   LevelRecords.record("res://levels/level_1.json", 62.31, 1)
#   var rec := LevelRecords.get_record("res://levels/level_1.json")
# Records are keyed by the level file name ("level_1", ...). Only the best
# time (lowest) and best placement (1st = best) are kept.

const SAVE_PATH := "user://level_records.json"
# User-made levels live in their own folder, separate from the built-in ones.
const USER_LEVELS_DIR := "user://your_levels"


static func _key(path: String) -> String:
	return path.get_file().get_basename()


static func _load() -> Dictionary:
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	if text == "":
		return {}
	var data = JSON.parse_string(text)
	return data if typeof(data) == TYPE_DICTIONARY else {}


static func _save(records: Dictionary) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save level records: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(records, "\t"))


# {"best_time": float, "best_place": int}; {} when nothing was recorded yet.
static func get_record(path: String) -> Dictionary:
	var records := _load()
	return records.get(_key(path), {})


static func record(path: String, time: float, place: int) -> void:
	var records := _load()
	var key := _key(path)
	var old: Dictionary = records.get(key, {})
	if not old.has("best_time") or time < float(old["best_time"]):
		old["best_time"] = time
	if not old.has("best_place") or place < int(old["best_place"]):
		old["best_place"] = place
	records[key] = old
	_save(records)


# All level files under res://levels/, sorted by their number (level_1, level_2, ...)
static func level_paths() -> Array:
	var dir := DirAccess.open("res://levels")
	var paths: Array = []
	if dir:
		for file in dir.get_files():
			if file.begins_with("level_") and file.ends_with(".json"):
				paths.append("res://levels/" + file)
	paths.sort_custom(func(a: String, b: String) -> bool:
		return _number(a) < _number(b))
	return paths


static func ensure_user_dir() -> void:
	DirAccess.make_dir_recursive_absolute(USER_LEVELS_DIR)


# All user-made levels under user://your_levels/, sorted by file name.
static func user_level_paths() -> Array:
	var dir := DirAccess.open(USER_LEVELS_DIR)
	var paths: Array = []
	if dir:
		for file in dir.get_files():
			if file.ends_with(".json") and not file.begins_with("."):
				paths.append(USER_LEVELS_DIR + "/" + file)
	paths.sort()
	return paths


static func _number(path: String) -> int:
	var stem := path.get_file().get_basename()
	var digits := stem.trim_prefix("level_")
	return int(digits) if digits.is_valid_int() else 0