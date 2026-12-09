class_name Nature
extends RefCounted
## Purely visual nature decoration builders. Nothing here has physics or
## collision — decorations never block the radish, crabs, or bunny, they only
## make the islands feel alive and beautiful.

static func mat(color: Color, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static func grass_tuft(rng: RandomNumberGenerator) -> Node3D:
	## A little clump of three leaning grass blades.
	var root := Node3D.new()
	var blade_mat := mat(Color(0.30, 0.60 + rng.randf() * 0.12, 0.24))
	for i in 3:
		var h := 0.26 + rng.randf() * 0.14
		var blade := CylinderMesh.new()
		blade.top_radius = 0.0
		blade.bottom_radius = 0.045
		blade.height = h
		var bm := MeshInstance3D.new()
		bm.mesh = blade
		bm.material_override = blade_mat
		bm.position = Vector3(rng.randf_range(-0.08, 0.08), h / 2.0, rng.randf_range(-0.08, 0.08))
		bm.rotation.z = rng.randf_range(-0.3, 0.3)
		root.add_child(bm)
	return root