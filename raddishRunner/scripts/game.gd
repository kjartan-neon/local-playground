extends Node
## Radish Runner — main controller.
## Handles menu, HUD, level flow, score and lives.

enum State { MENU, PLAYING, LEVEL_CLEAR, GAME_OVER, WIN }

const LEVEL_NAMES := ["Sunny Sprout Meadow", "Wiggly Windy Ridge"]
const VEGGIES_PER_LEVEL := [6, 8]

var state: State = State.MENU
var level_index := 0
var score := 0
var level_start_score := 0
var lives := 3
var veggies_collected := 0
var veggies_total := 0

var world: Node3D
var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var overlay: CanvasLayer

var score_label: Label
var veggie_label: Label
var lives_label: Label
var level_label: Label
var hint_label: Label

var overlay_title: Label
var overlay_text: Label
var overlay_buttons: HBoxContainer

var _autoplay := false
var _autoplay_started_flag := false
var _autoplay_time := 0.0
var _autoplay_report := 0.0
var _autoplay_attempts := 0
var _autoplay_last_pos := Vector3.ZERO
var _autoplay_stuck_check := 0.0
var _autoplay_stuck := false
var _shake := 0.0  # camera shake strength, decays in _process


func _ready() -> void:
	add_to_group("game")
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_autoplay = OS.get_cmdline_user_args().has("--autoplay")
	_setup_input()
	_build_hud()
	_build_overlay()
	hud.visible = false
	show_menu()


func _setup_input() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_SPACE])
	_add_action("pause", [KEY_ESCAPE])


func _add_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state == State.PLAYING:
		_toggle_pause()


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	overlay.visible = get_tree().paused
	if get_tree().paused:
		_set_overlay_panel("Paused", "Press Esc or tap Resume to keep hopping!",
			["Resume"], [_toggle_pause])


func _process(delta: float) -> void:
	if state == State.MENU:
		_spin_preview(delta)
	if _autoplay and not _autoplay_started_flag:
		_autoplay_started_flag = true
		_after(0.5, _run_autoplay)
	if state == State.PLAYING and is_instance_valid(player) and camera:
		# Offset is fixed, so the camera angle never changes — just glide the position.
		var desired := player.global_position + Vector3(0, 6.5, 9.5)
		camera.global_position = camera.global_position.lerp(desired, minf(1.0, 8.0 * delta))
		if _shake > 0.0:
			# Juicy camera shake after a hit — jitter around the follow point.
			_shake = maxf(_shake - delta, 0.0)
			camera.global_position += Vector3(
				randf() * 2.0 - 1.0, randf() * 2.0 - 1.0, 0.0) * _shake * 0.3
	if _autoplay and state == State.PLAYING:
		_autoplay_tick(delta)


func _after(seconds: float, callable: Callable) -> void:
	var t := Timer.new()
	t.wait_time = seconds
	t.one_shot = true
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(callable)
	add_child(t)
	t.start()


# ---------------------------------------------------------------- world setup

func _new_world() -> Node3D:
	var w := Node3D.new()
	w.name = "World"

	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.65, 1.0)
	sky_mat.sky_horizon_color = Color(0.78, 0.92, 1.0)
	sky_mat.ground_horizon_color = Color(0.65, 0.85, 0.6)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	w.add_child(sun)
	return w


func clear_world() -> void:
	if world:
		world.queue_free()
		world = null


func _make_camera(at: Vector3) -> Camera3D:
	camera = Camera3D.new()
	camera.current = true
	camera.far = 250.0
	camera.position = at
	world.add_child(camera)
	return camera


# ---------------------------------------------------------------- game flow

func show_menu() -> void:
	state = State.MENU
	get_tree().paused = false
	clear_world()
	score = 0
	lives = 3
	level_index = 0
	hud.visible = false

	world = _new_world()
	add_child(world)

	# Cute spinning preview: radish + rabbit on a little island.
	var island := Levels.make_platform(Vector3(0, -0.5, 0), Vector3(9, 1, 9), Color(0.45, 0.75, 0.35))
	world.add_child(island)
	var radish := Player.make_model()
	radish.name = "MenuRadish"
	radish.position = Vector3(-1.3, 0.7, 0)
	world.add_child(radish)
	var rabbit := Rabbit.make_model()
	rabbit.name = "MenuRabbit"
	rabbit.position = Vector3(1.5, 0.7, 0)
	world.add_child(rabbit)

	_make_camera(Vector3(0, 4.5, 9))
	camera.look_at(Vector3(0, 1, 0), Vector3.UP)

	overlay.visible = true
	_set_overlay_panel("Radish Runner",
		"Hop along, little radish! Rescue every veggie, then hop over to the bunny to say goodbye!\nMove: WASD or Arrow Keys    Jump: Space",
		["Start Game"], [start_game])


var _spin_time := 0.0


func _spin_preview(delta: float) -> void:
	_spin_time += delta
	for child in world.get_children():
		if child.name == "MenuRadish":
			child.rotation.y += delta * 1.2
			child.position.y = 0.7 + abs(sin(_spin_time * 2.5)) * 0.35
		elif child.name == "MenuRabbit":
			child.rotation.y -= delta * 0.9
			child.position.y = 0.7 + abs(sin(_spin_time * 2.5 + 1.5)) * 0.25


func start_game() -> void:
	score = 0
	lives = 3
	level_index = 0
	_start_level()


func _start_level() -> void:
	state = State.PLAYING
	get_tree().paused = false
	clear_world()
	level_start_score = score
	veggies_collected = 0
	overlay.visible = false

	world = _new_world()
	add_child(world)

	var data: Dictionary = Levels.build(level_index, world, self)
	veggies_total = data["veggies"]
	player = data["player"]
	player.global_position = data["start"]
	_make_camera(Vector3.ZERO)
	camera.global_position = player.global_position + Vector3(0, 6.5, 9.5)
	camera.look_at(player.global_position, Vector3.UP)
	player.camera = camera

	hud.visible = true
	_update_hud()
	_show_hint()


func _on_veggie_collected(points: int) -> void:
	score += points
	veggies_collected += 1
	_update_hud()
	if _autoplay:
		print("[AUTOPLAY] veggie %d/%d collected — score=%d" % [veggies_collected, veggies_total, score])
	if veggies_collected >= veggies_total and state == State.PLAYING:
		_all_veggies_saved()


func _all_veggies_saved() -> void:
	## Every veggie is safe — but the level isn't over until the radish says
	## goodbye to the bunny. Point the player toward the goal. The hint stays
	## on screen until the level ends so nobody loses sight of the goal.
	hint_label.text = "All veggies rescued! Now hop over to the bunny to say goodbye!"
	hint_label.modulate.a = 1.0


func bunny_reached() -> void:
	## The player walked up to the bunny after rescuing every veggie.
	if state != State.PLAYING:
		return
	state = State.LEVEL_CLEAR
	get_tree().paused = true
	score += lives * 100  # bonus for healthy hopping
	_update_hud()
	Sfx.clear()
	var final := level_index + 1 >= VEGGIES_PER_LEVEL.size()
	if _autoplay:
		print("[AUTOPLAY] bunny reached — level %d cleared! score=%d lives=%d" % [
			level_index + 1, score, lives])
		if final:
			_after(0.8, show_win)
		else:
			_after(0.8, _next_level)
		return
	if final:
		show_win()
	else:
		_set_overlay_panel("Thank you for helping me!",
			"The bunny wiggles with joy — every veggie is back home! Healthy-hopper bonus +%d",
			["Continue"], [_next_level])


func _next_level() -> void:
	level_index += 1
	_start_level()


func show_win() -> void:
	state = State.WIN
	get_tree().paused = true
	Sfx.win()
	if _autoplay:
		print("[AUTOPLAY] WIN! final score=%d retries=%d — DONE" % [score, _autoplay_attempts])
		_after(1.0, func(): get_tree().quit(0))
		return
	_set_overlay_panel("You did it!",
		"The bunny hops in circles: 'Thank you for saving all my friends!' Final score: %d" % score,
		["Play Again"], [start_game],
		["Main Menu"], [show_menu])


func player_hit() -> void:
	if state != State.PLAYING:
		return
	lives -= 1
	_shake = 0.35  # camera shake kick
	if _autoplay:
		print("[AUTOPLAY] ouch! lives=%d pos=%s" % [lives,
			player.global_position if is_instance_valid(player) else "?"])
	_update_hud()
	if lives <= 0:
		state = State.GAME_OVER
		get_tree().paused = true
		Sfx.game_over()
		if _autoplay:
			if _autoplay_attempts < 8:
				_autoplay_attempts += 1
				print("[AUTOPLAY] game over — retrying level %d (attempt %d)" % [
					level_index + 1, _autoplay_attempts + 1])
				_after(0.8, _retry_level)
			else:
				print("[AUTOPLAY] FAIL — too many game overs — DONE")
				get_tree().quit(1)
			return
		_set_overlay_panel("Oh no!",
			"You tumbled off the path... The veggies still need you!",
			["Try Again"], [_retry_level],
			["Main Menu"], [show_menu])


func _retry_level() -> void:
	score = level_start_score
	lives = 3
	_start_level()


# ---------------------------------------------------------------- HUD & overlay

func _make_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.2))
	l.add_theme_constant_override("outline_size", 8)
	l.process_mode = Node.PROCESS_MODE_ALWAYS
	return l


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 30)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	hud.add_child(margin)
	margin.add_child(top)

	score_label = _make_label("Score: 0", 28, Color.WHITE)
	top.add_child(score_label)
	veggie_label = _make_label("Veggies: 0/0", 28, Color(1.0, 0.85, 0.3))
	top.add_child(veggie_label)
	lives_label = _make_label("Lives: ●●●", 28, Color(1.0, 0.45, 0.5))
	top.add_child(lives_label)

	level_label = _make_label("", 22, Color(0.9, 0.95, 1.0))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(level_label)

	hint_label = _make_label("Move: WASD / Arrows    Jump: Space", 22, Color(1, 1, 1))
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.offset_top = -60
	hint_label.offset_bottom = -20
	hud.add_child(hint_label)


func _update_hud() -> void:
	score_label.text = "Score: %d" % score
	veggie_label.text = "Veggies: %d/%d" % [veggies_collected, veggies_total]
	lives_label.text = "Lives: " + "●".repeat(maxi(lives, 0))
	if level_index < LEVEL_NAMES.size():
		level_label.text = "Level %d — %s" % [level_index + 1, LEVEL_NAMES[level_index]]


func _show_hint() -> void:
	hint_label.text = "Move: WASD / Arrows    Jump: Space"
	hint_label.visible = true
	hint_label.modulate.a = 1.0
	_after(6.0, func():
		var tw := create_tween()
		tw.tween_property(hint_label, "modulate:a", 0.0, 1.5))


func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 20
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.1, 0.2, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 18)
	center.add_child(panel)

	overlay_title = _make_label("", 64, Color(1.0, 0.95, 0.55))
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(overlay_title)

	overlay_text = _make_label("", 24, Color.WHITE)
	overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_text.custom_minimum_size = Vector2(760, 0)
	panel.add_child(overlay_text)

	overlay_buttons = HBoxContainer.new()
	overlay_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_buttons.add_theme_constant_override("separation", 20)
	panel.add_child(overlay_buttons)


func _set_overlay_panel(title: String, text: String, buttons: Array, callbacks: Array,
		button2_texts: Array = [], button2_callbacks: Array = []) -> void:
	for c in overlay_buttons.get_children():
		c.queue_free()
	overlay_title.text = title
	overlay_text.text = text
	for i in buttons.size():
		overlay_buttons.add_child(_make_button(buttons[i], callbacks[i]))
	for i in button2_texts.size():
		overlay_buttons.add_child(_make_button(button2_texts[i], button2_callbacks[i]))


func _make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 26)
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.pressed.connect(callback)
	return b


# ---------------------------------------------------------------- autoplay test hook

func _run_autoplay() -> void:
	print("[AUTOPLAY] starting the run")
	start_game()


func _autoplay_tick(delta: float) -> void:
	_autoplay_time += delta
	if _autoplay_time > 180.0:
		print("[AUTOPLAY] TIMEOUT after %.0fs — FAIL — DONE" % _autoplay_time)
		get_tree().quit(1)
		return

	_autoplay_report += delta
	if _autoplay_report >= 1.0:
		_autoplay_report = 0.0
		if is_instance_valid(player):
			print("[AUTOPLAY] t=%5.1f lvl=%d score=%4d lives=%d veggies=%d/%d pos=(%6.1f,%5.1f,%6.1f)" % [
				_autoplay_time, level_index + 1, score, lives, veggies_collected, veggies_total,
				player.global_position.x, player.global_position.y, player.global_position.z])

	if not is_instance_valid(player):
		return

	# Head for the nearest uncollected veggie.
	var target: Node3D = null
	var best := 1e18
	for v in get_tree().get_nodes_in_group("veggie"):
		if v.collected or not is_instance_valid(v):
			continue
		var d: float = v.global_position.distance_squared_to(player.global_position)
		if d < best:
			best = d
			target = v
	if target == null:
		# All veggies rescued — head for the bunny to finish the level.
		target = get_tree().get_first_node_in_group("bunny")
		if target == null or not is_instance_valid(target):
			return  # The level flow handles the rest.

	var to_target := target.global_position - player.global_position
	var horiz := Vector2(to_target.x, to_target.z)
	var dir := Vector3.ZERO
	if horiz.length() > 0.05:
		dir = Vector3(horiz.x, 0, horiz.y).normalized()

	# Air brake: don't overshoot the target while falling.
	if not player.is_on_floor() and player.velocity.y < 0.0 and horiz.length() < 2.5:
		dir = Vector3.ZERO

	# Stuck check every 0.5s.
	_autoplay_stuck_check += delta
	if _autoplay_stuck_check >= 0.5:
		var disp := Vector2(player.global_position.x - _autoplay_last_pos.x,
			player.global_position.z - _autoplay_last_pos.z).length()
		_autoplay_stuck = horiz.length() > 1.0 and disp < 0.3
		_autoplay_last_pos = player.global_position
		_autoplay_stuck_check = 0.0

	# Jump decisions.
	var jump := false
	if player.is_on_floor():
		var feet_y := player.global_position.y
		var near := _probe_ground(dir, 1.2)
		var mid := _probe_ground(dir, 3.2)
		var far := _probe_ground(dir, 4.6)
		if _autoplay_stuck:
			jump = true
			dir = dir.rotated(Vector3.UP, 1.0)  # wiggle free
		elif near < -1e8 and (mid > -1e8 or far > -1e8):
			jump = true  # cliff ahead, ground within hop range — hop across!
		elif near > feet_y + 0.35 and horiz.length() < 4.5:
			jump = true  # step-up ahead — hop onto it instead of face-planting.
		elif to_target.y > feet_y + 0.6 and horiz.length() < 3.0:
			jump = true  # veggie sits higher — hop up.

	player.set_debug_input(dir, jump)


func _probe_ground(dir: Vector3, dist: float) -> float:
	## Returns the y of the ground under a point `dist` metres ahead of the
	## player, or a very negative number when there is none (a true gap).
	if dir == Vector3.ZERO:
		return player.global_position.y
	var from := player.global_position + Vector3(0, 2.0, 0) + dir * dist
	var to := from + Vector3(0, -16.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return -1e9
	var p: Vector3 = hit["position"]
	return p.y