extends Node
## Screenshot harness: boots the game, jumps to a level, renders a few frames
## and saves a PNG so lighting/layout can be checked by eye.
## Run with:  godot --path . res://shot.tscn -- <level_index>
## (level_index is 0-based; default 2 = "level 3")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var level := 2
	if args.size() > 0:
		level = maxi(0, int(args[0]))

	var game = load("res://main.tscn").instantiate()
	add_child(game)
	# Let the game's _ready() run (menu setup, input, HUD).
	await get_tree().process_frame
	await get_tree().process_frame

	game.level_index = level
	game._start_level()

	# Give the renderer and camera a moment to settle.
	for i in 40:
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	var path := "res://shot_level_%d.png" % (level + 1)
	img.save_png(path)
	print("SAVED %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	get_tree().quit()