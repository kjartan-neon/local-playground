class_name Player
extends CharacterBody3D
## The playable radish. Hops around, collects veggies — and if they splash
## into the ocean, a little crane comes to the rescue.

const SPEED := 7.0
const ACCEL := 12.0
const JUMP_VELOCITY := 10.0
const GRAVITY := 24.0
const FEATHER_FALL := 3.0  # max fall speed while gliding with jump held
const WATER_Y := -6.0  # ocean surface height (kept in sync with game.gd)
const JUMP_BUFFER := 0.18  # a tap a moment before landing still counts
const COYOTE_TIME := 0.12  # a hop is allowed shortly after rolling off a ledge
const AIR_JUMPS := 1  # one extra mid-air hop — mistakes become recoverable

var camera: Camera3D
var invincible_for := 0.0
var home := Vector3.ZERO
var rescued := false  # bobbing on the ocean, waiting for the crane
var grabbed := false  # riding the crane hook — no physics at all
var _debug_dir := Vector3.ZERO
var _debug_jump := false
var _touch_dir := Vector2.ZERO  # virtual joystick input
var _hop_squash := 0.0
var _jump_buffer := 0.0  # seconds a buffered jump press stays alive
var _coyote := 0.0  # seconds of "still allowed to hop" grace after leaving ground
var _air_jumps := AIR_JUMPS  # mid-air hops left (refilled on landing)
var _glide_held := false  # touch/jump button held mid-air — feather fall

var model: Node3D
var shield_bubble: MeshInstance3D  # visible bubble while game.shield is up


func _ready() -> void:
	add_to_group("player")
	model = make_model()
	add_child(model)

	# Protective bubble visual — hidden unless the game has a shield up.
	var bub_mat := StandardMaterial3D.new()
	bub_mat.albedo_color = Color(0.55, 0.85, 1.0, 0.35)
	bub_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bub_mat.roughness = 0.1
	bub_mat.emission_enabled = true
	bub_mat.emission = Color(0.4, 0.7, 1.0)
	bub_mat.emission_energy_multiplier = 0.7
	var bub_mesh := SphereMesh.new()
	bub_mesh.radius = 0.85
	bub_mesh.height = 1.7
	shield_bubble = MeshInstance3D.new()
	shield_bubble.mesh = bub_mesh
	shield_bubble.material_override = bub_mat
	shield_bubble.position = Vector3(0, 0.65, 0)
	shield_bubble.visible = false
	add_child(shield_bubble)

	# Forgiving hitbox.
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.2
	shape.shape = capsule
	shape.position = Vector3(0, 0.6, 0)
	add_child(shape)

	# Sensor area so we can touch veggies and hazards.
	var sensor := Area3D.new()
	sensor.add_to_group("player")
	sensor.monitoring = true
	var sshape := CollisionShape3D.new()
	var scap := CapsuleShape3D.new()
	scap.radius = 0.5
	scap.height = 1.4
	sshape.shape = scap
	sshape.position = Vector3(0, 0.7, 0)
	sensor.add_child(sshape)
	sensor.area_entered.connect(_on_area_entered)
	add_child(sensor)


func _physics_process(delta: float) -> void:
	if grabbed:
		# Riding the crane hook — the crane moves us, we just hang on.
		return
	if rescued:
		# Bobbing gently on the ocean surface until the crane arrives.
		global_position.y = WATER_Y + sin(Time.get_ticks_msec() * 0.004) * 0.12
		velocity = Vector3.ZERO
		return

	if not is_on_floor():
		# Feather fall: hold the jump button while sinking and the radish
		# flutters down gently — missed hops become soft, easy landings.
		var gliding := velocity.y < 0.0 and (
			_glide_held or Input.is_action_pressed("jump"))
		velocity.y -= GRAVITY * (0.3 if gliding else 1.0) * delta
		if gliding:
			velocity.y = maxf(velocity.y, -FEATHER_FALL)

	# Desired horizontal movement direction in world space.
	var wish := Vector3.ZERO
	if _debug_dir != Vector3.ZERO:
		# Debug / autoplay input is already a world-space direction.
		wish = Vector3(_debug_dir.x, 0, _debug_dir.z).normalized()
	elif _touch_dir != Vector2.ZERO and camera:
		# Virtual joystick: x = right, y = screen-down (so -y is forward).
		var fwd := -camera.global_basis.z
		var right := camera.global_basis.x
		fwd.y = 0
		right.y = 0
		wish = (right * _touch_dir.x + fwd * (-_touch_dir.y)).normalized()
	elif camera:
		# Note: get_vector's 3rd arg is the *negative* Y axis, so "move_back"
		# goes there — that makes W / Up point forward (away from the camera).
		var input_dir := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		if input_dir != Vector2.ZERO:
			var fwd := -camera.global_basis.z
			var right := camera.global_basis.x
			fwd.y = 0
			right.y = 0
			fwd = fwd.normalized()
			right = right.normalized()
			wish = (right * input_dir.x + fwd * input_dir.y).normalized()

	# Winged sneakers: zoom while the game's speed_timer runs.
	var game := get_tree().get_first_node_in_group("game")
	var boost: float = 1.35 if (game != null and game.speed_timer > 0.0) else 1.0

	if wish != Vector3.ZERO:
		var target := wish * SPEED * boost
		# Air-control assist: mid-air steering is snappier than on the ground,
		# so hops land where the player aims them.
		var accel := ACCEL * (1.0 if is_on_floor() else 1.7)
		velocity.x = move_toward(velocity.x, target.x, accel * delta)
		velocity.z = move_toward(velocity.z, target.z, accel * delta)
		# Face movement direction smoothly.
		var yaw := atan2(wish.x, wish.z)
		rotation.y = lerpf(rotation.y, yaw, 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0, ACCEL * delta)

	# Jump buffering + coyote time: a thumb tap a moment before landing (or
	# just after hopping off a ledge) still counts — so steering and hopping
	# at the same time feels reliable on touch screens. A second tap mid-air
	# spends one air jump for a slightly weaker double-hop, so short misses
	# are recoverable instead of fatal.
	if is_on_floor():
		_coyote = COYOTE_TIME
		_air_jumps = AIR_JUMPS
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	var jump := _debug_jump or _jump_buffer > 0.0 or Input.is_action_just_pressed("jump")
	if jump and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY * (1.1 if boost > 1.0 else 1.0)
		_hop_squash = 1.0
		_jump_buffer = 0.0
		_coyote = 0.0
		Sfx.jump()
		_spawn_dust()
	elif jump and _air_jumps > 0:
		_air_jumps -= 1
		velocity.y = JUMP_VELOCITY * 0.85
		_jump_buffer = 0.0
		_hop_squash = 1.0
		Sfx.jump()
		_spawn_dust()
	_debug_dir = Vector3.ZERO
	_debug_jump = false

	move_and_slide()

	# Splashdown! The crane will come rescue us. Costs a life, but we keep our
	# veggies and get dropped back on the starting island.
	if global_position.y < WATER_Y + 0.3 and not rescued:
		rescued = true
		global_position.y = WATER_Y
		velocity = Vector3.ZERO
		_splash()
		Sfx.fall()
		Sfx.splash()
		if game:
			game.player_fell(global_position)
		return

	if invincible_for > 0:
		invincible_for -= delta
		# Blink while invincible.
		model.visible = int(Time.get_ticks_msec() / 100.0) % 2 == 0
	elif not model.visible:
		model.visible = true

	# Keep the shield bubble in sync with the game state; slow spin for flair.
	var has_shield: bool = game != null and game.shield
	if shield_bubble.visible != has_shield:
		shield_bubble.visible = has_shield
	if has_shield:
		shield_bubble.rotation.y += delta * 0.8

	# Juicy squash & stretch.
	_hop_squash = maxf(_hop_squash - delta * 4.0, 0.0)
	var squash := 1.0 + _hop_squash * 0.25
	model.scale = Vector3(squash, 2.0 - squash, squash)


func set_debug_input(dir: Vector3, jump: bool) -> void:
	_debug_dir = dir
	_debug_jump = jump


func set_touch_input(dir: Vector2) -> void:
	## Virtual joystick direction (x right, y screen-down). Persists until the
	## joystick pushes a new value (zero when the thumb lifts).
	_touch_dir = dir


func request_jump() -> void:
	## Jump button press — buffered briefly, so it fires on the next frame the
	## radish is grounded (or within coyote time), even mid-hop.
	_jump_buffer = JUMP_BUFFER


func set_glide(held: bool) -> void:
	## Jump button held down (touch): feather-fall while sinking mid-air.
	_glide_held = held


func bounce(power: float) -> void:
	## Launched by a bounce shroom — a big upward boost, squash, and a fresh
	## double jump (boings are fun, not punishing).
	velocity.y = power
	_hop_squash = 1.0
	_air_jumps = AIR_JUMPS


func _splash() -> void:
	## Blue-white splash where the radish hit the water.
	var p := GPUParticles3D.new()
	p.top_level = true  # stays in world space while the crane lifts us
	p.amount = 26
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.92, 1.0)
	p.draw_pass_1 = mesh
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 6.5
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	p.process_material = pm
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = global_position + Vector3(0, 0.1, 0)


func _spawn_dust() -> void:
	## Little puff of dust where the radish hopped off.
	var p := GPUParticles3D.new()
	p.top_level = true  # stays in world space while the radish flies on
	p.amount = 10
	p.lifetime = 0.4
	p.one_shot = true
	p.explosiveness = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.92, 0.85)
	p.draw_pass_1 = mesh
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0, -3.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	p.process_material = pm
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = global_position + Vector3(0, 0.05, 0)


static func make_model() -> Node3D:
	## Builds the cute radish visual. Reused for the menu preview too.
	var root := Node3D.new()
	root.name = "Model"

	var body_mat := _mat(Color(0.85, 0.25, 0.45))
	var body := SphereMesh.new()
	body.radius = 0.45
	body.height = 0.9
	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = body
	body_mesh.material_override = body_mat
	body_mesh.position = Vector3(0, 0.55, 0)
	root.add_child(body_mesh)

	# Little root tail at the bottom.
	var tail := CylinderMesh.new()
	tail.top_radius = 0.22
	tail.bottom_radius = 0.0
	tail.height = 0.45
	var tail_mesh := MeshInstance3D.new()
	tail_mesh.mesh = tail
	tail_mesh.material_override = _mat(Color(0.95, 0.8, 0.85))
	tail_mesh.position = Vector3(0, 0.12, 0)
	tail_mesh.rotation_degrees.x = 180
	root.add_child(tail_mesh)

	# Leafy top.
	for i in 3:
		var leaf := SphereMesh.new()
		leaf.radius = 0.16
		leaf.height = 0.42
		var leaf_mesh := MeshInstance3D.new()
		leaf_mesh.mesh = leaf
		leaf_mesh.material_override = _mat(Color(0.3, 0.75, 0.3))
		var ang := i * TAU / 3.0
		leaf_mesh.position = Vector3(sin(ang) * 0.14, 1.12, cos(ang) * 0.14)
		leaf_mesh.rotation_degrees = Vector3(cos(ang) * 25, 0, -sin(ang) * 25)
		root.add_child(leaf_mesh)

	# Eyes and smile.
	for side in [-1, 1]:
		var eye := SphereMesh.new()
		eye.radius = 0.09
		eye.height = 0.18
		var eye_mesh := MeshInstance3D.new()
		eye_mesh.mesh = eye
		eye_mesh.material_override = _mat(Color.WHITE)
		eye_mesh.position = Vector3(side * 0.16, 0.68, 0.38)
		root.add_child(eye_mesh)

		var pupil := SphereMesh.new()
		pupil.radius = 0.045
		pupil.height = 0.09
		var pupil_mesh := MeshInstance3D.new()
		pupil_mesh.mesh = pupil
		pupil_mesh.material_override = _mat(Color(0.1, 0.1, 0.15))
		pupil_mesh.position = Vector3(side * 0.16, 0.68, 0.45)
		root.add_child(pupil_mesh)

	var mouth := TorusMesh.new()
	mouth.inner_radius = 0.05
	mouth.outer_radius = 0.09
	var mouth_mesh := MeshInstance3D.new()
	mouth_mesh.mesh = mouth
	mouth_mesh.material_override = _mat(Color(0.1, 0.1, 0.15))
	mouth_mesh.position = Vector3(0, 0.48, 0.42)
	mouth_mesh.rotation_degrees.x = 90
	root.add_child(mouth_mesh)

	return root


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	return m


func _on_area_entered(area: Area3D) -> void:
	if area.is_in_group("hazard") and invincible_for <= 0:
		var game := get_tree().get_first_node_in_group("game")
		if game and game.shield:
			# The bubble pops instead — no life lost, and the crab dozes off.
			game.shield = false
			game._popup("Bubble saved you!", global_position + Vector3(0, 1.8, 0),
				Color(0.6, 0.85, 1.0))
			Sfx.hit()
			invincible_for = 1.0
			if area.has_method("nap"):
				area.nap(4.0)
			var saved_away := (global_position - area.global_position)
			saved_away.y = 0
			if saved_away.length() > 0.01:
				velocity = saved_away.normalized() * 6.0 + Vector3.UP * 6.0
			return
		Sfx.hit()
		var g := get_tree().get_first_node_in_group("game")
		if g:
			g.player_hit()
		# Bounce back a little so it feels fair, not punishing.
		invincible_for = 1.5
		var away := (global_position - area.global_position)
		away.y = 0
		if away.length() > 0.01:
			velocity = away.normalized() * 6.0 + Vector3.UP * 6.0