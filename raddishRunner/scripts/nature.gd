class_name Nature
extends RefCounted
## Purely visual nature decoration builders. Nothing here has physics or
## collision — decorations never block the radish, crabs, or bunny, they only
## make the islands feel alive and beautiful.

const DecoScript := preload("res://scripts/deco_anim.gd")

static func mat(color: Color, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static func grass_tuft(rng: RandomNumberGenerator) -> Node3D:
	## A little clump of three leaning grass blades that sways in the breeze.
	var root := DecoScript.new()
	root.kind = "sway"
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


static func flower(rng: RandomNumberGenerator, color: Color) -> Node3D:
	## A single wildflower: slim green stem with a round colored bloom.
	var root := Node3D.new()
	var stem := CylinderMesh.new()
	stem.top_radius = 0.02
	stem.bottom_radius = 0.025
	stem.height = 0.3
	var sm := MeshInstance3D.new()
	sm.mesh = stem
	sm.material_override = mat(Color(0.28, 0.55, 0.25))
	sm.position = Vector3(0, 0.15, 0)
	root.add_child(sm)

	var bloom := SphereMesh.new()
	bloom.radius = 0.09
	bloom.height = 0.14
	var bm := MeshInstance3D.new()
	bm.mesh = bloom
	bm.material_override = mat(color, 0.6)
	bm.position = Vector3(0, 0.34, 0)
	root.add_child(bm)
	return root


static func flower_patch(rng: RandomNumberGenerator, count: int,
		colors: Array[Color] = []) -> Node3D:
	## A loose little patch of wildflowers in mixed colors — themed per level
	## when a color list is supplied, cheerful defaults otherwise.
	var root := Node3D.new()
	if colors.is_empty():
		colors = [Color(1.0, 0.55, 0.65), Color(1.0, 0.8, 0.25),
			Color(0.7, 0.55, 1.0), Color(1.0, 0.45, 0.35), Color(1.0, 0.95, 0.5)]
	for i in count:
		var f := flower(rng, colors[rng.randi_range(0, colors.size() - 1)])
		f.position = Vector3(rng.randf_range(-0.55, 0.55), 0.0, rng.randf_range(-0.55, 0.55))
		root.add_child(f)
	return root


static func rock(rng: RandomNumberGenerator) -> Node3D:
	## A smooth grey pebble — a squashed, randomly tilted sphere.
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.16 + rng.randf() * 0.1
	rock_mesh.height = rock_mesh.radius * 1.1
	var m := MeshInstance3D.new()
	m.mesh = rock_mesh
	var shade := 0.45 + rng.randf() * 0.2
	m.material_override = mat(Color(shade, shade, shade * 1.02), 0.95)
	m.position = Vector3(0, rock_mesh.radius * 0.4, 0)
	m.rotation = Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.4)
	var root := Node3D.new()
	root.add_child(m)
	return root


static func mushroom(rng: RandomNumberGenerator) -> Node3D:
	## A tiny toadstool: cream stem, red cap, white speckles.
	var root := Node3D.new()

	var stem := CylinderMesh.new()
	stem.top_radius = 0.05
	stem.bottom_radius = 0.065
	stem.height = 0.16
	var sm := MeshInstance3D.new()
	sm.mesh = stem
	sm.material_override = mat(Color(0.95, 0.92, 0.82))
	sm.position = Vector3(0, 0.08, 0)
	root.add_child(sm)

	var cap := SphereMesh.new()
	cap.radius = 0.14
	cap.height = 0.18
	var cm := MeshInstance3D.new()
	cm.mesh = cap
	var red := rng.randf() < 0.7
	cm.material_override = mat(Color(0.85, 0.2, 0.15) if red else Color(0.9, 0.65, 0.25), 0.6)
	cm.position = Vector3(0, 0.17, 0)
	root.add_child(cm)

	# White speckles on the cap.
	for i in 3:
		var dot := SphereMesh.new()
		dot.radius = 0.025
		dot.height = 0.03
		var dm := MeshInstance3D.new()
		dm.mesh = dot
		dm.material_override = mat(Color.WHITE, 0.5)
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.03, 0.09)
		dm.position = Vector3(sin(ang) * r, 0.235, cos(ang) * r)
		root.add_child(dm)

	root.scale = Vector3.ONE * rng.randf_range(0.8, 1.3)
	return root


static func berry_bush(rng: RandomNumberGenerator) -> Node3D:
	## A round leafy bush dotted with bright berries.
	var root := Node3D.new()
	var leaf := mat(Color(0.22 + rng.randf() * 0.08, 0.5 + rng.randf() * 0.1, 0.22))

	# Three overlapping spheres make a plump, rounded bush.
	for i in 3:
		var s := SphereMesh.new()
		var r := 0.3 + rng.randf() * 0.1
		s.radius = r
		s.height = r * 2.0
		var sm := MeshInstance3D.new()
		sm.mesh = s
		sm.material_override = leaf
		sm.position = Vector3(rng.randf_range(-0.22, 0.22), r * 0.85,
			rng.randf_range(-0.22, 0.22))
		root.add_child(sm)

	# Bright berries tucked into the foliage.
	var berry_mat := mat(Color(0.85, 0.15, 0.25), 0.45)
	for i in rng.randi_range(4, 6):
		var b := SphereMesh.new()
		b.radius = 0.05
		b.height = 0.08
		var bm := MeshInstance3D.new()
		bm.mesh = b
		bm.material_override = berry_mat
		var ang := rng.randf() * TAU
		var br := 0.34 + rng.randf() * 0.1
		bm.position = Vector3(sin(ang) * br, 0.35 + rng.randf() * 0.3, cos(ang) * br)
		root.add_child(bm)
	return root


static func butterfly(rng: RandomNumberGenerator) -> Node3D:
	## A little butterfly with flapping wings, animated by DecoAnim. The
	## caller sets `anchor`, `radius`, and `kind` after placing it.
	var root := DecoScript.new()
	root.kind = "butterfly"

	var body := CylinderMesh.new()
	body.top_radius = 0.03
	body.bottom_radius = 0.045
	body.height = 0.22
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = mat(Color(0.25, 0.2, 0.25), 0.6)
	bm.rotation.x = PI / 2.0
	root.add_child(bm)

	var wing_mat := mat([Color(1.0, 0.65, 0.2), Color(0.6, 0.75, 1.0),
		Color(1.0, 0.5, 0.6), Color(0.7, 0.95, 0.5)][rng.randi_range(0, 3)], 0.5)
	for side in [-1, 1]:
		var wing := BoxMesh.new()
		wing.size = Vector3(0.26, 0.02, 0.2)
		var wm := MeshInstance3D.new()
		wm.mesh = wing
		wm.material_override = wing_mat
		var pivot := Node3D.new()
		pivot.name = "WingL" if side < 0 else "WingR"
		pivot.position = Vector3(side * 0.03, 0.02, 0)
		wm.position = Vector3(side * 0.14, 0, 0)
		pivot.add_child(wm)
		root.add_child(pivot)
	return root


static func shell(rng: RandomNumberGenerator) -> Node3D:
	## A little scalloped seashell — a flattened, ridged cream cone.
	var root := Node3D.new()
	var shell_mat := mat(Color(0.95, 0.87, 0.75), 0.6)
	var body := SphereMesh.new()
	body.radius = 0.11
	body.height = 0.1
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = shell_mat
	bm.position = Vector3(0, 0.05, 0)
	bm.scale = Vector3(1.0, 0.55, 1.0)
	root.add_child(bm)
	# Ridges radiating from the hinge.
	for i in 5:
		var ridge := BoxMesh.new()
		ridge.size = Vector3(0.015, 0.012, 0.1)
		var rm := MeshInstance3D.new()
		rm.mesh = ridge
		rm.material_override = mat(Color(0.93, 0.8, 0.65), 0.6)
		var holder := Node3D.new()
		holder.rotation.y = (i - 2) * 0.35
		rm.position = Vector3(0, 0.07, 0.045)
		holder.add_child(rm)
		root.add_child(holder)
	root.rotation.y = rng.randf() * TAU
	return root


static func starfish(rng: RandomNumberGenerator) -> Node3D:
	## A five-armed starfish lying flat on the sand.
	var root := Node3D.new()
	var star_mat := mat([Color(1.0, 0.55, 0.3), Color(0.95, 0.4, 0.5),
		Color(1.0, 0.7, 0.35)][rng.randi_range(0, 2)], 0.6)
	for i in 5:
		var arm := CylinderMesh.new()
		arm.top_radius = 0.02
		arm.bottom_radius = 0.06
		arm.height = 0.22
		var am := MeshInstance3D.new()
		am.mesh = arm
		am.material_override = star_mat
		am.rotation.x = PI / 2.0
		var holder := Node3D.new()
		holder.rotation.y = i * TAU / 5.0
		am.position = Vector3(0, 0.03, 0.1)
		holder.add_child(am)
		root.add_child(holder)
	var heart := SphereMesh.new()
	heart.radius = 0.06
	heart.height = 0.06
	var hm := MeshInstance3D.new()
	hm.mesh = heart
	hm.material_override = star_mat
	hm.position = Vector3(0, 0.03, 0)
	hm.scale = Vector3(1, 0.6, 1)
	root.add_child(hm)
	root.rotation.y = rng.randf() * TAU
	return root


static func cloud_puff(rng: RandomNumberGenerator) -> Node3D:
	## A soft cluster of three overlapping white puffs — a tiny cloud.
	var root := Node3D.new()
	var puff_mat := mat(Color(1, 1, 1), 0.95)
	for i in 3:
		var p := SphereMesh.new()
		var r := 0.28 + rng.randf() * 0.14 - i * 0.05
		p.radius = r
		p.height = r * 1.3
		var pm := MeshInstance3D.new()
		pm.mesh = p
		pm.material_override = puff_mat
		pm.position = Vector3((i - 1) * 0.3, rng.randf_range(-0.05, 0.08),
			rng.randf_range(-0.1, 0.1))
		pm.scale = Vector3(1, 0.75, 1)
		root.add_child(pm)
	return root


static func firefly(rng: RandomNumberGenerator) -> Node3D:
	## A tiny warm glowing light that drifts and pulses (animated by DecoAnim).
	var root := DecoScript.new()
	root.kind = "firefly"
	var glow := SphereMesh.new()
	glow.radius = 0.06
	glow.height = 0.1
	var gm := MeshInstance3D.new()
	gm.mesh = glow
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.95, 0.55)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.85, 0.35)
	m.emission_energy_multiplier = 1.6
	gm.material_override = m
	root.add_child(gm)
	return root


static func pond(rng: RandomNumberGenerator) -> Node3D:
	## A tiny decorative pond: shimmering water, two lily pads, and cattail
	## reeds at the edge. Purely visual — the radish hops right over it.
	var root := Node3D.new()

	var water := CylinderMesh.new()
	water.top_radius = 0.95
	water.bottom_radius = 0.95
	water.height = 0.05
	var wm := MeshInstance3D.new()
	wm.mesh = water
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.35, 0.65, 0.85, 0.72)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.15
	wm.material_override = wmat
	wm.position = Vector3(0, 0.03, 0)
	root.add_child(wm)

	# Two lily pads, one with a flower on top.
	var pad_mat := mat(Color(0.3, 0.6, 0.3), 0.7)
	for i in 2:
		var pad := CylinderMesh.new()
		pad.top_radius = 0.24
		pad.bottom_radius = 0.24
		pad.height = 0.035
		var pm := MeshInstance3D.new()
		pm.mesh = pad
		pm.material_override = pad_mat
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.25, 0.55)
		pm.position = Vector3(sin(ang) * r, 0.07, cos(ang) * r)
		root.add_child(pm)
		if i == 0:
			var bloom := SphereMesh.new()
			bloom.radius = 0.08
			bloom.height = 0.12
			var bm := MeshInstance3D.new()
			bm.mesh = bloom
			bm.material_override = mat(Color(1.0, 0.75, 0.85), 0.5)
			bm.position = pm.position + Vector3(0.05, 0.06, 0)
			root.add_child(bm)

	# Cattail reeds at the pond's edge.
	var reed_mat := mat(Color(0.4, 0.55, 0.3))
	var tail_mat := mat(Color(0.45, 0.3, 0.18))
	for i in 3:
		var ang := rng.randf() * TAU
		var h := 0.5 + rng.randf() * 0.25
		var reed := CylinderMesh.new()
		reed.top_radius = 0.02
		reed.bottom_radius = 0.028
		reed.height = h
		var rm := MeshInstance3D.new()
		rm.mesh = reed
		rm.material_override = reed_mat
		rm.position = Vector3(sin(ang) * 0.85, h / 2.0, cos(ang) * 0.85)
		rm.rotation.z = rng.randf_range(-0.1, 0.1)
		root.add_child(rm)
		var tail := CylinderMesh.new()
		tail.top_radius = 0.045
		tail.bottom_radius = 0.045
		tail.height = 0.14
		var tm := MeshInstance3D.new()
		tm.mesh = tail
		tm.material_override = tail_mat
		tm.position = rm.position + Vector3(0, h / 2.0 + 0.05, 0)
		root.add_child(tm)
	return root


static func vine(rng: RandomNumberGenerator) -> Node3D:
	## A leafy vine trailing down off the island's edge, swaying gently.
	var root := DecoScript.new()
	root.kind = "sway"
	var leaf_mat := mat(Color(0.3, 0.62, 0.3), 0.7)
	var drop := 0.0
	var drift := rng.randf_range(-0.1, 0.1)
	for i in 6:
		var leaf := SphereMesh.new()
		var r := 0.07 - i * 0.007
		leaf.radius = r
		leaf.height = r * 1.6
		var lm := MeshInstance3D.new()
		lm.mesh = leaf
		lm.material_override = leaf_mat
		lm.scale = Vector3(1.4, 0.7, 1.0)
		drop -= 0.16
		lm.position = Vector3(drift * (-drop), drop, 0)
		root.add_child(lm)
	return root


static func float_rock(rng: RandomNumberGenerator) -> Node3D:
	## A small chunk of earth and stone broken off beneath a floating island.
	var root := Node3D.new()

	var stone := SphereMesh.new()
	var r := 0.18 + rng.randf() * 0.14
	stone.radius = r
	stone.height = r * 1.7
	var sm := MeshInstance3D.new()
	sm.mesh = stone
	var shade := 0.42 + rng.randf() * 0.15
	sm.material_override = mat(Color(shade, shade * 0.92, shade * 0.85), 0.95)
	sm.position = Vector3(0, 0, 0)
	root.add_child(sm)

	# A tuft of grass clinging to the top.
	var tuft := grass_tuft(rng)
	tuft.scale = Vector3.ONE * 0.7
	tuft.position = Vector3(0, r * 0.75, 0)
	root.add_child(tuft)
	return root


static func bird(rng: RandomNumberGenerator) -> Node3D:
	## A small bird circling far above the islands (animated by DecoAnim).
	var root := DecoScript.new()
	root.kind = "bird"

	var body := SphereMesh.new()
	body.radius = 0.09
	body.height = 0.3
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = mat(Color(0.55, 0.58, 0.68), 0.7)
	bm.rotation.x = PI / 2.0
	root.add_child(bm)

	var wing_mat := mat(Color(0.92, 0.93, 0.97), 0.7)
	for side in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if side < 0 else "WingR"
		var wing := BoxMesh.new()
		wing.size = Vector3(0.34, 0.02, 0.12)
		var wm := MeshInstance3D.new()
		wm.mesh = wing
		wm.material_override = wing_mat
		wm.position = Vector3(side * 0.19, 0, -0.02)
		pivot.add_child(wm)
		root.add_child(pivot)
	return root


static func petal(rng: RandomNumberGenerator, color: Color) -> Node3D:
	## A single petal or leaf drifting slowly down past an island
	## (animated by DecoAnim, which loops the fall).
	var root := DecoScript.new()
	root.kind = "petal"
	var p := SphereMesh.new()
	p.radius = 0.055
	p.height = 0.025
	var pm := MeshInstance3D.new()
	pm.mesh = p
	pm.material_override = mat(color, 0.55)
	pm.scale = Vector3(1.0, 0.5, 1.4)
	root.add_child(pm)
	return root