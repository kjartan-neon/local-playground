extends SceneTree
# Screenshot tool: renders the start screen, the level select screen and a race
# level, saving timestamped PNGs into res://screenshots/.
# Run with:  DISPLAY=:0 godot --path . --script res://tools/screenshot_tool.gd

const GameSettings = preload("res://scripts/core/game_settings.gd")

const WAIT_FRAMES_MENU := 60
const WAIT_FRAMES_SELECT := 40
const WAIT_FRAMES_LEVEL := 200

# Which level the race phase drives (picked on the level select screen).
const SCREENSHOT_LEVEL := "res://levels/level_10.json"

# Optional env overrides: SHOT_LEVEL=path to another level, SHOT_S=distance
# along the track to park the player at (so shots can aim at a new prop).
var shot_level := SCREENSHOT_LEVEL
var shot_s := -1.0
var shot_frames := WAIT_FRAMES_LEVEL

var phase := 0
var frames := 0
var scene: Node = null


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var l := OS.get_environment("SHOT_LEVEL")
	if l != "":
		shot_level = l
	var s := OS.get_environment("SHOT_S")
	if s != "":
		shot_s = float(s)
	var f := OS.get_environment("SHOT_FRAMES")
	if f != "":
		shot_frames = int(f)


func _process(_delta: float) -> bool:
	frames += 1
	match phase:
		0:  # intro / start screen
			if scene == null:
				scene = load("res://scenes/start_screen.tscn").instantiate()
				root.add_child(scene)
			elif frames >= WAIT_FRAMES_MENU:
				_capture("start_screen")
				_advance()
		1:  # level select screen
			if scene == null:
				scene = load("res://scenes/level_select.tscn").instantiate()
				root.add_child(scene)
			elif frames >= WAIT_FRAMES_SELECT:
				_capture("level_select")
				_advance()
		2:  # a race level
			if scene == null:
				# Drive the generic race scene at the chosen level.
				GameSettings.selected_level = shot_level
				scene = load("res://scenes/race.tscn").instantiate()
				root.add_child(scene)
			elif frames == 2 and shot_s >= 0.0:
				# Park the player at the requested distance so the shot aims
				# at a specific stretch of track.
				scene.player.s = shot_s
				scene.player.place(0.0)
				scene.camera.follow(scene.player, scene.track, 1.0)
			elif frames >= shot_frames:
				_capture("level_10" if shot_s < 0.0 else "level_10_s%d" % int(shot_s))
				quit()
	return false


func _advance() -> void:
	root.remove_child(scene)
	scene.queue_free()
	scene = null
	phase += 1
	frames = 0


func _capture(name: String) -> void:
	var dt := Time.get_datetime_dict_from_system()
	var ts := "%04d-%02d-%02d_%02d-%02d-%02d" % [
		dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second
	]
	var path := "res://screenshots/%s_%s.png" % [name, ts]
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("Saved: ", path)