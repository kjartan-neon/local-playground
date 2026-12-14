extends Control
# Level creator: a grid "map" of road pieces. Pick a piece from the palette,
# then click a square to place it (clicking an occupied square replaces it).
# The Erase tool removes a piece. Name + description are saved with the level,
# which is written to user://your_levels/ (separate from the built-in levels).

const RoadPieces = preload("res://scripts/track/road_pieces.gd")
const LevelData = preload("res://scripts/track/level_data.gd")
const LevelRecords = preload("res://scripts/core/level_records.gd")
const GameSettings = preload("res://scripts/core/game_settings.gd")

const KEY_COLOR := Color(0.0, 1.0, 0.9)
const ERROR_COLOR := Color(0.95, 0.25, 0.25)
const OK_COLOR := Color(0.24, 1.0, 0.43)
const EMPTY_COLOR := Color(0.10, 0.10, 0.18)

const GRID_COLS := 12
const GRID_ROWS := 6
const CELL_SIZE := 50.0

# Palette: tool name -> {label, color}. "erase" is a tool, not a road piece.
const TOOL_LABEL := {
	"straight": "Straight",
	"light_left": "Light L",
	"light_right": "Light R",
	"sharp_left": "Sharp L",
	"sharp_right": "Sharp R",
	"hill_up": "Hill Up",
	"hill_down": "Hill Down",
	"erase": "Erase",
}
const TOOL_COLOR := {
	"straight": Color(0.78, 0.84, 0.94),
	"light_left": Color(0.0, 0.9, 1.0),
	"light_right": Color(0.0, 0.9, 1.0),
	"sharp_left": Color(1.0, 0.18, 0.58),
	"sharp_right": Color(1.0, 0.18, 0.58),
	"hill_up": Color(0.24, 1.0, 0.43),
	"hill_down": Color(1.0, 0.7, 0.0),
	"erase": Color(0.95, 0.25, 0.25),
}
# Short glyph shown inside a filled grid square.
const CELL_CODE := {
	"straight": "S",
	"light_left": "LL",
	"light_right": "LR",
	"sharp_left": "SL",
	"sharp_right": "SR",
	"hill_up": "UP",
	"hill_down": "DN",
}

var grid: Array = []          # GRID_ROWS x GRID_COLS of piece names or ""
var cell_buttons: Array = []  # matching Button nodes
var palette_buttons := {}     # tool name -> Button
var selected_tool := "straight"

var name_edit: LineEdit
var desc_edit: TextEdit
var info_label: Label
var status_label: Label


func _ready() -> void:
	GameSettings.ensure_input_actions()
	_init_grid()
	_build_palette()
	_build_grid()
	_build_side()
	_build_bottom()
	_select_tool("straight")


func _notification(what: int) -> void:
	# Android back button returns to the level select
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		# Don't bail out while the user is typing a name/description
		if not name_edit.has_focus() and not desc_edit.has_focus():
			_go_back()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


# ---------------------------------------------------------------- grid model

func _init_grid() -> void:
	grid = []
	for _r in GRID_ROWS:
		var row: Array = []
		for _c in GRID_COLS:
			row.append("")
		grid.append(row)


func _build_grid() -> void:
	var holder := %GridBox
	var grid_container := GridContainer.new()
	grid_container.columns = GRID_COLS
	grid_container.add_theme_constant_override("h_separation", 4)
	grid_container.add_theme_constant_override("v_separation", 4)
	cell_buttons = []
	for r in GRID_ROWS:
		var btn_row: Array = []
		for c in GRID_COLS:
			var cell := Button.new()
			cell.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
			cell.focus_mode = Control.FOCUS_NONE
			cell.pressed.connect(_on_cell_pressed.bind(r, c))
			grid_container.add_child(cell)
			btn_row.append(cell)
		cell_buttons.append(btn_row)
	holder.add_child(grid_container)
	for r in GRID_ROWS:
		for c in GRID_COLS:
			_refresh_cell(r, c)


func _refresh_cell(r: int, c: int) -> void:
	var cell: Button = cell_buttons[r][c]
	var piece: String = grid[r][c]
	if piece == "":
		cell.text = ""
		cell.tooltip_text = ""
		cell.add_theme_stylebox_override("normal", _flat(EMPTY_COLOR))
		cell.add_theme_stylebox_override("hover", _flat(EMPTY_COLOR.lightened(0.12)))
		cell.add_theme_stylebox_override("pressed", _flat(EMPTY_COLOR.lightened(0.2)))
	else:
		cell.text = CELL_CODE[piece]
		cell.tooltip_text = RoadPieces.LABELS.get(piece, piece)
		var color: Color = TOOL_COLOR[piece]
		cell.add_theme_color_override("font_color", Color(0.04, 0.04, 0.08))
		cell.add_theme_font_size_override("font_size", 16)
		cell.add_theme_stylebox_override("normal", _flat(color))
		cell.add_theme_stylebox_override("hover", _flat(color.lightened(0.15)))
		cell.add_theme_stylebox_override("pressed", _flat(color.darkened(0.15)))


func _on_cell_pressed(r: int, c: int) -> void:
	if selected_tool == "erase":
		grid[r][c] = ""
	else:
		grid[r][c] = selected_tool  # placing on an occupied square replaces it
	_refresh_cell(r, c)
	_update_info()


# ---------------------------------------------------------------- palette

func _build_palette() -> void:
	var palette := %Palette
	for tool in ["straight", "light_left", "light_right", "sharp_left",
			"sharp_right", "hill_up", "hill_down", "erase"]:
		var button := Button.new()
		button.text = TOOL_LABEL[tool]
		button.custom_minimum_size = Vector2(108, 44)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 15)
		button.pressed.connect(_select_tool.bind(tool))
		palette_buttons[tool] = button
		palette.add_child(button)


func _select_tool(tool: String) -> void:
	selected_tool = tool
	for t in palette_buttons:
		var button: Button = palette_buttons[t]
		var color: Color = TOOL_COLOR[t]
		if t == tool:
			# Selected tool: filled with its color
			var filled := _flat(color)
			filled.set_border_width_all(3)
			filled.border_color = Color(1, 1, 1, 0.85)
			button.add_theme_stylebox_override("normal", filled)
			button.add_theme_color_override("font_color", Color(0.04, 0.04, 0.08))
		else:
			var outline := _flat(Color(0.08, 0.08, 0.14))
			outline.set_border_width_all(2)
			outline.border_color = color
			button.add_theme_stylebox_override("normal", outline)
			button.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------- side panel

func _build_side() -> void:
	var side := %Side
	side.add_child(_side_label("LEVEL NAME"))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "My awesome track"
	name_edit.custom_minimum_size = Vector2(300, 0)
	name_edit.max_length = 40
	side.add_child(name_edit)

	side.add_child(_side_label("DESCRIPTION"))
	desc_edit = TextEdit.new()
	desc_edit.placeholder_text = "Describe your level..."
	desc_edit.custom_minimum_size = Vector2(300, 90)
	side.add_child(desc_edit)

	side.add_child(_side_label("INFO"))
	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(300, 0)
	info_label.add_theme_color_override("font_color", Color(0.75, 0.8, 0.95))
	side.add_child(info_label)

	var hint := Label.new()
	hint.text = "Pick a piece, then click a square to place it.\nClick a filled square to replace it.\nErase removes a piece.\nSaved levels appear under 'Your Levels'."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(300, 0)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.75))
	side.add_child(hint)
	_update_info()


func _side_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", KEY_COLOR)
	return label


func _update_info() -> void:
	var pieces := _collect_pieces()
	var length := 0.0
	for entry in pieces:
		length += float(RoadPieces.PIECES[entry["piece"]]["length"])
	info_label.text = "%d pieces  ·  ~%d m of track" % [pieces.size(), int(length)]


func _collect_pieces() -> Array:
	# Row-major order; empty squares are skipped
	var pieces: Array = []
	for r in GRID_ROWS:
		for c in GRID_COLS:
			var piece: String = grid[r][c]
			if piece != "":
				pieces.append({"piece": piece})
	return pieces


# ---------------------------------------------------------------- bottom bar

func _build_bottom() -> void:
	var bottom := %Bottom
	bottom.add_child(_action_button("Playtest", _on_playtest_pressed))
	bottom.add_child(_action_button("Save", _on_save_pressed))
	bottom.add_child(_action_button("Clear all", _on_clear_pressed))
	bottom.add_child(_action_button("Back", _go_back))
	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 15)
	bottom.add_child(status_label)


func _action_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(130, 48)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	return button


func _on_clear_pressed() -> void:
	for r in GRID_ROWS:
		for c in GRID_COLS:
			grid[r][c] = ""
			_refresh_cell(r, c)
	_update_info()
	_set_status("", KEY_COLOR)


func _on_save_pressed() -> void:
	var level_name := name_edit.text.strip_edges()
	if level_name == "":
		_set_status("Give the level a name first.", ERROR_COLOR)
		return
	var pieces := _collect_pieces()
	if pieces.is_empty():
		_set_status("Place some road pieces on the grid.", ERROR_COLOR)
		return
	var level := {
		"name": level_name,
		"description": desc_edit.text.strip_edges(),
		"pieces": pieces,
	}
	LevelRecords.ensure_user_dir()
	var path := "%s/%s.json" % [LevelRecords.USER_LEVELS_DIR, _file_name(level_name)]
	var err := LevelData.save_level(path, level)
	if err != OK:
		_set_status("Save failed: %s" % error_string(err), ERROR_COLOR)
		return
	_set_status("Saved '%s' to your_levels!" % level_name, OK_COLOR)


func _on_playtest_pressed() -> void:
	var pieces := _collect_pieces()
	if pieces.is_empty():
		_set_status("Place some road pieces first.", ERROR_COLOR)
		return
	var level := {
		"name": name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Playtest",
		"description": desc_edit.text.strip_edges(),
		"pieces": pieces,
	}
	# Playtest runs from a scratch file so it never clutters your_levels
	var path := "user://playtest_level.json"
	LevelData.save_level(path, level)
	GameSettings.selected_level = path
	get_tree().change_scene_to_file("res://scenes/race.tscn")


func _file_name(level_name: String) -> String:
	var reg := RegEx.new()
	reg.compile("[^a-z0-9_-]+")
	var name := reg.sub(level_name.to_lower(), "_", true)
	name = name.trim_prefix("_").trim_suffix("_")
	return name if name != "" else "level"


func _set_status(text: String, color: Color) -> void:
	status_label.text = text
	status_label.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------- helpers

func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	return box