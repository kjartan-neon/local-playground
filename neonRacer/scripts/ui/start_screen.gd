extends Control
# Start screen: title + Start button (from the scene), plus a controls hint,
# a mobile-mode toggle and the player car slowly rotating in the right corner.

const CarBuilder = preload("res://scripts/cars/car_builder.gd")
const CarShapes = preload("res://scripts/cars/car_shapes.gd")
const GameSettings = preload("res://scripts/core/game_settings.gd")
const Neon = preload("res://scripts/core/neon.gd")

const KEY_COLOR := Color(0.0, 1.0, 0.9)
const TEXT_COLOR := Color(0.75, 0.8, 0.95)

var _hint_grid: GridContainer
var _hint_title: Label
var _showcase_car: Node3D
var _time := 0.0


func _ready() -> void:
	GameSettings.ensure_input_actions()
	%StartButton.pressed.connect(_on_start_pressed)
	%StartButton.grab_focus()  # ENTER / SPACE starts the race too
	# Lift the title column a bit so it clears the hint and the car below
	$CenterContainer.offset_bottom = -120.0
	_add_mobile_toggle()
	_add_controls_hint()
	_add_car_showcase()
	_update_hint()


func _notification(what: int) -> void:
	# Android back button on the start screen quits the app
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _process(delta: float) -> void:
	_time += delta
	if _showcase_car:
		_showcase_car.rotation.y += delta * 0.6
		_showcase_car.position.y = sin(_time * 2.0) * 0.08


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


# ---------- mobile mode toggle ----------

func _add_mobile_toggle() -> void:
	var toggle := CheckButton.new()
	toggle.text = "Mobile mode (touch controls)"
	toggle.button_pressed = GameSettings.mobile_mode
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toggle.focus_mode = Control.FOCUS_NONE  # keep keyboard focus on Start
	toggle.add_theme_font_size_override("font_size", 20)
	toggle.add_theme_color_override("font_color", TEXT_COLOR)
	toggle.toggled.connect(_on_mobile_toggled)
	$CenterContainer/VBox.add_child(toggle)


func _on_mobile_toggled(on: bool) -> void:
	GameSettings.mobile_mode = on
	_update_hint()


# ---------- controls hint (bottom left) ----------

func _add_controls_hint() -> void:
	var box := VBoxContainer.new()
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 48.0
	box.offset_bottom = -36.0
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_hint_title = Label.new()
	_hint_title.add_theme_font_size_override("font_size", 22)
	_hint_title.add_theme_color_override("font_color", Color(1.0, 0.3, 0.85))
	box.add_child(_hint_title)

	_hint_grid = GridContainer.new()
	_hint_grid.columns = 2
	_hint_grid.add_theme_constant_override("h_separation", 24)
	_hint_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(_hint_grid)


func _update_hint() -> void:
	var rows: Array
	if GameSettings.mobile_mode:
		_hint_title.text = "TOUCH CONTROLS"
		rows = [
			["◀ ━●━ ▶", "steer bar (slide left thumb; further = sharper)"],
			["GAS / BRAKE", "throttle and brake (right thumb)"],
			["DRIFT + steer", "drift, let go to boost"],
			["NITRO", "burn a nitro charge (grab the gold stars)"],
			["II", "back to the menu"],
		]
	else:
		_hint_title.text = "KEYBOARD CONTROLS"
		rows = [
			["W / ↑", "throttle"],
			["S / ↓", "brake"],
			["A D / ← →", "steer"],
			["SPACE + steer", "drift, release to boost"],
			["E", "nitro (grab the gold stars)"],
			["ESC", "back to the menu"],
		]
	for child in _hint_grid.get_children():
		child.queue_free()
	for row in rows:
		_hint_grid.add_child(_hint_label(row[0], KEY_COLOR))
		_hint_grid.add_child(_hint_label(row[1], TEXT_COLOR))


func _hint_label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", color)
	return l


# ---------- rotating player car (bottom right) ----------

func _add_car_showcase() -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.anchor_left = 1.0
	container.anchor_top = 1.0
	container.anchor_right = 1.0
	container.anchor_bottom = 1.0
	container.offset_left = -470.0
	container.offset_top = -350.0
	container.offset_right = -10.0
	container.offset_bottom = -10.0
	container.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	container.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(container)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	container.add_child(vp)

	var env := Environment.new()
	# Opaque background that renders as the start screen's colour (a transparent
	# viewport would lose the bloom/glow on the neon lines). The value is tuned
	# by eye/pixel sampling: the 3D pipeline brightens it, so it is darker than
	# $Background.color itself.
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0171, 0.0083, 0.0314)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.25, 0.5)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.position = Vector3(7.2, 1.7, 7.6)
	cam.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)

	# A soft key light so the black glossy paint picks up some reflections
	var key := DirectionalLight3D.new()
	key.light_energy = 0.6
	key.light_color = Color(0.7, 0.75, 1.0)
	vp.add_child(key)
	key.rotation_degrees = Vector3(-35.0, 40.0, 0.0)

	var purple := Neon.mat(Color(0.6, 0.1, 1.0), 2.5)
	var blue := Neon.mat(Color(0.1, 0.3, 1.0), 2.5)
	_showcase_car = CarBuilder.make_car(CarShapes.HATCH, purple, blue, purple,
			Color(1.0, 0.05, 0.1), Color(0.0, 0.9, 1.0))
	_showcase_car.rotation.y = -2.3  # start on a front 3/4 view
	vp.add_child(_showcase_car)

	# Neon turntable ring under the car
	var lines := {}
	var ring := PackedVector3Array()
	for i in range(65):
		var a := TAU * float(i) / 64.0
		ring.append(Vector3(cos(a) * 3.1, -0.95, sin(a) * 3.1))
	Neon.poly(lines, Neon.mat(Color(1.0, 0.1, 0.8), 3.0), ring, 0.06)
	var stand := Node3D.new()
	vp.add_child(stand)
	Neon.commit(stand, lines)
