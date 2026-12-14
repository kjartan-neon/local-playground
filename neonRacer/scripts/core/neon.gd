extends RefCounted
# Shared drawing helpers: neon (emissive) and dark glossy materials, plus
# batched "tube" lines.
#   const Neon = preload("res://scripts/core/neon.gd")
# Lines are collected per material in a Dictionary (material -> SurfaceTool)
# with poly()/segment(), then turned into one MeshInstance3D per material with
# commit(). Batching like this keeps the draw-call count low (good on mobile).


static func mat(color: Color, strength: float) -> StandardMaterial3D:
	# Glowing neon material (black base + emission, double-sided)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func solid(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	# Dark lit material for road, posts, rails (double-sided)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func poly(lines: Dictionary, material: Material, pts: PackedVector3Array,
		thickness: float) -> void:
	# A connected polyline of square tubes
	var st := _tool(lines, material)
	for i in range(pts.size() - 1):
		tube(st, pts[i], pts[i + 1], thickness)


static func segment(lines: Dictionary, material: Material, a: Vector3, b: Vector3,
		thickness: float) -> void:
	tube(_tool(lines, material), a, b, thickness)


static func commit(parent: Node, lines: Dictionary, make_normals: bool = true) -> void:
	# Turn the per-material SurfaceTools into mesh instances under `parent`
	# (pass make_normals = false when the vertices already have normals)
	for material in lines:
		var st: SurfaceTool = lines[material]
		if make_normals:
			st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = material
		parent.add_child(mi)


static func tube(st: SurfaceTool, a: Vector3, b: Vector3, t: float) -> void:
	# Square-section tube from a to b, stretched a little so corners overlap
	var dir := b - a
	var length := dir.length()
	if length < 0.0001:
		return
	dir /= length
	a -= dir * t * 0.5
	b += dir * t * 0.5
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var u := dir.cross(up).normalized() * t * 0.5
	var v := dir.cross(u).normalized() * t * 0.5
	var corners := [u + v, u - v, -u - v, -u + v]
	for k in range(4):
		var c0: Vector3 = corners[k]
		var c1: Vector3 = corners[(k + 1) % 4]
		st.add_vertex(a + c0); st.add_vertex(b + c0); st.add_vertex(b + c1)
		st.add_vertex(a + c0); st.add_vertex(b + c1); st.add_vertex(a + c1)


static func tool(lines: Dictionary, material: Material) -> SurfaceTool:
	# The SurfaceTool collecting geometry for `material` (created on first use)
	return _tool(lines, material)


static func _tool(lines: Dictionary, material: Material) -> SurfaceTool:
	if not lines.has(material):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lines[material] = st
	return lines[material]
