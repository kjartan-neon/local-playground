class_name Crab
extends Area3D
## A pinchy little crab that hops around its patch of an island. Touching one
## costs a life (the radish bounces off, briefly invincible) and breaks the
## veggie combo — so players learn to hop over crabs or give them a wide
## berth. It never leaves its island: it is leashed to a small radius around
## its post and can't fall into the ocean.

const LEASH := 1.2  # max metres the crab scuttles from its post
const HOP_MIN := 1.1  # shortest gap between hops
const HOP_MAX := 1.9  # longest gap between hops
const HOP_SPEED := 4.2  # upward hop velocity
const SCUTTLE_SPEED := 1.7  # sideways speed while hopping
const SHY_RADIUS := 2.6  # notices the radish this close and scoots away

var post := Vector3.ZERO  # where it was placed — the crab's home patch
var _timer := 0.0
var _vel := Vector3.ZERO
var _target_yaw := 0.0
var _squash := 0.0
var _nap := 0.0  # seconds left dozing off (after a bubble pop)


func nap(seconds: float) -> void:
	## Doze off peacefully — the crab stops hopping for a little while.
	_nap = maxf(_nap, seconds)
	_vel.x = 0.0
	_vel.z = 0.0

var model: Node3D


func _ready() -> void:
	add_to_group("hazard")
	# Layer 1 so the player's sensor sees it; areas don't block movement,
	# so crabs are dodgeable, never walls.
	collision_layer = 1
	collision_mask = 1
	monitoring = false  # the player's sensor handles the pinch
	# The crab lives in its island's local space: a crab parented to a drifting
	# island keeps its patch relative to the island, so it rides along and never
	# wanders off the edge. (For a world-parented crab the island is the world
	# itself, so local == global and behaviour is unchanged.)
	post = position
	_timer = randf() * HOP_MAX

	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.55
	shape.shape = sph
	shape.position = Vector3(0, 0.4, 0)
	add_child(shape)

	model = make_model()
	add_child(model)


func _physics_process(delta: float) -> void:
	_vel.y -= 14.0 * delta
	_timer -= delta

	if _nap > 0.0:
		# Dozing: no hops, just settle to the sand with a sleepy wobble.
		_nap -= delta
		_vel.x = move_toward(_vel.x, 0.0, 6.0 * delta)
		_vel.z = move_toward(_vel.z, 0.0, 6.0 * delta)
		position += _vel * delta
		if position.y < post.y:
			position.y = post.y
			if _vel.y < 0.0:
				_vel.y = 0.0
		model.rotation.z = sin(Time.get_ticks_msec() * 0.004) * 0.15
		return
	model.rotation.z = 0.0

	var grounded := _vel.y <= 0.001 and position.y <= post.y + 0.05

	# Shy crab: if the radish hops close by, the crab stops hopping around
	# and sidles away from it — pinches become avoidable instead of surprise.
	var ply := get_tree().get_first_node_in_group("player")
	var shy := false
	if ply is Node3D:
		var away: Vector3 = global_position - (ply as Node3D).global_position
		away.y = 0
		if away.length() < SHY_RADIUS and away.length() > 0.01:
			shy = true
			# Face the radish and scuttle backwards, gently.
			_target_yaw = atan2(-away.x, -away.z)
			var step := away.normalized() * SCUTTLE_SPEED * 0.8
			_vel.x = move_toward(_vel.x, step.x, 8.0 * delta)
			_vel.z = move_toward(_vel.z, step.z, 8.0 * delta)
			if _vel.y > 0.0:
				_vel.y -= 10.0 * delta  # settle back down, no new hops
			_timer = maxf(_timer, HOP_MIN)  # hold off on the next hop

	if not shy and _timer <= 0.0 and grounded:
		# A new little hop toward a random spot on the crab's patch.
		_timer = randf_range(HOP_MIN, HOP_MAX)
		_vel.y = HOP_SPEED
		_squash = 1.0
		var ang := randf() * TAU
		var r := randf_range(0.5, LEASH)
		var to := Vector3(post.x + sin(ang) * r, 0,
			post.z + cos(ang) * r) - position
		to.y = 0
		if to.length() > 0.05:
			_target_yaw = atan2(to.x, to.z)
			var step := to.normalized() * SCUTTLE_SPEED
			_vel.x = step.x
			_vel.z = step.z
	else:
		# Friction once skidding along the sand.
		_vel.x = move_toward(_vel.x, 0.0, 6.0 * delta)
		_vel.z = move_toward(_vel.z, 0.0, 6.0 * delta)

	position += _vel * delta

	# Never sink below its patch, never wander off the island (local space).
	if position.y < post.y:
		position.y = post.y
		if _vel.y < 0.0:
			_vel.y = 0.0
	var off := Vector2(position.x - post.x, position.z - post.z)
	if off.length() > LEASH + 0.4:
		var pull := off.normalized() * (LEASH + 0.4)
		position.x = post.x + pull.x
		position.z = post.z + pull.y
		_vel.x = 0.0
		_vel.z = 0.0

	rotation.y = lerpf(rotation.y, _target_yaw, 8.0 * delta)

	# Juicy squash when hopping.
	_squash = maxf(_squash - delta * 4.0, 0.0)
	var sq := 1.0 + _squash * 0.2
	model.scale = Vector3(sq, 2.0 - sq, sq)


static func make_model() -> Node3D:
	## A cute red crab: round shell, two big claws, bright eyes. Friendly-
	## looking, so it reads as "obstacle" not "monster".
	var root := Node3D.new()
	root.name = "CrabModel"

	var shell_mat := _mat(Color(0.9, 0.32, 0.22))
	var shell := SphereMesh.new()
	shell.radius = 0.42
	shell.height = 0.6
	var sm := MeshInstance3D.new()
	sm.mesh = shell
	sm.material_override = shell_mat
	sm.position = Vector3(0, 0.38, 0)
	root.add_child(sm)

	# Two big claws out front.
	var claw_mat := _mat(Color(0.95, 0.45, 0.3))
	for side in [-1, 1]:
		var claw := SphereMesh.new()
		claw.radius = 0.16
		claw.height = 0.26
		var cm := MeshInstance3D.new()
		cm.mesh = claw
		cm.material_override = claw_mat
		cm.position = Vector3(side * 0.4, 0.3, 0.28)
		root.add_child(cm)

	# Little legs — two nubs per side.
	var leg_mat := _mat(Color(0.75, 0.25, 0.18))
	for side in [-1, 1]:
		for fz in [-0.12, 0.12]:
			var leg := CylinderMesh.new()
			leg.top_radius = 0.04
			leg.bottom_radius = 0.05
			leg.height = 0.22
			var lm := MeshInstance3D.new()
			lm.mesh = leg
			lm.material_override = leg_mat
			lm.position = Vector3(side * 0.36, 0.11, fz)
			lm.rotation_degrees.z = side * 30
			root.add_child(lm)

	# Bright eyes on stalks.
	for side in [-1, 1]:
		var eye := SphereMesh.new()
		eye.radius = 0.1
		eye.height = 0.2
		var em := MeshInstance3D.new()
		em.mesh = eye
		em.material_override = _mat(Color.WHITE)
		em.position = Vector3(side * 0.15, 0.68, 0.22)
		root.add_child(em)
		var pupil := SphereMesh.new()
		pupil.radius = 0.05
		pupil.height = 0.1
		var pm := MeshInstance3D.new()
		pm.mesh = pupil
		pm.material_override = _mat(Color(0.1, 0.1, 0.15))
		pm.position = Vector3(side * 0.15, 0.68, 0.3)
		root.add_child(pm)

	return root


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.55
	return m