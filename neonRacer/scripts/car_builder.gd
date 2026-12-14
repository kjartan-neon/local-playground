extends RefCounted
# Builds the neon hover cars (player hatchback and AI sedans) from side-profile
# shapes. Shared by the race level and the start screen showcase; use it via
#   const CarBuilder = preload("res://scripts/car_builder.gd")

const NEON_LINE := 0.055       # thickness of the neon feature lines on the cars

static var _thruster_cache: CylinderMesh


static func neon_mat(color: Color, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = strength
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _thruster_mesh() -> CylinderMesh:
	# Shared glowing disc used for the four thrusters under each car
	if _thruster_cache == null:
		_thruster_cache = CylinderMesh.new()
		_thruster_cache.top_radius = 0.4
		_thruster_cache.bottom_radius = 0.4
		_thruster_cache.height = 0.12
		_thruster_cache.radial_segments = 16
	return _thruster_cache


static func commit_lines(parent: Node, lines: Dictionary) -> void:
	# Turn the per-material SurfaceTools filled by neon_poly() into mesh instances
	for mat in lines:
		var st: SurfaceTool = lines[mat]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		parent.add_child(mi)


static func make_car(shape: Dictionary, side_mat: Material, top_mat: Material,
		low_mat: Material, tail_color: Color, glow_color: Color) -> Node3D:
	var c := Node3D.new()

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.01, 0.01, 0.015)
	body_mat.metallic = 1.0
	body_mat.roughness = 0.1
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.02, 0.04, 0.08)
	glass_mat.metallic = 1.0
	glass_mat.roughness = 0.05
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_build_lofted_body(c, shape, body_mat, glass_mat, side_mat, top_mat, low_mat, tail_color)

	var tail_light := OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.2, float(shape["z1"]) + 0.6)
	tail_light.light_color = tail_color
	tail_light.light_energy = 3.0
	tail_light.omni_range = 9.0
	c.add_child(tail_light)

	# Magnetic thruster discs where the wheels would have been
	var thruster_mat := neon_mat(glow_color, 6.0)
	c.set_meta("thrusters", thruster_mat)
	var tx: float = shape["thruster_x"]
	var tz: float = shape["wheel_z"]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = _thruster_mesh()
			mi.material_override = thruster_mat
			mi.position = Vector3(sx * tx, -0.53, sz * tz)
			c.add_child(mi)

	# Hover glow underneath
	var under_light := OmniLight3D.new()
	under_light.position = Vector3(0.0, -0.8, 0.0)
	under_light.light_color = glow_color
	under_light.light_energy = 4.0
	under_light.omni_range = 10.0
	c.add_child(under_light)

	return c


# ---------- lofted car bodies ----------
# Each shape is a set of side-profile control points (z, y) from nose (-Z) to
# tail (+Z). They are smoothed with cubic Hermite interpolation, swept into
# cross-sections and lofted into one body mesh, then traced with neon lines.

# Player: Chevy Bolt EV / VW Golf hot hatch. Tall greenhouse, short nose,
# near-vertical hatch, straight window line.
const SHAPE_HATCH := {
	"top": [  # centre-line top: nose, hood, steep windshield, roof, hatch
		Vector2(-2.25, 0.02), Vector2(-2.15, 0.2), Vector2(-1.9, 0.34), Vector2(-1.5, 0.42),
		Vector2(-1.12, 0.48), Vector2(-0.75, 0.84), Vector2(-0.4, 1.1), Vector2(-0.1, 1.2),
		Vector2(0.6, 1.22), Vector2(1.5, 1.17), Vector2(1.88, 1.13), Vector2(2.0, 0.95),
		Vector2(2.1, 0.65), Vector2(2.18, 0.35), Vector2(2.23, 0.0), Vector2(2.25, -0.22)],
	"belt": [  # shoulder / window line: one straight, gently rising line
		Vector2(-2.25, 0.0), Vector2(-2.15, 0.16), Vector2(-1.9, 0.3), Vector2(-1.5, 0.38),
		Vector2(-1.12, 0.43), Vector2(1.9, 0.56), Vector2(2.1, 0.5), Vector2(2.2, 0.2),
		Vector2(2.25, -0.22)],
	"bottom": [
		Vector2(-2.25, -0.2), Vector2(-2.05, -0.38), Vector2(-1.7, -0.45), Vector2(1.7, -0.45),
		Vector2(2.1, -0.38), Vector2(2.25, -0.22)],
	"width": [  # half-width
		Vector2(-2.25, 0.72), Vector2(-2.0, 0.95), Vector2(-1.6, 1.03), Vector2(-1.0, 1.06),
		Vector2(1.2, 1.06), Vector2(1.8, 1.03), Vector2(2.1, 0.97), Vector2(2.25, 0.9)],
	"z0": -2.25, "z1": 2.25,
	"cabin_h": 0.45,       # greenhouse height that counts as "fully raised"
	"roof_w": 0.7,         # roof width relative to the body
	"glass_slope": 0.35,   # top slope above which the top surface is glass
	"wheel_z": 1.38, "thruster_x": 0.85,
	"head": Vector2(-2.2, -1.8), "nose_y": -0.04, "stripe": true,
	"pillars": [0.25], "cross": [-1.1, -0.35, 1.88, 2.12],
	"tail": [Vector3(0.3, 0.4, 2.2), Vector3(0.8, 0.43, 2.18),
		Vector3(0.88, 0.62, 2.11), Vector3(0.84, 0.85, 2.04)],
}

# AI cars: Tesla Model S-style long, low fastback sedan. Smooth grille-less
# nose, long sloping rear glass running into a short trunk lip.
const SHAPE_SEDAN := {
	"top": [
		Vector2(-2.6, -0.05), Vector2(-2.5, 0.12), Vector2(-2.2, 0.27), Vector2(-1.6, 0.36),
		Vector2(-1.0, 0.42), Vector2(-0.55, 0.74), Vector2(-0.2, 0.94), Vector2(0.3, 1.0),
		Vector2(0.9, 0.96), Vector2(1.5, 0.8), Vector2(2.0, 0.6), Vector2(2.3, 0.52),
		Vector2(2.5, 0.4), Vector2(2.58, 0.1), Vector2(2.6, -0.2)],
	"belt": [
		Vector2(-2.6, -0.05), Vector2(-2.5, 0.1), Vector2(-2.2, 0.24), Vector2(-1.6, 0.33),
		Vector2(-1.0, 0.38), Vector2(2.1, 0.48), Vector2(2.35, 0.45), Vector2(2.5, 0.33),
		Vector2(2.58, 0.08), Vector2(2.6, -0.2)],
	"bottom": [
		Vector2(-2.6, -0.22), Vector2(-2.35, -0.4), Vector2(-2.0, -0.45), Vector2(2.0, -0.45),
		Vector2(2.4, -0.38), Vector2(2.6, -0.22)],
	"width": [
		Vector2(-2.6, 0.7), Vector2(-2.35, 0.98), Vector2(-1.8, 1.07), Vector2(-1.0, 1.1),
		Vector2(1.2, 1.1), Vector2(2.0, 1.06), Vector2(2.4, 0.98), Vector2(2.6, 0.88)],
	"z0": -2.6, "z1": 2.6,
	"cabin_h": 0.38,
	"roof_w": 0.66,
	"glass_slope": 0.22,
	"wheel_z": 1.55, "thruster_x": 0.9,
	"head": Vector2(-2.55, -2.1), "nose_y": -0.1, "stripe": false,
	"pillars": [0.2], "cross": [-0.98, -0.3, 2.05, 2.32],
	"tail": [Vector3(0.35, 0.36, 2.58), Vector3(0.85, 0.39, 2.5),
		Vector3(0.97, 0.4, 2.36)],
}
const CAR_STATIONS := 60


static func _build_lofted_body(c: Node3D, shape: Dictionary, body_mat: Material,
		glass_mat: Material, side_mat: Material, top_mat: Material, low_mat: Material,
		tail_color: Color) -> void:
	var z0: float = shape["z0"]
	var z1: float = shape["z1"]
	var glass_slope: float = shape["glass_slope"]
	# --- lofted body: one cross-section ring per station along Z ---
	var body_st := SurfaceTool.new()
	body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass_st := SurfaceTool.new()
	glass_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var glassy: Array = []
	var slopes: Array = []
	for i in range(CAR_STATIONS + 1):
		var z := lerpf(z0, z1, float(i) / CAR_STATIONS)
		rings.append(_shape_ring(shape, z, 0.0))
		glassy.append(_shape_glass(shape, z))
		slopes.append(absf(_smooth(shape["top"], z + 0.02) - _smooth(shape["top"], z - 0.02)) / 0.04)
	var n: int = rings[0].size()
	for i in range(CAR_STATIONS):
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var g: float = (glassy[i] + glassy[i + 1]) * 0.5
		var steep: bool = (slopes[i] + slopes[i + 1]) * 0.5 > glass_slope
		for k in range(n):
			var k2 := (k + 1) % n
			# Strips 3 & 6 are the side windows, 4 & 5 the windshield/rear glass;
			# the flat roof stays body colour for a "floating roof" look
			var is_glass := g > 0.5 and (k == 3 or k == 6 or ((k == 4 or k == 5) and steep))
			var st := glass_st if is_glass else body_st
			st.add_vertex(r0[k]); st.add_vertex(r1[k2]); st.add_vertex(r0[k2])
			st.add_vertex(r0[k]); st.add_vertex(r1[k]); st.add_vertex(r1[k2])
	# Nose and tail caps
	for idx in [0, CAR_STATIONS]:
		var r: PackedVector3Array = rings[idx]
		var centre := Vector3.ZERO
		for p in r:
			centre += p
		centre /= r.size()
		for k in range(n):
			var a := r[k]
			var b := r[(k + 1) % n]
			if idx == 0:
				body_st.add_vertex(centre); body_st.add_vertex(a); body_st.add_vertex(b)
			else:
				body_st.add_vertex(centre); body_st.add_vertex(b); body_st.add_vertex(a)
	for pair in [[body_st, body_mat], [glass_st, glass_mat]]:
		var st: SurfaceTool = pair[0]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = pair[1]
		c.add_child(mi)

	# --- neon feature lines, batched into one mesh per colour ---
	var lines := {}
	var head_mat := neon_mat(Color(0.9, 0.95, 1.0), 6.0)
	var tail_mat := neon_mat(tail_color, 10.0)
	var za := z0 + 0.03
	var zb := z1 - 0.03
	# Window opening = stations where the greenhouse rises above the belt
	var win0 := INF
	var win1 := 0.0
	for i in range(CAR_STATIONS + 1):
		if glassy[i] > 0.3:
			var z := lerpf(z0, z1, float(i) / CAR_STATIONS)
			win0 = minf(win0, z)
			win1 = z
	var head: Vector2 = shape["head"]
	var nose_y: float = shape["nose_y"]

	for sgn in [-1.0, 1.0]:
		# Silhouette: hood edge -> A-pillar -> roof rail -> hatch/trunk
		neon_poly(lines, top_mat, _shape_line(shape, 4, sgn, za, zb), NEON_LINE)
		# Shoulder line and lower body edge
		neon_poly(lines, side_mat, _shape_line(shape, 2, sgn, za, zb), NEON_LINE)
		neon_poly(lines, low_mat, _shape_line(shape, 0, sgn, za, zb), NEON_LINE)
		# Side window frame: straight bottom edge + pillars
		neon_poly(lines, top_mat, _shape_line(shape, 3, sgn, win0, win1), NEON_LINE * 0.8)
		for pz in shape["pillars"]:
			var bp := _shape_ring(shape, pz, 0.03)
			neon_poly(lines, top_mat, PackedVector3Array([
				_flip(bp[3], sgn), _flip(bp[4], sgn)]), NEON_LINE * 0.8)
		# Slim swept-back headlights running from the nose up the fender
		var hl := PackedVector3Array([Vector3(sgn * 0.3, nose_y, z0 - 0.02)])
		for j in range(6):
			var z := lerpf(head.x, head.y, float(j) / 5.0)
			var r := _shape_ring(shape, z, 0.03)
			hl.append(_flip(r[1].lerp(r[2], 0.6), sgn))
		neon_poly(lines, head_mat, hl, 0.09)
		# Tail lights
		var tl := PackedVector3Array()
		for p in shape["tail"]:
			tl.append(_flip(p, sgn))
		neon_poly(lines, tail_mat, tl, 0.1)

	# Cross bars over the top: windshield base, roof header, rear glass, lip
	for z in shape["cross"]:
		var r := _shape_ring(shape, z, 0.03)
		neon_poly(lines, top_mat, PackedVector3Array([r[3], r[4], r[5], r[6], r[7]]),
				NEON_LINE * 0.8)
	# Nose and tail outline loops
	for z in [za, zb]:
		var r := _shape_ring(shape, z, 0.03)
		r.append(r[0])
		neon_poly(lines, side_mat, r, NEON_LINE)
	# GTI-style red stripe across the grille
	if shape["stripe"]:
		neon_poly(lines, neon_mat(tail_color, 4.0), PackedVector3Array([
			Vector3(-0.3, -0.1, z0 - 0.02), Vector3(0.3, -0.1, z0 - 0.02)]), 0.05)

	commit_lines(c, lines)


static func _smooth(pts: Array, z: float) -> float:
	# Cubic Hermite (Catmull-Rom style) through unevenly spaced control points
	var n := pts.size()
	if z <= pts[0].x:
		return pts[0].y
	if z >= pts[n - 1].x:
		return pts[n - 1].y
	var i := 0
	while pts[i + 1].x < z:
		i += 1
	var p0: Vector2 = pts[i]
	var p1: Vector2 = pts[i + 1]
	var h := p1.x - p0.x
	var m0 := (p1.y - p0.y) / h
	if i > 0:
		m0 = (p1.y - pts[i - 1].y) / (p1.x - pts[i - 1].x)
	var m1 := (p1.y - p0.y) / h
	if i + 2 < n:
		m1 = (pts[i + 2].y - p0.y) / (pts[i + 2].x - p0.x)
	var t := (z - p0.x) / h
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * p0.y + (t3 - 2.0 * t2 + t) * h * m0 \
			+ (-2.0 * t3 + 3.0 * t2) * p1.y + (t3 - t2) * h * m1


static func _shape_glass(shape: Dictionary, z: float) -> float:
	# 0 on hood/tailgate, 1 where the greenhouse is fully raised
	var belt := _smooth(shape["belt"], z)
	var top := maxf(_smooth(shape["top"], z), belt)
	return clampf((top - belt) / float(shape["cabin_h"]), 0.0, 1.0)


static func _shape_ring(shape: Dictionary, z: float, push: float) -> PackedVector3Array:
	# Cross-section at z, going up the right side, over the roof, down the left:
	# 0 rocker, 1 lower side, 2 shoulder, 3 window base, 4 roof rail, 5 crown,
	# 6-10 mirrored, 11 under-floor centre. `push` offsets points outward.
	var bot := _smooth(shape["bottom"], z)
	var belt := maxf(_smooth(shape["belt"], z), bot)
	var top := maxf(_smooth(shape["top"], z), belt)
	var w := _smooth(shape["width"], z)
	var s := clampf((top - belt) / float(shape["cabin_h"]), 0.0, 1.0)
	var roof_w: float = shape["roof_w"]
	var half := [
		Vector2(0.84 * w + push, bot - push),
		Vector2(w + push, minf(bot + 0.28, lerpf(bot, belt, 0.6))),
		Vector2(0.98 * w + push, belt),
		Vector2(lerpf(0.95, 0.9, s) * w + push, belt + 0.05 * s),
		Vector2(lerpf(0.82, roof_w, s) * w + push * 0.7, top + push * 0.7),
	]
	var ring := PackedVector3Array()
	for p in half:
		ring.append(Vector3(p.x, p.y, z))
	ring.append(Vector3(0.0, top + 0.05 + push, z))
	for k in range(4, -1, -1):
		ring.append(Vector3(-half[k].x, half[k].y, z))
	ring.append(Vector3(0.0, bot - push, z))
	return ring


static func _shape_line(shape: Dictionary, k: int, sgn: float, z0: float, z1: float) -> PackedVector3Array:
	# Trace ring point k along the body from z0 to z1 (sgn picks the side)
	var pts := PackedVector3Array()
	var steps := maxi(2, int((z1 - z0) / 0.06))
	for j in range(steps + 1):
		var z := lerpf(z0, z1, float(j) / steps)
		pts.append(_flip(_shape_ring(shape, z, 0.03)[k], sgn))
	return pts


static func _flip(p: Vector3, sgn: float) -> Vector3:
	return Vector3(absf(p.x) * sgn, p.y, p.z)


static func neon_poly(lines: Dictionary, mat: Material, pts: PackedVector3Array, t: float) -> void:
	if not lines.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lines[mat] = st
	var st: SurfaceTool = lines[mat]
	for i in range(pts.size() - 1):
		_tube(st, pts[i], pts[i + 1], t)


static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, t: float) -> void:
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
