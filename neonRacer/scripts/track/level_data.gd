extends RefCounted
# Loads and saves level descriptions (JSON files in res://levels/). A level is
# plain data so a future track editor can read and write it directly.
#   const LevelData = preload("res://scripts/track/level_data.gd")
#   var level := LevelData.load_level("res://levels/level_1.json")
#
# Format (all fields except "pieces" are optional; see DEFAULTS):
#   name         shown on the HUD
#   pieces       list of road piece entries (see road_pieces.gd)
#   start_s      distance of the start line from the beginning of the road
#   runoff       extra straight after the finish line to slow down on
#   checkpoints  where the checkpoint gates are, as fractions of the race
#                distance (0 = start line, 1 = finish line)
#   player       {"s", "lane"} start position
#   rivals       [{"s", "lane", "speed", "color"}] racers going your way
#   traffic      [{"at", "lane", "speed"}] oncoming cars ("at" = race fraction)
#   nitro        [{"at", "lane"}] nitro star positions
#   lamp_spacing distance between overhead lamps (they alternate sides)
# Lanes are sideways offsets: -9 / -3 oncoming (left), 3 / 9 your way.

const DEFAULTS := {
	"name": "Untitled",
	"pieces": [{"piece": "straight", "length": 400}],
	"start_s": 40.0,
	"runoff": 90.0,
	"checkpoints": [0.25, 0.5, 0.75],
	"player": {"s": 18.0, "lane": 3.0},
	"rivals": [],
	"traffic": [],
	"nitro": [],
	"lamp_spacing": 110.0,
}


static func load_level(path: String) -> Dictionary:
	var level: Dictionary = DEFAULTS.duplicate(true)
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text) if text != "" else null
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Could not load level '%s', using a plain straight" % path)
		return level
	for key in data:
		level[key] = data[key]
	return level


static func save_level(path: String, level: Dictionary) -> Error:
	# For a future track editor (writes to user:// or res:// in the editor)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(level, "\t"))
	return OK


static func race_s(level: Dictionary, track_length: float, fraction: float) -> float:
	# Convert a race fraction (0 = start line, 1 = finish line) to a distance s
	var start: float = level["start_s"]
	var finish := finish_s(level, track_length)
	return lerpf(start, finish, fraction)


static func finish_s(level: Dictionary, track_length: float) -> float:
	return track_length - float(level["runoff"])
