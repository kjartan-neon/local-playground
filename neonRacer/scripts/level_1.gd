extends Node3D

# --- Track shape (oval) ---
const TRACK_A := 60.0          # half-width (x)
const TRACK_B := 40.0          # half-depth (z)
const TRACK_WIDTH := 24.0      # 4 lanes, 2 per direction
const SEGMENTS := 128
const FENCE_STEPS := 48
const LAMP_COUNT := 8

const PLAYER_LATERAL := 3.0    # player starts in the right inner lane
const OUTLINE_THICK := 0.06

# Driving (track radians per second for forward speed)
const SPEED_MIN := 0.08
const SPEED_MAX := 0.40
const ACCEL := 0.25
const BRAKE := 0.50
const DRAG := 0.12
const LATERAL_SPEED := 14.0    # sideways units per second
const LATERAL_LIMIT := 10.0    # stay inside the 4-lane surface
const HIT_RADIUS := 3.2        # bump radius against traffic

# Race rules
const LAPS_TOTAL := 3
const CHECKPOINTS := 4

var camera: Camera3D
var car: Node3D
var car_t := 0.0
var player_speed := 0.18
var player_lateral := PLAYER_LATERAL
var stumble := 0.0
var race_time := 0.0
var laps_done := 0
var cp_now := 0
var finished := false
var ai_cars: Array = []  # each entry: {node, t, speed, lateral, dir}

# HUD
var hud_label: Label
var hint_label: Label
var end_label: Label

var _box_mesh: BoxMesh
var _cyl_mesh: CylinderMesh
var _sphere_mesh: SphereMesh
var _torus_mesh: TorusMesh


func _ready() -> void:
	_box_mesh = BoxMesh.new() # unit cube, scaled per instance
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 1.0
	_sphere_mesh.height = 2.0
	_sphere_mesh.radial_segments = 24
	_sphere_mesh.rings = 16
	_torus_mesh = TorusMesh.new()
	_torus_mesh.inner_radius = 1.0
	_torus_mesh.outer_radius = 1.08
	_torus_mesh.rings = 16
	_torus_mesh.ring_segments = 24
	_cyl_mesh = CylinderMesh.new()
	_cyl_mesh.top_radius = 0.4
	_cyl_mesh.bottom_radius = 0.4
	_cyl_mesh.height = 0.12
	_cyl_mesh.radial_segments = 16
	_setup_environment()
	_build_ground()
	_build_track()
	_build_neon_edges()
	_build_center_line()
	_build_lane_dashes()
	_build_fences()
	_build_overhead_lights()
	_build_sky()
	_build_checkpoints()
	_build_car()
	_build_ai_cars()
	_setup_camera()
	_build_hud()
	_disable_shadows(self)


# ---------- helpers ----------

func _track_point(t: float) -> Vector3:
	return Vector3(cos(t) * TRACK_A, 0.0, sin(t) * TRACK_B)


func _track_tangent(t: float) -> Vector3:
	return Vector3(-sin(t) * TRACK_A, 0.0, cos(t) * TRACK_B).normalized()


func _track_normal(t: float) -> Vector3:
	var tan := _track_tangent(t)
	return Vector3(tan.z, 0.0, -tan.x)


func _side_vector(t: float) -> Vector3:
	# Right-hand side of the travel direction (positive = player's right)
	return _track_tangent(t).cross(Vector3.UP).normalized()


func _add_box(parent: Node, mat: Material, size: Vector3, pos: Vector3, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh
	mi.material_override = mat
	mi.scale = size
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, rad_to_deg(yaw), 0.0)
	parent.add_child(mi)
	return mi


func _make_quad_mesh(points: PackedVector3Array, mat: Material) -> MeshInstance3D:
	var st := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var normals := PackedVector3Array()
	for _i in range(points.size()):
		normals.append(Vector3.UP)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	st.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st
	add_child(mi)
	return mi


func _neon_mat(color: Color, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = strength
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows(child)


# ---------- environment ----------

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var proc := ProceduralSkyMaterial.new()
	proc.sky_top_color = Color(0.005, 0.005, 0.03)
	proc.sky_horizon_color = Color(0.04, 0.015, 0.09)
	proc.ground_bottom_color = Color(0.01, 0.008, 0.03)
	proc.ground_horizon_color = Color(0.04, 0.015, 0.09)
	sky.sky_material = proc
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.03, 0.12)
	env.fog_density = 0.0025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000.0, 2000.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.01, 0.01, 0.02)
	mat.metallic = 0.6
	mat.roughness = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0.0, -0.2, 0.0)
	add_child(mi)


# ---------- track ----------

func _build_track() -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in range(SEGMENTS + 1):
		var t := float(i) / SEGMENTS * TAU
		var p := _track_point(t)
		var n := _track_normal(t)
		verts.append(p + n * TRACK_WIDTH * 0.5)
		verts.append(p - n * TRACK_WIDTH * 0.5)
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(float(i) / SEGMENTS, 0.0))
		uvs.append(Vector2(float(i) / SEGMENTS, 1.0))
	for i in range(SEGMENTS):
		var a := i * 2
		idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var st := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	st.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.05)
	mat.metallic = 0.85
	mat.roughness = 0.12
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st
	add_child(mi)


func _build_lane_dashes() -> void:
	# Dashed white dividers between the lanes going the same direction
	var mat := _neon_mat(Color(1.0, 1.0, 1.0), 1.5)
	for off in [6.0, -6.0]:
		for i in range(0, SEGMENTS, 4):
			var t := float(i) / SEGMENTS * TAU
			var c: Vector3 = _track_point(t) + _side_vector(t) * off + Vector3(0.0, 0.03, 0.0)
			var d := _track_tangent(t) * 1.2
			var w := _side_vector(t) * 0.15
			_make_quad_mesh(PackedVector3Array([
				c - d + w, c + d + w, c + d - w,
				c - d + w, c + d - w, c - d - w,
			]), mat)


func _build_neon_edges() -> void:
	var outer_mat := _neon_mat(Color(1.0, 0.1, 0.8), 4.0)   # magenta outside
	var inner_mat := _neon_mat(Color(0.0, 0.9, 1.0), 4.0)   # cyan inside
	for i in range(SEGMENTS):
		var t0 := float(i) / SEGMENTS * TAU
		var t1 := float(i + 1) / SEGMENTS * TAU
		for side_i in range(2):
			var side := 1.0 if side_i == 0 else -1.0
			var p0 := _track_point(t0)
			var p1 := _track_point(t1)
			var n0 := _track_normal(t0)
			var n1 := _track_normal(t1)
			var inner := side * n0.dot(p0) < 0.0
			var mat := inner_mat if inner else outer_mat
			var w := TRACK_WIDTH * 0.5
			var e0 := p0 + n0 * side * w
			var e1 := p1 + n1 * side * w
			var o0 := e0 + n0 * side * 0.6
			var o1 := e1 + n1 * side * 0.6
			var y := 0.05
			_make_quad_mesh(PackedVector3Array([
				Vector3(e0.x, y, e0.z), Vector3(e1.x, y, e1.z), Vector3(o1.x, y, o1.z),
				Vector3(e0.x, y, e0.z), Vector3(o1.x, y, o1.z), Vector3(o0.x, y, o0.z),
			]), mat)


func _build_center_line() -> void:
	# Solid white line dividing the 2x2 lanes (oncoming | same direction)
	var mat := _neon_mat(Color(1.0, 1.0, 1.0), 2.0)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in range(SEGMENTS + 1):
		var t := float(i) / SEGMENTS * TAU
		var p := _track_point(t)
		var s := _side_vector(t)
		var up := Vector3(0.0, 0.04, 0.0)
		verts.append(p + s * 0.15 + up)
		verts.append(p - s * 0.15 + up)
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
	for i in range(SEGMENTS):
		var a := i * 2
		idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var st := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	st.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st
	add_child(mi)


# ---------- fences ----------

func _build_fences() -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.05, 0.05, 0.08)
	post_mat.metallic = 0.7
	post_mat.roughness = 0.3
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.08, 0.08, 0.12)
	rail_mat.metallic = 0.8
	rail_mat.roughness = 0.25
	var neon_in := _neon_mat(Color(0.0, 0.9, 1.0), 3.0)
	var neon_out := _neon_mat(Color(1.0, 0.1, 0.8), 3.0)

	var pts := []
	for i in range(FENCE_STEPS):
		var t := float(i) / FENCE_STEPS * TAU
		var p := _track_point(t)
		var n := _track_normal(t)
		pts.append([p, n])

	for i in range(FENCE_STEPS):
		var pa: Vector3 = pts[i][0]
		var na: Vector3 = pts[i][1]
		var pb: Vector3 = pts[(i + 1) % FENCE_STEPS][0]
		var nb: Vector3 = pts[(i + 1) % FENCE_STEPS][1]
		for side_i in range(2):
			var side := 1.0 if side_i == 0 else -1.0
			var offset := TRACK_WIDTH * 0.5 + 1.2
			var base_a := pa + na * side * offset
			var base_b := pb + nb * side * offset
			var dir := base_b - base_a
			var len := dir.length()
			var yaw := atan2(dir.x, dir.z)
			var mid := (base_a + base_b) * 0.5
			# Post
			_add_box(self, post_mat, Vector3(0.25, 3.0, 0.25), base_a + Vector3(0.0, 1.5, 0.0))
			# Two rails
			_add_box(self, rail_mat, Vector3(0.12, 0.12, len), mid + Vector3(0.0, 2.4, 0.0), yaw)
			_add_box(self, rail_mat, Vector3(0.12, 0.12, len), mid + Vector3(0.0, 1.4, 0.0), yaw)
			# Neon strip on top of the fence
			var inner := side * na.dot(pa) < 0.0
			_add_box(self, neon_in if inner else neon_out,
				Vector3(0.18, 0.08, len), mid + Vector3(0.0, 3.05, 0.0), yaw)


# ---------- overhead lights ----------

func _build_overhead_lights() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.06, 0.06, 0.1)
	pole_mat.metallic = 0.7
	pole_mat.roughness = 0.3
	var lamp_mat := _neon_mat(Color(0.85, 0.95, 1.0), 5.0)

	for i in range(LAMP_COUNT):
		var t := float(i) / LAMP_COUNT * TAU + 0.2
		var p := _track_point(t)
		var n := _track_normal(t)
		var out := 1.0 if n.dot(p) > 0.0 else -1.0
		var pole_pos := p + n * out * (TRACK_WIDTH * 0.5 + 6.0)
		var pole_h := 12.0
		_add_box(self, pole_mat, Vector3(0.4, pole_h, 0.4), pole_pos + Vector3(0.0, pole_h * 0.5, 0.0))
		var to_track := p - pole_pos
		var yaw := atan2(to_track.x, to_track.z)
		var arm_mid := pole_pos + to_track * 0.5 + Vector3(0.0, pole_h, 0.0)
		_add_box(self, pole_mat, Vector3(0.25, 0.25, to_track.length()), arm_mid, yaw)
		var lamp_pos := pole_pos + to_track + Vector3(0.0, pole_h - 0.3, 0.0)
		_add_box(self, lamp_mat, Vector3(1.4, 0.3, 1.4), lamp_pos, yaw)

		var spot := SpotLight3D.new()
		spot.position = lamp_pos + Vector3(0.0, -0.35, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # point straight down
		spot.spot_angle = 55.0
		spot.spot_range = 45.0
		spot.light_energy = 7.0
		spot.light_color = Color(0.8, 0.9, 1.0)
		spot.shadow_enabled = false
		add_child(spot)


# ---------- sky: stars and moon ----------

func _build_sky() -> void:
	# Stars: one multimesh of tiny unshaded spheres on a big dome
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 1.2
	star_mesh.height = 2.4
	star_mesh.radial_segments = 6
	star_mesh.rings = 4
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(1.0, 1.0, 1.0)

	var mm := MultiMeshInstance3D.new()
	var mmesh := MultiMesh.new()
	mmesh.transform_format = MultiMesh.TRANSFORM_3D
	mmesh.mesh = star_mesh
	var count := 350
	mmesh.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var dir := Vector3(
			rng.randf_range(-1.0, 1.0),
			rng.randf_range(-0.05, 1.0),
			rng.randf_range(-1.0, 1.0)
		).normalized()
		var s := rng.randf_range(0.6, 2.4)
		mmesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), dir * 850.0))
	mm.multimesh = mmesh
	mm.material_override = star_mat
	add_child(mm)

	# Moon
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 45.0
	moon_mesh.height = 90.0
	moon_mesh.radial_segments = 24
	moon_mesh.rings = 16
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.95, 0.93, 0.8)
	var moon := MeshInstance3D.new()
	moon.mesh = moon_mesh
	moon.material_override = moon_mat
	moon.position = Vector3(-450.0, 320.0, -700.0)
	add_child(moon)


# ---------- checkpoints: neon gates at the quadrant lines ----------

func _build_checkpoints() -> void:
	for i in range(CHECKPOINTS):
		var t := float(i) / CHECKPOINTS * TAU
		var p := _track_point(t)
		var tan := _track_tangent(t)
		var side := _side_vector(t)
		var yaw := atan2(tan.x, tan.z)
		# White gate on the start/finish line, cyan gates on the checkpoints
		var mat := _neon_mat(Color(1.0, 1.0, 1.0), 3.0) if i == 0 \
				else _neon_mat(Color(0.0, 0.9, 1.0), 3.0)
		var off := TRACK_WIDTH * 0.5 + 0.6
		_add_box(self, mat, Vector3(0.5, 6.0, 0.5), p + side * off + Vector3(0.0, 3.0, 0.0), yaw)
		_add_box(self, mat, Vector3(0.5, 6.0, 0.5), p - side * off + Vector3(0.0, 3.0, 0.0), yaw)
		_add_box(self, mat, Vector3(TRACK_WIDTH + 2.4, 0.4, 0.4), p + Vector3(0.0, 6.0, 0.0), yaw)


# ---------- flying cars ----------

func _build_car() -> void:
	# Player car: purple/blue neon silhouette, red tail lights, cyan hover glow
	var vert := _neon_mat(Color(0.6, 0.1, 1.0), 2.5)   # purple
	var top := _neon_mat(Color(0.1, 0.3, 1.0), 2.5)    # blue
	var bot := _neon_mat(Color(0.6, 0.1, 1.0), 2.5)    # purple
	car = _make_car(vert, top, bot, Color(1.0, 0.05, 0.1), Color(0.0, 0.9, 1.0), true, true)
	add_child(car)


func _build_ai_cars() -> void:
	# Start grid: rivals spread ahead of the player on the two right lanes
	var specs := [
		{"color": Color(0.25, 1.0, 0.35), "t": 0.9, "speed": 0.19, "lateral": 9.0, "dir": 1},   # green
		{"color": Color(1.0, 0.85, 0.1), "t": 1.6, "speed": 0.24, "lateral": 3.0, "dir": 1},    # yellow
		{"color": Color(0.0, 0.85, 0.8), "t": 2.6, "speed": 0.21, "lateral": 9.0, "dir": 1},    # teal
	]
	for s in specs:
		var col: Color = s["color"]
		var v := _neon_mat(col, 2.5)
		var node := _make_car(v, v, v, col, col)
		add_child(node)
		ai_cars.append({"node": node, "t": s["t"], "speed": s["speed"],
				"lateral": s["lateral"], "dir": s["dir"]})

	# Oncoming traffic driving towards the player on the two left lanes
	var oncoming := [
		{"t": 1.5, "speed": 0.26, "lateral": -3.0},
		{"t": 3.2, "speed": 0.24, "lateral": -9.0},
		{"t": 4.8, "speed": 0.28, "lateral": -3.0},
		{"t": 6.1, "speed": 0.22, "lateral": -9.0},
	]
	var white := _neon_mat(Color(0.9, 0.95, 1.0), 2.5)
	for s in oncoming:
		var node := _make_car(white, white, white,
				Color(1.0, 0.05, 0.1), Color(1.0, 0.6, 0.2))
		add_child(node)
		ai_cars.append({"node": node, "t": s["t"], "speed": s["speed"],
				"lateral": s["lateral"], "dir": -1})


func _make_car(vertical_mat: Material, top_mat: Material, bottom_mat: Material,
		tail_color: Color, glow_color: Color, with_lights: bool = true,
		round_body: bool = false) -> Node3D:
	var c := Node3D.new()

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.01, 0.01, 0.015)
	body_mat.metallic = 1.0
	body_mat.roughness = 0.1
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.albedo_color = Color(0.02, 0.04, 0.08)
	cabin_mat.metallic = 1.0
	cabin_mat.roughness = 0.05
	cabin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Light/thruster placement differs between the boxy sedan and the round hatch
	var hx := 0.7
	var hz := -2.32
	var tz := 2.32
	var thruster := Vector3(1.0, -0.45, 1.45)

	if round_body:
		# Golf-style rounded hatchback: ellipsoid body + cabin, neon rings hugging
		# the curves instead of box edges
		var body_mi := MeshInstance3D.new()
		body_mi.mesh = _sphere_mesh
		body_mi.material_override = body_mat
		body_mi.scale = Vector3(1.1, 0.45, 2.3)
		c.add_child(body_mi)
		var cabin_mi := MeshInstance3D.new()
		cabin_mi.mesh = _sphere_mesh
		cabin_mi.material_override = cabin_mat
		cabin_mi.scale = Vector3(0.975, 0.35, 1.15)
		cabin_mi.position = Vector3(0.0, 0.72, 0.25)
		c.add_child(cabin_mi)
		_add_ring(c, vertical_mat, Vector3(1.16, 0.25, 2.36), Vector3.ZERO)
		_add_ring(c, bottom_mat, Vector3(0.95, 0.25, 1.95), Vector3(0.0, -0.25, 0.0))
		_add_ring(c, top_mat, Vector3(1.03, 0.25, 1.21), Vector3(0.0, 0.72, 0.25))
		hx = 0.5
		hz = -2.05
		tz = 2.05
		thruster = Vector3(0.8, -0.5, 1.2)
	else:
		# Boxy old-Volvo-sedan body: low slab plus an upright greenhouse on top
		var body_size := Vector3(2.2, 0.75, 4.6)
		_add_box(c, body_mat, body_size, Vector3.ZERO)
		var cabin_size := Vector3(1.95, 0.7, 2.3)
		var cabin_center := Vector3(0.0, body_size.y * 0.5 + cabin_size.y * 0.5, 0.15)
		_add_box(c, cabin_mat, cabin_size, cabin_center)
		# Thin neon silhouette outline so the car stays visible on the track
		_add_outline(c, body_size, vertical_mat, top_mat, bottom_mat)
		_add_outline(c, cabin_size, vertical_mat, top_mat, bottom_mat, cabin_center)

	# White headlights at the front (-Z)
	var head_mat := _neon_mat(Color(0.9, 0.95, 1.0), 6.0)
	_add_box(c, head_mat, Vector3(0.5, 0.15, 0.1), Vector3(-hx, 0.15, hz))
	_add_box(c, head_mat, Vector3(0.5, 0.15, 0.1), Vector3(hx, 0.15, hz))

	# Neon tail lights (rear is +Z since the car flies along its -Z axis)
	var tail_mat := _neon_mat(tail_color, 10.0)
	_add_box(c, tail_mat, Vector3(0.55, 0.18, 0.12), Vector3(-hx, 0.15, tz))
	_add_box(c, tail_mat, Vector3(0.55, 0.18, 0.12), Vector3(hx, 0.15, tz))
	if with_lights:
		var tail_light := OmniLight3D.new()
		tail_light.position = Vector3(0.0, 0.2, 2.9)
		tail_light.light_color = tail_color
		tail_light.light_energy = 3.0
		tail_light.omni_range = 9.0
		c.add_child(tail_light)

	# Magnetic thruster lights where the wheels would have been:
	# glowing discs under the four corners
	var thruster_mat := _neon_mat(glow_color, 6.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = _cyl_mesh
			mi.material_override = thruster_mat
			mi.position = Vector3(sx * thruster.x, thruster.y, sz * thruster.z)
			c.add_child(mi)

	# Hover glow underneath
	if with_lights:
		var under_light := OmniLight3D.new()
		under_light.position = Vector3(0.0, -0.8, 0.0)
		under_light.light_color = glow_color
		under_light.light_energy = 4.0
		under_light.omni_range = 10.0
		c.add_child(under_light)

	return c


func _add_ring(parent: Node, mat: Material, scale: Vector3, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _torus_mesh
	mi.material_override = mat
	mi.scale = scale
	mi.position = pos
	parent.add_child(mi)


func _add_outline(parent: Node, size: Vector3,
		vertical_mat: Material, top_mat: Material, bottom_mat: Material,
		center: Vector3 = Vector3.ZERO) -> void:
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var hd := size.z * 0.5
	var t := OUTLINE_THICK
	# 4 vertical edges
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box(parent, vertical_mat, Vector3(t, size.y, t), center + Vector3(sx * hw, 0.0, sz * hd))
	# Top ring (2 along x, 2 along z)
	_add_box(parent, top_mat, Vector3(size.x, t, t), center + Vector3(0.0, hh, -hd))
	_add_box(parent, top_mat, Vector3(size.x, t, t), center + Vector3(0.0, hh, hd))
	_add_box(parent, top_mat, Vector3(t, t, size.z), center + Vector3(-hw, hh, 0.0))
	_add_box(parent, top_mat, Vector3(t, t, size.z), center + Vector3(hw, hh, 0.0))
	# Bottom ring
	_add_box(parent, bottom_mat, Vector3(size.x, t, t), center + Vector3(0.0, -hh, -hd))
	_add_box(parent, bottom_mat, Vector3(size.x, t, t), center + Vector3(0.0, -hh, hd))
	_add_box(parent, bottom_mat, Vector3(t, t, size.z), center + Vector3(-hw, -hh, 0.0))
	_add_box(parent, bottom_mat, Vector3(t, t, size.z), center + Vector3(hw, -hh, 0.0))


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 2500.0
	add_child(camera)
	camera.make_current()


# ---------- HUD ----------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 28)
	hud_label.add_theme_color_override("font_color", Color(0.8, 0.95, 1.0))
	hud_label.position = Vector2(24.0, 16.0)
	layer.add_child(hud_label)

	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.9))
	hint_label.position = Vector2(24.0,
			get_viewport().get_visible_rect().size.y - 40.0)
	hint_label.text = "W/S throttle & brake  ·  A/D steer  ·  dodge the traffic  ·  ESC menu"
	layer.add_child(hint_label)

	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 44)
	end_label.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0))
	end_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_label.visible = false
	layer.add_child(end_label)


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


func _show_finish() -> void:
	end_label.text = "LEVEL COMPLETE!\nTIME %.2f s\nPress ESC for the menu" % race_time
	end_label.visible = true


# ---------- per-frame: car flies the track, camera follows ----------

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
		return

	var now := Time.get_ticks_msec() / 1000.0

	var steer := 0.0
	if not finished:
		race_time += delta
		# Throttle / brake / drag
		var accel := -DRAG
		if _key(KEY_W) or _key(KEY_UP):
			accel += ACCEL
		elif _key(KEY_S) or _key(KEY_DOWN):
			accel -= BRAKE
		player_speed += accel * delta
		if stumble > 0.0:
			stumble -= delta
			player_speed = minf(player_speed, SPEED_MIN)
		player_speed = clampf(player_speed, SPEED_MIN, SPEED_MAX)
		# Steer sideways across the lanes
		if _key(KEY_A) or _key(KEY_LEFT):
			steer -= 1.0
		if _key(KEY_D) or _key(KEY_RIGHT):
			steer += 1.0
		player_lateral = clampf(player_lateral + steer * LATERAL_SPEED * delta,
				-LATERAL_LIMIT, LATERAL_LIMIT)
		car_t += delta * player_speed
		# Laps and checkpoints
		laps_done = int(car_t / TAU)
		cp_now = int(fmod(car_t, TAU) / (TAU / CHECKPOINTS))
		if laps_done >= LAPS_TOTAL:
			finished = true
			_show_finish()
	else:
		# Coast to a stop after the finish
		player_speed = maxf(player_speed - 0.3 * delta, 0.0)
		car_t += delta * player_speed

	var p := _track_point(car_t)
	var tan := _track_tangent(car_t)
	var side := _side_vector(car_t)
	var hover := 1.1 + sin(now * 2.0) * 0.25
	car.position = p + side * player_lateral + Vector3(0.0, hover, 0.0)
	# Face travel direction (car's nose is -Z), slight yaw while steering
	car.rotation = Vector3(0.0, atan2(tan.x, tan.z) + PI + steer * 0.15, 0.0)

	# Bump traffic: hitting a car briefly kills speed so dodging matters
	if not finished and stumble <= 0.0:
		for c in ai_cars:
			var node: Node3D = c["node"]
			if car.position.distance_to(node.position) < HIT_RADIUS:
				stumble = 0.9
				break

	# AI cars and oncoming traffic loop the track in their own lane/speed/dir
	for c in ai_cars:
		c["t"] += delta * c["speed"] * c["dir"]
		var t: float = c["t"]
		var ap := _track_point(t)
		var aside := _side_vector(t)
		var a_hover := 1.1 + sin(now * 2.0 + t) * 0.25
		c["node"].position = ap + aside * c["lateral"] + Vector3(0.0, a_hover, 0.0)
		var f: Vector3 = _track_tangent(t) * c["dir"]
		c["node"].rotation = Vector3(0.0, atan2(f.x, f.z) + PI, 0.0)

	# Low, close arcade chase cam so the player car sits big and low in frame
	var cam_pos := car.position - tan * 7.5 + Vector3(0.0, 2.6, 0.0)
	camera.position = camera.position.lerp(cam_pos, 1.0 - exp(-4.0 * delta))
	camera.look_at(car.position + Vector3(0.0, 1.0, 0.0), Vector3.UP)

	# HUD
	hud_label.text = "TIME %6.2f   LAP %d/%d   CP %d/%d" % [
		race_time, mini(laps_done + 1, LAPS_TOTAL), LAPS_TOTAL, cp_now + 1, CHECKPOINTS]