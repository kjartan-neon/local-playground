extends SceneTree
# Screenshot tool: renders the start screen and level 1, saving timestamped
# PNGs into res://screenshots/. Run with:
#   DISPLAY=:0 godot --path . --script res://tools/screenshot_tool.gd

const WAIT_FRAMES_MENU := 60
const WAIT_FRAMES_LEVEL := 200

var phase := 0
var frames := 0
var scene: Node = null


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute("res://screenshots")


func _process(_delta: float) -> bool:
	frames += 1
	match phase:
		0:
			if scene == null:
				scene = load("res://scenes/start_screen.tscn").instantiate()
				root.add_child(scene)
			elif frames >= WAIT_FRAMES_MENU:
				_capture("start_screen")
				root.remove_child(scene)
				scene.queue_free()
				scene = null
				phase = 1
				frames = 0
		1:
			if scene == null:
				scene = load("res://scenes/level_1.tscn").instantiate()
				root.add_child(scene)
			elif frames >= WAIT_FRAMES_LEVEL:
				_capture("level_1")
				quit()
	return false


func _capture(name: String) -> void:
	var dt := Time.get_datetime_dict_from_system()
	var ts := "%04d-%02d-%02d_%02d-%02d-%02d" % [
		dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second
	]
	var path := "res://screenshots/%s_%s.png" % [name, ts]
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("Saved: ", path)