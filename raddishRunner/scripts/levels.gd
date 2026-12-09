class_name Levels
extends RefCounted
## Builds the two levels: Sunny Sprout Meadow and Wiggly Windy Ridge.

static func build(level_index: int, world: Node3D, game: Node) -> Dictionary:
	match level_index:
		0:
			return _build_meadow(world)
		_:
			return _build_ridge(world)


static func make_platform(pos: Vector3, size: Vector3, top_color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()

	var dirt_mat := StandardMaterial3D.new()
	dirt_mat.albedo_color = Color(0.55, 0.38, 0.25)
	dirt_mat.roughness = 0.9

	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = dirt_mat
	body.add_child(mesh)

	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = top_color
	grass_mat.roughness = 0.85

	var grass := BoxMesh.new()
	grass.size = Vector3(size.x * 1.04, size.y * 0.35, size.z * 1.04)
	var gmesh := MeshInstance3D.new()
	gmesh.mesh = grass
	gmesh.material_override = grass_mat
	gmesh.position = Vector3(0, size.y * 0.4, 0)
	body.add_child(gmesh)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)

	body.position = pos
	return body


# ---------------------------------------------------------------- Level 1

static func _build_meadow(world: Node3D) -> Dictionary:
	var player := Player.new()
	player.name = "Player"
	world.add_child(player)

	var start := Vector3(0, 1.6, 10)
	var green := Color(0.45, 0.78, 0.32)

	# Main path: a gentle chain of islands heading -Z.
	var spots: Array[Vector3] = [
		Vector3(0, 0, 10),
		Vector3(0, 0.4, 3),
		Vector3(4, 0.8, -3),
		Vector3(-2, 1.2, -8),
		Vector3(3, 1.6, -14),
		Vector3(-3, 2.0, -19),
		Vector3(0, 2.4, -25),
	]
	for i in spots.size():
		var s := spots[i]
		var w := 7.0 if i == 0 else 5.5
		world.add_child(make_platform(s, Vector3(w, 1.0, w), green))

	# A side island for an extra veggie (rewards exploring).
	world.add_child(make_platform(Vector3(-5.5, 0.5, 2), Vector3(4, 1, 4), green))

	# Decorations: trees + flowers on the big islands.
	for i in spots.size():
		if i % 2 == 0:
			_decorate(world, spots[i] + Vector3(1.8, 0.5, 1.4))

	var kinds := ["carrot", "tomato", "corn", "eggplant"]
	var veggie_spots := [
		Vector3(0, 1.3, 7),
		Vector3(0.5, 1.7, 1.5),
		Vector3(4, 2.1, -3),
		Vector3(-2, 2.5, -8),
		Vector3(3, 2.9, -14),
		Vector3(-5.5, 1.3, 2),  # on the side island
	]
	var count := 0
	for v in veggie_spots:
		var veg := Veggie.new()
		veg.kind = kinds[count % kinds.size()]
		veg.position = v
		world.add_child(veg)
		count += 1

	# The goal bunny waits at its post near the middle of the level.
	var rabbit := Rabbit.new()
	rabbit.position = Vector3(0, 2.2, -6)
	world.add_child(rabbit)

	player.home = start
	return {"player": player, "start": start, "veggies": count}


# ---------------------------------------------------------------- Level 2

static func _build_ridge(world: Node3D) -> Dictionary:
	var player := Player.new()
	player.name = "Player"
	world.add_child(player)

	var start := Vector3(0, 1.6, 12)
	var stone := Color(0.62, 0.72, 0.55)

	# Zig-zag climb up the ridge: smaller platforms, bigger gaps.
	var spots: Array[Vector3] = [
		Vector3(0, 0, 12),
		Vector3(4, 0.6, 7),
		Vector3(-3, 1.2, 3),
		Vector3(2, 1.8, -2),
		Vector3(-4, 2.4, -6),
		Vector3(0, 3.0, -11),
		Vector3(5, 3.6, -15),
		Vector3(-2, 4.2, -19),
		Vector3(1, 4.8, -24),
	]
	for i in spots.size():
		var s := spots[i]
		var w := 6.0 if i == 0 else 4.2
		world.add_child(make_platform(s, Vector3(w, 1.0, w), stone))

	for i in spots.size():
		if i % 3 == 0:
			_decorate(world, spots[i] + Vector3(1.3, 0.5, -1.2))

	var kinds := ["carrot", "tomato", "corn", "eggplant"]
	var veggie_spots := [
		Vector3(4, 1.9, 7),
		Vector3(-3, 2.5, 3),
		Vector3(2, 3.1, -2),
		Vector3(-4, 3.7, -6),
		Vector3(0, 4.3, -11),
		Vector3(5, 4.9, -15),
		Vector3(-2, 5.5, -19),
		Vector3(1, 6.1, -24),
	]
	var count := 0
	for v in veggie_spots:
		var veg := Veggie.new()
		veg.kind = kinds[count % kinds.size()]
		veg.position = v
		world.add_child(veg)
		count += 1

	# Two goal bunnies wait at their posts on the ridge — reaching either one
	# after all veggies are saved completes the level.
	var r1 := Rabbit.new()
	r1.position = Vector3(-4.5, 2.5, 4.5)
	world.add_child(r1)
	var r2 := Rabbit.new()
	r2.position = Vector3(1.5, 4.6, -12.5)
	world.add_child(r2)

	player.home = start
	return {"player": player, "start": start, "veggies": count}


# ---------------------------------------------------------------- decorations

static func _decorate(world: Node3D, at: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = at

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.45, 0.3, 0.2)

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.16
	trunk.height = 1.2
	var tm := MeshInstance3D.new()
	tm.mesh = trunk
	tm.material_override = trunk_mat
	tm.position = Vector3(0, 0.6, 0)
	tree.add_child(tm)

	var crown := SphereMesh.new()
	crown.radius = 0.7
	crown.height = 1.4
	var cm := MeshInstance3D.new()
	cm.mesh = crown
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.3, 0.7 + randf() * 0.15, 0.3)
	cm.material_override = leaf_mat
	cm.position = Vector3(0, 1.5, 0)
	tree.add_child(cm)

	# A few flowers around the base.
	for i in 4:
		var flower := SphereMesh.new()
		flower.radius = 0.09
		flower.height = 0.18
		var fm := MeshInstance3D.new()
		fm.mesh = flower
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = [Color(1, 0.6, 0.7), Color(1, 0.85, 0.3),
			Color(0.7, 0.6, 1), Color(1, 0.5, 0.4)][i]
		fm.material_override = fmat
		var ang := i * TAU / 4.0 + randf()
		fm.position = Vector3(sin(ang) * 0.9, 0.1, cos(ang) * 0.9)
		tree.add_child(fm)

	world.add_child(tree)