extends Control
# Level select: lists every level_*.json with its best time and placement
# (from local storage via LevelRecords), and launches the chosen race.

const LevelRecords = preload("res://scripts/core/level_records.gd")
const LevelData = preload("res://scripts/track/level_data.gd")
const GameSettings = preload("res://scripts/core/game_settings.gd")
const Hud = preload("res://scripts/race/hud.gd")

const KEY_COLOR := Color(0.0, 1.0, 0.9)
const TEXT_COLOR := Color(0.75, 0.8, 0.95)
const RECORD_COLOR := Color(1.0, 0.3, 0.85)


func _ready() -> void:
	GameSettings.ensure_input_actions()
	_build_list()
	%CreateButton.pressed.connect(_on_create_pressed)
	if %LIST.get_child_count() > 0:
		%LIST.get_child(0).grab_focus()


func _notification(what: int) -> void:
	# Android back button returns to the start screen
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")


func _build_list() -> void:
	var list := %LIST
	for path in LevelRecords.level_paths():
		_add_level_button(list, path)
	# User-made levels live in their own folder, shown in a separate section
	var user_paths := LevelRecords.user_level_paths()
	if not user_paths.is_empty():
		var separator := Label.new()
		separator.text = "YOUR LEVELS"
		separator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		separator.add_theme_font_size_override("font_size", 18)
		separator.add_theme_color_override("font_color", KEY_COLOR)
		list.add_child(separator)
		for path in user_paths:
			_add_level_button(list, path)


func _add_level_button(list: VBoxContainer, path: String) -> void:
	var level: Dictionary = LevelData.load_level(path)
	var button := Button.new()
	button.custom_minimum_size = Vector2(560, 72)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 22)
	var record := LevelRecords.get_record(path)
	var record_text := "No record yet"
	if record.has("best_time"):
		record_text = "Best: %s  ·  %s place" % [
			Hud.format_time(float(record["best_time"])),
			_ordinal(int(record["best_place"])),
		]
	button.text = "%s\n%s" % [String(level["name"]).to_upper(), record_text]
	var description := String(level.get("description", ""))
	if description != "":
		button.tooltip_text = description
	button.pressed.connect(_on_level_pressed.bind(path))
	list.add_child(button)


const ORDINALS := ["TH", "ST", "ND", "RD"]  # index 0 unused, 1 = 1st ...


func _ordinal(n: int) -> String:
	return "%d%s" % [n, ORDINALS[n] if n >= 1 and n <= 3 else "TH"]


func _on_level_pressed(path: String) -> void:
	# The generic race scene reads the chosen level from GameSettings
	GameSettings.selected_level = path
	get_tree().change_scene_to_file("res://scenes/race.tscn")


func _on_create_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/level_creator.tscn")