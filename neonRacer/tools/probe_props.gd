extends SceneTree
# Probe tool: builds a level's world offscreen and prints where CityBuilder
# placed each detail type, so screenshots (SHOT_S) can aim at a new prop.
# Run with:  godot --path . --script res://tools/probe_props.gd
# Env: PROBE_LEVEL=path to a level json (default level_10).

const LevelData = preload("res://scripts/track/level_data.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")
const CityBuilder = preload("res://scripts/world/city_builder.gd")

var level_path := "res://levels/level_10.json"


func _initialize() -> void:
	var l := OS.get_environment("PROBE_LEVEL")
	if l != "":
		level_path = l


func _process(_delta: float) -> bool:
	var level: Dictionary = LevelData.load_level(level_path)
	var pieces: Array = level["pieces"].duplicate()
	pieces.append({"piece": "straight", "length": level["runoff"]})
	var track := TrackPath.new()
	track.build(pieces)
	var parent := Node3D.new()
	root.add_child(parent)
	CityBuilder.build(parent, track, _level_seed(level))
	print("LEVEL ", level["name"], "  length=", track.length)
	var types := CityBuilder.placements.keys()
	types.sort()
	for t in types:
		var spots: Array = CityBuilder.placements[t]
		var ss := PackedStringArray()
		for d in spots:
			ss.append("%d" % int(d["s"]))
		print("%s (%d): %s" % [t, spots.size(), ", ".join(ss)])
	quit()
	return true


func _level_seed(level: Dictionary) -> int:
	if level.has("seed"):
		return int(level["seed"])
	var h := 2166136261
	for b in String(level["name"]).to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h