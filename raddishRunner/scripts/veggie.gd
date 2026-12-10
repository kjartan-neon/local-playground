class_name Veggie
extends Area3D
## A cute vegetable that hops happily when rescued.

const POINTS := 100

var kind := "carrot"
var collected := false
var _time := randf() * TAU

var model: Node3D


func _ready() -> void:
	add_to_group("veggie")
	collision_layer = 0
	collision_mask = 1  # only see the player's layer

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.9
	shape.shape = sphere
	add_child(shape)

	model = _build_model(kind)
	add_child(model)
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	if collected:
		return
	_time += delta
	# Gentle bob + spin to catch the eye.
	model.position.y = 0.15 + abs(sin(_time * 2.0)) * 0.3
	model.rotation.y = _time * 1.5

	# Veggie magnet: uncollected veggies within range drift over to the
	# radish, so a single grab can rescue a whole cluster.
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.magnet_timer > 0.0:
		var ply := get_tree().get_first_node_in_group("player")
		if ply is Node3D:
			var to: Vector3 = (ply as Node3D).global_position - global_position
			to.y = 0
			if to.length() < game.MAGNET_RADIUS:
				global_position += to.normalized() * 3.5 * delta


func _on_area_entered(area: Area3D) -> void:
	if collected or not area.is_in_group("player"):
		return
	collect()


func collect() -> void:
	if collected:
		return
	collected = true
	_spawn_burst()
	var game := get_tree().get_first_node_in_group("game")
	if game:
		# The game adds the combo multiplier and plays the pitch-rising chime.
		game._on_veggie_collected(POINTS, global_position)
	# Happy pop: grow and float up, then vanish.
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(1.6, 1.6, 1.6), 0.35)
	tw.tween_property(self, "position:y", position.y + 1.5, 0.5)
	tw.chain().tween_interval(0.3)
	tw.tween_callback(queue_free)


func _spawn_burst() -> void:
	## Golden sparkle burst where the veggie was. Parented to the world so the
	## veggie's own queue_free/pop doesn't cut the effect short.
	var host := get_parent()
	if host == null:
		return
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.1, 0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.25)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.2)
	m.emission_energy_multiplier = 2.0
	p.draw_pass_1 = mesh
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	p.process_material = pm
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.global_position = global_position + Vector3(0, 0.6, 0)


func _build_model(kind_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = "VeggieModel"
	match kind_name:
		"carrot":
			_build_carrot(root)
		"tomato":
			_build_tomato(root)
		"corn":
			_build_corn(root)
		"eggplant":
			_build_eggplant(root)
		_:
			_build_carrot(root)
	_add_face(root)
	return root


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.5
	return m


static func _build_carrot(root: Node3D) -> void:
	var body := CylinderMesh.new()
	body.top_radius = 0.0
	body.bottom_radius = 0.28
	body.height = 0.9
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = _mat(Color(1.0, 0.55, 0.1))
	bm.position = Vector3(0, 0.45, 0)
	root.add_child(bm)
	for i in 3:
		var leaf := SphereMesh.new()
		leaf.radius = 0.1
		leaf.height = 0.3
		var lm := MeshInstance3D.new()
		lm.mesh = leaf
		lm.material_override = _mat(Color(0.3, 0.75, 0.3))
		var ang := i * TAU / 3.0
		lm.position = Vector3(sin(ang) * 0.08, 1.0, cos(ang) * 0.08)
		root.add_child(lm)


static func _build_tomato(root: Node3D) -> void:
	var body := SphereMesh.new()
	body.radius = 0.4
	body.height = 0.8
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = _mat(Color(0.95, 0.2, 0.15))
	bm.position = Vector3(0, 0.45, 0)
	root.add_child(bm)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.05
	stem.bottom_radius = 0.05
	stem.height = 0.2
	var sm := MeshInstance3D.new()
	sm.mesh = stem
	sm.material_override = _mat(Color(0.25, 0.6, 0.25))
	sm.position = Vector3(0, 0.9, 0)
	root.add_child(sm)


static func _build_corn(root: Node3D) -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.22
	body.height = 0.95
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = _mat(Color(1.0, 0.85, 0.2))
	bm.position = Vector3(0, 0.5, 0)
	root.add_child(bm)
	for side in [-1, 1]:
		var husk := SphereMesh.new()
		husk.radius = 0.18
		husk.height = 0.55
		var hm := MeshInstance3D.new()
		hm.mesh = husk
		hm.material_override = _mat(Color(0.4, 0.7, 0.3))
		hm.position = Vector3(side * 0.2, 0.45, 0)
		hm.rotation_degrees.z = side * 25
		root.add_child(hm)


static func _build_eggplant(root: Node3D) -> void:
	var body := SphereMesh.new()
	body.radius = 0.32
	body.height = 0.85
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = _mat(Color(0.4, 0.15, 0.55))
	bm.position = Vector3(0, 0.5, 0)
	root.add_child(bm)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.14
	cap.bottom_radius = 0.08
	cap.height = 0.15
	var cm := MeshInstance3D.new()
	cm.mesh = cap
	cm.material_override = _mat(Color(0.3, 0.65, 0.3))
	cm.position = Vector3(0, 0.95, 0)
	root.add_child(cm)


static func _add_face(root: Node3D) -> void:
	# Shared cute face on every veggie.
	var white := _mat(Color.WHITE)
	var dark := _mat(Color(0.1, 0.1, 0.15))
	for side in [-1, 1]:
		var eye := SphereMesh.new()
		eye.radius = 0.07
		eye.height = 0.14
		var em := MeshInstance3D.new()
		em.mesh = eye
		em.material_override = white
		em.position = Vector3(side * 0.12, 0.55, 0.3)
		root.add_child(em)
		var pupil := SphereMesh.new()
		pupil.radius = 0.035
		pupil.height = 0.07
		var pm := MeshInstance3D.new()
		pm.mesh = pupil
		pm.material_override = dark
		pm.position = Vector3(side * 0.12, 0.55, 0.36)
		root.add_child(pm)