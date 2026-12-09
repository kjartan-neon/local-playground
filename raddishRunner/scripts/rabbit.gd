class_name Rabbit
extends CharacterBody3D
## The goal bunny. It waits happily at its post for the whole level. Once every
## veggie is rescued, the player walks over to the bunny — then it wiggles with
## joy and says: "Thank you for saving all my friends!" It is never a hazard.

const HOP_INTERVAL := 1.6
const THANK_DISTANCE := 1.8
const _follow_range := 60.0

var _hop_timer := 0.0
var _start_position := Vector3.ZERO
var thanked := false

var model: Node3D


func _ready() -> void:
	_start_position = global_position
	_hop_timer = randf() * HOP_INTERVAL
	add_to_group("bunny")

	# Harmless: the player can walk right up to (and through) the bunny, but
	# the bunny still needs to land on the platforms.
	collision_layer = 0
	collision_mask = 1

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.0
	shape.shape = capsule
	shape.position = Vector3(0, 0.5, 0)
	add_child(shape)

	model = make_model()
	add_child(model)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 24.0 * delta

	var player := get_tree().get_first_node_in_group("player")
	var game := get_tree().get_first_node_in_group("game")
	var all_saved: bool = game != null and game.veggies_collected >= game.veggies_total

	if all_saved and not thanked and player and is_instance_valid(player):
		# Goal mode: stay at its post, wiggle excitedly, and thank the player
		# once they hop close by.
		var to_player: Vector3 = player.global_position - global_position
		var dist := Vector2(to_player.x, to_player.z).length()
		_hop_timer -= delta
		if _hop_timer <= 0 and is_on_floor():
			_hop_timer = 0.45  # excited little hops
			velocity.y = 4.5
			if to_player.length() > 0.01:
				rotation.y = atan2(to_player.x, to_player.z)
		if dist < THANK_DISTANCE:
			thanked = true
			velocity = Vector3.ZERO
			game.bunny_reached()
	else:
		# Idle: gentle in-place bouncing so it looks alive and friendly.
		_hop_timer -= delta
		if _hop_timer <= 0 and is_on_floor():
			_hop_timer = HOP_INTERVAL
			velocity.y = 4.0

	move_and_slide()

	# Keep it near its post so it doesn't wander off the level.
	if global_position.distance_to(_start_position) > _follow_range:
		global_position = _start_position
		velocity = Vector3.ZERO

	# Happy wiggle once thanked.
	if thanked:
		model.rotation.z = sin(Time.get_ticks_msec() * 0.02) * 0.25


static func make_model() -> Node3D:
	## Friendly helper bunny: soft cream fur, happy eyes, pink nose, no angry brows.
	var root := Node3D.new()
	root.name = "Model"

	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.95, 0.9, 0.82)
	fur.roughness = 0.7

	var body := SphereMesh.new()
	body.radius = 0.5
	body.height = 1.0
	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = body
	body_mesh.material_override = fur
	body_mesh.position = Vector3(0, 0.55, 0)
	root.add_child(body_mesh)

	# Long ears.
	for side in [-1, 1]:
		var ear := CapsuleMesh.new()
		ear.radius = 0.12
		ear.height = 0.7
		var ear_mesh := MeshInstance3D.new()
		ear_mesh.mesh = ear
		ear_mesh.material_override = fur
		ear_mesh.position = Vector3(side * 0.22, 1.35, 0)
		ear_mesh.rotation_degrees = Vector3(0, 0, side * -15)
		root.add_child(ear_mesh)

		var inner := CapsuleMesh.new()
		inner.radius = 0.07
		inner.height = 0.5
		var inner_mesh := MeshInstance3D.new()
		inner_mesh.mesh = inner
		inner_mesh.material_override = _pink()
		inner_mesh.position = Vector3(side * 0.22, 1.35, 0.06)
		inner_mesh.rotation_degrees = Vector3(0, 0, side * -15)
		root.add_child(inner_mesh)

	# Happy eyes (round, bright — no angry brows).
	for side in [-1, 1]:
		var eye := SphereMesh.new()
		eye.radius = 0.11
		eye.height = 0.22
		var eye_mesh := MeshInstance3D.new()
		eye_mesh.mesh = eye
		eye_mesh.material_override = _white()
		eye_mesh.position = Vector3(side * 0.18, 0.72, 0.42)
		root.add_child(eye_mesh)

		var pupil := SphereMesh.new()
		pupil.radius = 0.055
		pupil.height = 0.11
		var pupil_mesh := MeshInstance3D.new()
		pupil_mesh.mesh = pupil
		pupil_mesh.material_override = _dark()
		pupil_mesh.position = Vector3(side * 0.18, 0.72, 0.5)
		root.add_child(pupil_mesh)

	# Pink nose + sweet smile.
	var nose := SphereMesh.new()
	nose.radius = 0.07
	nose.height = 0.14
	var nose_mesh := MeshInstance3D.new()
	nose_mesh.mesh = nose
	nose_mesh.material_override = _pink()
	nose_mesh.position = Vector3(0, 0.55, 0.48)
	root.add_child(nose_mesh)

	var mouth := TorusMesh.new()
	mouth.inner_radius = 0.05
	mouth.outer_radius = 0.09
	var mouth_mesh := MeshInstance3D.new()
	mouth_mesh.mesh = mouth
	mouth_mesh.material_override = _dark()
	mouth_mesh.position = Vector3(0, 0.42, 0.46)
	mouth_mesh.rotation_degrees.x = 90
	root.add_child(mouth_mesh)

	return root


static func _pink() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.6, 0.7)
	return m


static func _white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	return m


static func _dark() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.08, 0.15)
	return m