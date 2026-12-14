extends Node
## Radish Runner — main controller.
## Handles menu, HUD, level flow, score and lives.

enum State { MENU, PLAYING, LEVEL_CLEAR, GAME_OVER, WIN }

const LEVEL_NAMES := [
	"Sunny Sprout Meadow", "Wiggly Windy Ridge", "Sandy Splash Bay",
	"Coral Crab Cove", "Mossy Stone Steps", "Sunset Sandbar",
	"Frothy Foam Flats", "Starry Sky Spiral", "Wobbly Wave Walk", "Carrot Cloud Top",
]
const LEVEL_COUNT := 10
const MAX_LIVES := 9

var state: State = State.MENU
var level_index := 0
var score := 0
var level_start_score := 0
var lives := 3
var veggies_collected := 0
var veggies_total := 0

# Golden coins: small score bonuses scattered on the islands. They ride the
# active veggie combo when one is running, and every 10th coin pays a bonus.
var coin_count := 0

# Shield bubble: when up, it absorbs one crab pinch — no life lost, and the
# pinched crab dozes off for a moment.
var shield := false

# Veggie magnet: while this timer runs, nearby veggies drift over to the
# radish — rescue without the precise hop.
var magnet_timer := 0.0
const MAGNET_TIME := 8.0
const MAGNET_RADIUS := 7.0

# Speed boost: winged sneakers make the radish zoom (and hop a little
# higher) for a few seconds — big islands cross in no time.
var speed_timer := 0.0
const SPEED_TIME := 7.0

# Combo clock: a golden pocket watch. While it runs, the veggie combo stops
# ticking down — chain longer without hurrying.
var combo_clock := 0.0
const COMBO_CLOCK_TIME := 6.0

# Combo: veggies grabbed in quick succession multiply their points, up to ×4.
# Getting pinched by a crab breaks the chain — danger has a cost beyond lives.
const COMBO_WINDOW := 5.0
const COMBO_MAX := 4
var combo := 0
var combo_timer := 0.0

var world: Node3D
var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var overlay: CanvasLayer
var touch_layer: CanvasLayer
var ocean: MeshInstance3D
var deep_ocean: MeshInstance3D
var _wave_t := 0.0

var score_label: Label
var veggie_label: Label
var coin_label: Label
var lives_label: Label
var guide_arrow: Label  # HUD arrow pointing at the nearest veggie
var power_label: Label  # live readout of active power-ups
var level_label: Label
var hint_label: Label
var combo_label: Label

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
	_build_touch_controls()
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
	if event is InputEventScreenTouch and touch_layer and not touch_layer.visible:
		# First tap on a device without a reported touchscreen — show controls
		# anyway, they're the only way to play there.
		touch_layer.visible = state == State.PLAYING


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	overlay.visible = get_tree().paused
	touch_layer.visible = not get_tree().paused and DisplayServer.is_touchscreen_available()
	if get_tree().paused:
		_set_overlay_panel("Paused", "Press Esc or tap Resume to keep hopping!",
			["Resume"], [_toggle_pause])


func _process(delta: float) -> void:
	if state == State.MENU:
		_spin_preview(delta)
	# Gentle ocean swell — the whole sea bobs very slowly.
	_wave_t += delta
	if is_instance_valid(ocean):
		ocean.position.y = Player.WATER_Y + sin(_wave_t * 0.9) * 0.12
	if is_instance_valid(deep_ocean):
		deep_ocean.position.y = Player.WATER_Y - 1.5 + sin(_wave_t * 0.9 + 2.0) * 0.15
	if _autoplay and not _autoplay_started_flag:
		_autoplay_started_flag = true
		_after(0.5, _run_autoplay)
	if state == State.PLAYING and is_instance_valid(player) and camera:
		# Offset is fixed, so the camera angle never changes — just glide the position.
		var desired := player.global_position + _cam_offset()
		camera.global_position = camera.global_position.lerp(desired, minf(1.0, 8.0 * delta))
		if _shake > 0.0:
			# Juicy camera shake after a hit — jitter around the follow point.
			_shake = maxf(_shake - delta, 0.0)
			camera.global_position += Vector3(
				randf() * 2.0 - 1.0, randf() * 2.0 - 1.0, 0.0) * _shake * 0.3
	if _autoplay and state == State.PLAYING:
		_autoplay_tick(delta)
	# Combo chain cools down between veggies.
	if combo_clock > 0.0 and state == State.PLAYING:
		# The pocket watch is running — the combo doesn't tick down.
		combo_clock = maxf(combo_clock - delta, 0.0)
	elif combo_timer > 0.0 and state == State.PLAYING:
		combo_timer -= delta
		if combo_timer <= 0.0 and combo > 0:
			combo = 0
			_update_hud()
	# Veggie magnet hums down.
	if magnet_timer > 0.0 and state == State.PLAYING:
		magnet_timer = maxf(magnet_timer - delta, 0.0)
	# Winged sneakers fade out.
	if speed_timer > 0.0 and state == State.PLAYING:
		speed_timer = maxf(speed_timer - delta, 0.0)
	_update_guide_arrow()
	_update_power_label()


func _update_power_label() -> void:
	## Live readout of the power-ups currently running, with countdowns —
	## so nothing active is ever a mystery.
	if power_label == null or state != State.PLAYING:
		if power_label:
			power_label.text = ""
		return
	var parts: Array[String] = []
	if shield:
		parts.append("Shield up")
	if magnet_timer > 0.0:
		parts.append("Magnet %ds" % ceilf(magnet_timer))
	if speed_timer > 0.0:
		parts.append("Zoom %ds" % ceilf(speed_timer))
	if combo_clock > 0.0:
		parts.append("Combo %ds" % ceilf(combo_clock))
	power_label.text = "  ·  ".join(parts)


func _update_guide_arrow() -> void:
	## Point the HUD arrow at the nearest uncollected veggie. Hidden when
	## the radish is already right next to one (or between levels).
	if guide_arrow == null:
		return
	var target := _nearest_veggie()
	if state != State.PLAYING or target == null or player == null or camera == null:
		guide_arrow.visible = false
		return
	var dir: Vector3 = target.global_position - player.global_position
	var dist := dir.length()
	if dist < 2.5:
		guide_arrow.visible = false  # close enough to spot it ourselves
		return
	var rx := dir.dot(camera.global_basis.x)
	var up := dir.dot(-camera.global_basis.z)  # screen-up component
	guide_arrow.visible = true
	guide_arrow.rotation = atan2(-up, rx)
	guide_arrow.modulate.a = clampf(1.2 - dist / 60.0, 0.35, 1.0)


func _confetti_burst(at: Vector3) -> void:
	## A cheer of colorful paper bits shooting up and fluttering away.
	if world == null:
		return
	var host := Node3D.new()
	host.position = at
	world.add_child(host)
	for i in 36:
		var bit := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.03, 0.2)
		bit.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.from_hsv(randf(), 0.75, 1.0)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.6
		bit.material_override = mat
		bit.position = Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		host.add_child(bit)
		var up := Vector3(randf_range(-2.2, 2.2), randf_range(1.8, 3.4),
			randf_range(-2.2, 2.2))
		var tw := create_tween()
		tw.tween_property(bit, "position", bit.position + up, 0.5) \
			.set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(bit, "rotation:y", randf_range(-PI, PI), 0.5)
		var down := tw.chain()
		down.tween_property(bit, "position", bit.position + up + Vector3(0, -3.0, 0), 0.9) \
			.set_ease(Tween.EASE_IN)
		down.parallel().tween_property(bit, "scale", Vector3.ZERO, 0.9)
	var clean := create_tween()
	clean.tween_interval(2.0)
	clean.tween_callback(host.queue_free)


func _nearest_veggie() -> Node3D:
	## The closest uncollected veggie to the radish, or null if none remain.
	var best: Node3D = null
	var best_d := 1e18
	if player == null:
		return null
	for v in get_tree().get_nodes_in_group("veggie"):
		if v is Veggie and not (v as Veggie).collected:
			var d: float = (v as Node3D).global_position.distance_to(
				player.global_position)
			if d < best_d:
				best_d = d
				best = v
	return best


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
	# Deeper, more saturated sky — a pale near-white horizon was washing the
	# whole scene out.
	sky_mat.sky_top_color = Color(0.24, 0.48, 0.92)
	sky_mat.sky_horizon_color = Color(0.55, 0.75, 0.96)
	sky_mat.ground_horizon_color = Color(0.30, 0.50, 0.70)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Less ambient fill = more contrast and colour instead of a flat wash.
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	# Calmer key light — 1.2 was blowing out the colours.
	sun.light_energy = 0.8
	w.add_child(sun)

	# The big blue ocean far below the islands. Two layers with a slow bob
	# give a cheap but lively swell.
	ocean = _make_ocean_plane(Color(0.13, 0.38, 0.68), Player.WATER_Y, 700.0)
	w.add_child(ocean)
	deep_ocean = _make_ocean_plane(Color(0.05, 0.18, 0.42), Player.WATER_Y - 1.5, 700.0)
	w.add_child(deep_ocean)
	return w


func _make_ocean_plane(color: Color, y: float, size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	m.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	# Matte-ish water: a glossy ocean mirror-reflects the bright sky and reads
	# as pale cyan even with a dark albedo.
	mat.roughness = 0.6
	mat.metallic = 0.0
	m.material_override = mat
	m.position = Vector3(0, y, 0)
	return m


func clear_world() -> void:
	if world:
		world.queue_free()
		world = null
	ocean = null
	deep_ocean = null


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
	lives = MAX_LIVES
	level_index = 0
	hud.visible = false
	touch_layer.visible = false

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
		"Hop along, little radish! Rescue every veggie across 10 levels, then hop over to the bunny to say goodbye!\nChain veggies for combo bonuses — pinchy crabs break the chain, but shy crabs now scuttle away as you hop close.\nThe islands sparkle with golden coins, hearts, shield bubbles, bounce shrooms, veggie magnets, speed sneakers, combo clocks and lucky clovers — every one of them helps.\nMissed a hop? Tap jump again mid-air to double-hop, hold jump to flutter down, and follow the golden arrow to the nearest veggie.\nMove: WASD or Arrow Keys    Jump: Space (hold to glide)    On phones: drag to move, tap/hold JUMP",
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
	lives = MAX_LIVES
	level_index = 0
	coin_count = 0
	_start_level()


func _start_level() -> void:
	state = State.PLAYING
	get_tree().paused = false
	clear_world()
	level_start_score = score
	veggies_collected = 0
	combo = 0
	combo_timer = 0.0
	shield = false  # bubbles don't survive to the next level
	magnet_timer = 0.0
	speed_timer = 0.0
	combo_clock = 0.0
	overlay.visible = false

	world = _new_world()
	add_child(world)

	var data: Dictionary = Levels.build(level_index, world, self)
	veggies_total = data["veggies"]
	player = data["player"]
	player.global_position = data["start"]
	_make_camera(Vector3.ZERO)
	camera.global_position = player.global_position + _cam_offset()
	camera.look_at(player.global_position, Vector3.UP)
	player.camera = camera

	hud.visible = true
	touch_layer.visible = DisplayServer.is_touchscreen_available()
	_update_hud()
	_show_hint()


func _cam_offset() -> Vector3:
	## Camera follow offset. On portrait screens the view is narrow, so pull
	## the camera back a little to keep the path ahead in sight.
	var off := Vector3(0, 6.5, 9.5)
	var s := get_viewport().get_visible_rect().size
	if s.x < s.y:
		off *= 1.2
	return off


func _on_veggie_collected(points: int, pos: Vector3) -> void:
	## Veggies grabbed in quick succession build a combo: the 2nd within the
	## window pays ×2, the 3rd ×3, up to ×4. A floating popup shows the haul.
	if combo_timer > 0.0:
		combo = mini(combo + 1, COMBO_MAX)
	else:
		combo = 1
	combo_timer = COMBO_WINDOW
	var earned := points * combo
	score += earned
	veggies_collected += 1
	Sfx.collect(combo)
	var color := Color(1.0, 0.85, 0.3) if combo < 2 else Color(1.0, 0.6, 0.2)
	_popup("+%d" % earned if combo < 2 else "+%d  ×%d!" % [earned, combo],
		pos + Vector3(0, 1.6, 0), color)
	_update_hud()
	# Every 5th veggie rescued pays a heart back — steady rescue earns lives.
	if veggies_collected > 0 and veggies_collected % 5 == 0:
		if lives < MAX_LIVES:
			lives += 1
			_popup("+1 LIFE!", pos + Vector3(0, 2.6, 0), Color(1.0, 0.4, 0.5))
			Sfx.collect(3)
		else:
			score += 200
			_popup("+200", pos + Vector3(0, 2.6, 0), Color(1.0, 0.4, 0.5))
		_update_hud()
	if _autoplay:
		print("[AUTOPLAY] veggie %d/%d collected — score=%d combo=%d" % [
			veggies_collected, veggies_total, score, combo])
	if veggies_collected >= veggies_total and state == State.PLAYING:
		_all_veggies_saved()


func on_coin(pos: Vector3) -> void:
	## A golden coin: +25, or +25 × combo while a veggie combo is running —
	## coins reward exploring the islands between rescues. Every 10th coin
	## pays a +250 treasure bonus on top.
	coin_count += 1
	var earned := 25 * maxi(combo, 1)
	score += earned
	_popup("+%d" % earned, pos + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.25))
	if coin_count % 10 == 0:
		score += 250
		_popup("+250 TREASURE!", pos + Vector3(0, 2.4, 0), Color(1.0, 0.7, 0.1))
		Sfx.clear()
	_update_hud()


func on_clover(pos: Vector3) -> void:
	## A lucky four-leaf clover: fortune picks one surprise gift —
	## a life, treasure, a bubble, sneakers, or a veggie magnet.
	match randi_range(0, 4):
		0:
			if lives < MAX_LIVES:
				lives += 1
				_popup("Lucky! +1 LIFE", pos + Vector3(0, 1.6, 0),
					Color(1.0, 0.4, 0.5))
			else:
				score += 300
				_popup("Lucky! +300", pos + Vector3(0, 1.6, 0),
					Color(1.0, 0.4, 0.5))
		1:
			score += 400
			_popup("Lucky! +400", pos + Vector3(0, 1.6, 0), Color(1.0, 0.85, 0.25))
		2:
			on_shield(pos + Vector3(0, 0.6, 0))
		3:
			on_speed(pos + Vector3(0, 0.6, 0))
		_:
			on_magnet(pos + Vector3(0, 0.6, 0))
	_update_hud()


func on_clock(pos: Vector3) -> void:
	## The veggie combo stops ticking for a few seconds — chain freely.
	combo_clock = COMBO_CLOCK_TIME
	_popup("Combo clock!", pos + Vector3(0, 1.6, 0), Color(1.0, 0.8, 0.3))


func on_speed(pos: Vector3) -> void:
	## Winged sneakers: zoom and a springier hop for a few seconds.
	speed_timer = SPEED_TIME
	_popup("Speed boost!", pos + Vector3(0, 1.6, 0), Color(0.4, 0.7, 1.0))


func on_magnet(pos: Vector3) -> void:
	## nearby veggies float over to the radish for a few seconds.
	magnet_timer = MAGNET_TIME
	_popup("Veggie magnet!", pos + Vector3(0, 1.6, 0), Color(0.9, 0.3, 0.3))


func on_shield(pos: Vector3) -> void:
	## Wrap the radish in a protective bubble — the next crab pinch pops it
	## instead of costing a life.
	shield = true
	_popup("Shield bubble!", pos + Vector3(0, 1.6, 0), Color(0.6, 0.85, 1.0))


func on_heart(pos: Vector3) -> void:
	## A heart pickup: restores one life, or pays +200 points when already
	## at full health — never a wasted grab.
	if lives < MAX_LIVES:
		lives += 1
		_popup("+1 LIFE!", pos + Vector3(0, 1.6, 0), Color(1.0, 0.4, 0.5))
	else:
		score += 200
		_popup("+200", pos + Vector3(0, 1.6, 0), Color(1.0, 0.4, 0.5))
	_update_hud()


func _popup(text: String, at: Vector3, color: Color) -> void:
	## A floating 3D label that rises and fades — score feedback where the
	## veggie was, so combos read at a glance without touching the HUD.
	var l := Label3D.new()
	l.text = text
	l.font_size = 56
	l.modulate = color
	l.outline_size = 14
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.006
	world.add_child(l)
	l.global_position = at
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", at.y + 1.5, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(l.queue_free)


func _all_veggies_saved() -> void:
	## Every veggie is safe — but the level isn't over until the radish says
	## goodbye to the bunny. Point the player toward the goal. The hint stays
	## on screen until the level ends so nobody loses sight of the goal.
	hint_label.text = "All veggies rescued! Now hop over to the bunny to say goodbye!"
	hint_label.modulate.a = 1.0


func bunny_reached() -> void:
	## The player walked up to the bunny after rescuing every veggie.
	## Brief thank-you moment — then straight on to the next level.
	if state != State.PLAYING:
		return
	state = State.LEVEL_CLEAR
	get_tree().paused = true
	touch_layer.visible = false
	score += lives * 100  # bonus for healthy hopping
	# Mercy heart: clearing a level pays a life back — the journey gets
	# gentler the further you get (or treasure when already full).
	var mercy := ""
	if lives < MAX_LIVES:
		lives += 1
		mercy = "+1 LIFE"
	else:
		score += 500
		mercy = "+500"
	_update_hud()
	Sfx.clear()
	_confetti_burst(player.global_position + Vector3(0, 1.5, 0))
	var final := level_index + 1 >= LEVEL_COUNT
	if _autoplay:
		print("[AUTOPLAY] bunny reached — level %d cleared! score=%d lives=%d mercy=%s" % [
			level_index + 1, score, lives, mercy])
		_after(0.6, func():
			if final:
				show_win()
			else:
				_next_level())
		return
	if final:
		show_win()
	else:
		_set_overlay_panel("Thank you for helping me!",
			"The bunny wiggles with joy — every veggie is back home!\nHealthy-hopper bonus +%d and mercy %s. On to level %d!" % [lives * 100, mercy, level_index + 2],
			[], [])
		_after(1.6, _next_level)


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


func player_fell(fell_pos: Vector3) -> void:
	## The radish hit the ocean. Costs a life, but no restart: a little crane
	## scoops the radish up and drops them back on the nearest island.
	if state != State.PLAYING:
		return
	lives -= 1
	_shake = 0.25
	_update_hud()
	if _autoplay:
		print("[AUTOPLAY] splash! lives=%d — crane rescue at (%.1f, %.1f)" % [
			lives, fell_pos.x, fell_pos.z])
	Sfx.crane()
	var crane := Crane.new()
	crane.global_position = Vector3(fell_pos.x, Player.WATER_Y, fell_pos.z)
	world.add_child(crane)
	crane.rescue(player, _nearest_rescue_info(fell_pos))


func _nearest_rescue_info(from: Vector3) -> Dictionary:
	## Everything the crane needs to drop the radish back on the nearest
	## island: the spot above the platform top, a water spot floated to the
	## *side* of the platform (so the crane never passes through it), and the
	## jib reach from that side spot to the platform centre. Falls back to the
	## home island if anything goes wrong.
	var best: Node3D = null  # a still island (StaticBody3D) or a drifting one
	var best_d := 1e18
	for p in get_tree().get_nodes_in_group("platform"):
		var d := Vector2(p.global_position.x - from.x,
			p.global_position.z - from.z).length_squared()
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return {"respawn": player.home,
			"stand": Vector3(player.home.x + 5.0, Player.WATER_Y, player.home.z + 5.0),
			"jib": 5.0 * sqrt(2.0)}
	var size: Vector3 = best.get_meta("size", Vector3(5.0, 1.0, 5.0))
	var respawn: Vector3 = best.get_meta("respawn_point",
		best.global_position + Vector3(0, size.y / 2.0, 0))
	# Approach from the side the radish fell off — straight beside the platform.
	var dir := Vector2(from.x - best.global_position.x, from.z - best.global_position.z)
	if dir.length_squared() < 0.0001:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	# Distance from the platform centre to its edge along `dir`, plus a gap
	# so the pontoon and mast float clear of the island.
	var reach := size.x / 2.0 * absf(dir.x) + size.z / 2.0 * absf(dir.y) + 2.2
	var stand := Vector3(best.global_position.x + dir.x * reach,
		Player.WATER_Y, best.global_position.z + dir.y * reach)
	return {"respawn": respawn, "stand": stand, "jib": reach}


func finish_rescue() -> void:
	## Called by the crane once the radish is back on solid ground.
	if lives <= 0:
		state = State.GAME_OVER
		get_tree().paused = true
		touch_layer.visible = false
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
			"The ocean is hungry! Even nine lives run out sometimes... The veggies still need you!",
			["Try Again"], [_retry_level],
			["Main Menu"], [show_menu])
		return
	# Rescue shield: back on solid ground with a fresh bubble — the next
	# pinch pops it harmlessly. Coming back from a splash earns a little grace.
	shield = true
	if player != null:
		_popup("Rescue shield!", (player as Node3D).global_position + Vector3(0, 1.8, 0),
			Color(0.6, 0.85, 1.0))
	Sfx.collect(2)
	if _autoplay:
		print("[AUTOPLAY] rescued by crane — back on the island, lives=%d" % lives)


func player_hit() -> void:
	if state != State.PLAYING:
		return
	lives -= 1
	_shake = 0.35  # camera shake kick
	combo = 0  # a pinch breaks the veggie chain
	combo_timer = 0.0
	if _autoplay:
		print("[AUTOPLAY] ouch! lives=%d pos=%s" % [lives,
			player.global_position if is_instance_valid(player) else "?"])
	_update_hud()
	if lives <= 0:
		state = State.GAME_OVER
		get_tree().paused = true
		touch_layer.visible = false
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
	lives = MAX_LIVES
	coin_count = 0  # keep the coin counter consistent with the rewound score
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

	# Top bar: level name, lives, veggies and score — all along the top edge.
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = 8
	bar.offset_bottom = 72
	hud.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)

	level_label = _make_label("", 24, Color(0.9, 0.95, 1.0))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(level_label)

	lives_label = _make_label("Lives: ●●●●●●●●●", 26, Color(1.0, 0.45, 0.5))
	row.add_child(lives_label)

	veggie_label = _make_label("Veggies: 0/0", 26, Color(1.0, 0.85, 0.3))
	row.add_child(veggie_label)

	score_label = _make_label("Score: 0", 26, Color.WHITE)
	row.add_child(score_label)

	coin_label = _make_label("Coins: 0", 26, Color(1.0, 0.82, 0.25))
	row.add_child(coin_label)

	combo_label = _make_label("", 26, Color(1.0, 0.6, 0.2))
	row.add_child(combo_label)

	power_label = _make_label("", 22, Color(0.7, 0.95, 0.8))
	row.add_child(power_label)

	# Hint line just under the top bar.
	hint_label = _make_label("", 22, Color(1, 1, 1))
	hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.offset_top = 84
	hint_label.offset_bottom = 118
	hud.add_child(hint_label)

	# Veggie guide arrow: a golden ➜ pinned near the bottom that always points
	# at the nearest uncollected veggie — no more hunting for strays.
	guide_arrow = _make_label("➜", 56, Color(1.0, 0.85, 0.3))
	guide_arrow.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	guide_arrow.offset_left = -40
	guide_arrow.offset_right = 40
	guide_arrow.offset_top = -120
	guide_arrow.offset_bottom = -60
	guide_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	guide_arrow.visible = false
	hud.add_child(guide_arrow)


func _update_hud() -> void:
	score_label.text = "Score: %d" % score
	veggie_label.text = "Veggies: %d/%d" % [veggies_collected, veggies_total]
	coin_label.text = "Coins: %d" % coin_count
	lives_label.text = "Lives: " + "●".repeat(maxi(lives, 0))
	combo_label.text = "Combo ×%d!" % combo if combo >= 2 else ""
	if level_index < LEVEL_NAMES.size():
		level_label.text = "Level %d — %s" % [level_index + 1, LEVEL_NAMES[level_index]]


func _show_hint() -> void:
	if DisplayServer.is_touchscreen_available():
		hint_label.text = "Drag the left side to move — tap JUMP to hop"
	else:
		hint_label.text = "Move: WASD / Arrows    Jump: Space"
	hint_label.visible = true
	hint_label.modulate.a = 1.0
	_after(6.0, func():
		var tw := create_tween()
		tw.tween_property(hint_label, "modulate:a", 0.0, 1.5))


func _build_touch_controls() -> void:
	## Mobile controls: virtual joystick (bottom-left) + JUMP button
	## (bottom-right). Only shown on touch devices.
	touch_layer = TouchControls.new()
	add_child(touch_layer)
	touch_layer.visible = false


func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 20
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.1, 0.2, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # block touch controls while paused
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
	overlay.visible = true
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
	if _autoplay_time > 480.0:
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

	# Watch out for pinchy crabs: hop over any crab nearby (crabs are slow and
	# visible, so a human simply waits or hops — the radish does the same).
	var hazard_ahead := false
	if player.is_on_floor() and dir != Vector3.ZERO:
		for c in get_tree().get_nodes_in_group("hazard"):
			if not is_instance_valid(c):
				continue
			var to_c: Vector3 = c.global_position - player.global_position
			to_c.y = 0
			var dist := to_c.length()
			if dist < 3.2 and to_c.normalized().dot(dir) > -0.1:
				hazard_ahead = true
				break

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
		elif hazard_ahead:
			jump = true  # crab in the way — hop right over it.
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