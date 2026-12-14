extends Node3D

const CarBuilder = preload("res://scripts/car_builder.gd")
const GameSettings = preload("res://scripts/game_settings.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")

# --- Track shape (oval) ---
const TRACK_A := 60.0          # half-width (x)
const TRACK_B := 40.0          # half-depth (z)
const TRACK_WIDTH := 24.0      # 4 lanes, 2 per direction
const SEGMENTS := 128
const FENCE_STEPS := 48
const LAMP_COUNT := 8
const LAMP_NEON := 0.1         # thickness of the neon outline on the lamp posts

const PLAYER_LATERAL := 3.0    # player starts in the right inner lane

# Driving (world units per second; one lap of the oval is ~320 units)
const SPEED_MIN := 8.0
const SPEED_START := 16.0
const SPEED_MAX := 46.0
const SPEED_BOOST := 66.0
const ACCEL := 26.0            # throttle at low speed, tapering off near top speed
const BRAKE := 50.0
const DRAG := 5.0
const STEER_SPEED := 20.0      # top sideways speed across the lanes
const STEER_RESPONSE := 90.0   # how fast sideways speed builds up
const GRIP := 8.0              # how fast sideways speed dies off when centred
const DRIFT_CHARGE_MIN := 0.5  # seconds of drifting needed to earn a boost
const BOOST_TIME := 1.4
const SPEED_NITRO := 84.0      # nitro top speed (~450 km/h)
const NITRO_TIME := 2.2
const NITRO_MAX := 3           # nitro charges you can carry
# Nitro stars (track t, lateral lane): few and placed just before the gentler
# sides of the oval, two of them in the oncoming lanes, so grabbing and timing
# nitro is a choice rather than a given
const NITRO_SPOTS := [Vector2(1.0, 9.0), Vector2(2.5, -3.0), Vector2(4.3, -9.0)]
const NITRO_RESPAWN := 25.0    # seconds before a collected star comes back (~3 laps)
const NITRO_PICK_ALONG := 3.0
const NITRO_PICK_ACROSS := 2.2
const SPEED_LINE_COUNT := 110
const SPEED_LINE_REACH := 90.0 # how far down the track the nitro speed lines start
const LATERAL_LIMIT := 10.0    # stay inside the 4-lane surface (walls bounce you)
const HIT_ALONG := 4.8         # bump box against traffic: along the track...
const HIT_ACROSS := 2.1        # ...and across it

# Race rules
const LAPS_TOTAL := 3
const CHECKPOINTS := 4

var camera: Camera3D
var car: Node3D
var car_t := 0.0
var player_speed := SPEED_START
var player_lateral := PLAYER_LATERAL
var lat_vel := 0.0             # sideways speed across the lanes
var drifting := false
var drift_charge := 0.0
var boost_timer := 0.0
var hit_cooldown := 0.0
var shake := 0.0
var car_yaw := 0.0             # smoothed visual yaw/roll/pitch offsets
var car_roll := 0.0
var car_pitch := 0.0
var player_thrusters: StandardMaterial3D
var nitro_count := 0
var nitro_timer := 0.0
var nitro_stars: Array = []    # each entry: {node, t, lateral, respawn, phase}
var speed_lines: MultiMeshInstance3D
var speed_line_data: Array = []  # per dash: (distance ahead, lateral, height)
var speed_line_amount := 0.0
var cam_offset := Vector3.ZERO  # smoothed camera offset from the car
var race_time := 0.0
var laps_done := 0
var cp_now := 0
var finished := false
var ai_cars: Array = []  # each entry: see _ai_entry()

# HUD
var hud_label: Label
var hint_label: Label
var end_label: Label
var touch: Control              # on-screen controls in mobile mode, else null

var _box_mesh: BoxMesh


func _ready() -> void:
	GameSettings.ensure_input_actions()
	_box_mesh = BoxMesh.new() # unit cube, scaled per instance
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
	_build_nitro_stars()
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
	# Neon outlines so the posts read against the night sky; the posts all stand
	# outside the track, so they match the magenta outer edge strip
	var edge_mat := _neon_mat(Color(1.0, 0.1, 0.8), 2.5)
	var rim_mat := _neon_mat(Color(0.85, 0.95, 1.0), 3.0)
	var lines := {}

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

		# Outline: 4 edges up the pole, 4 along the arm, a rim round the lamp head
		var fwd := to_track.normalized()
		var right := fwd.cross(Vector3.UP)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var off: Vector3 = right * sx * 0.22 + fwd * sz * 0.22
				CarBuilder.neon_poly(lines, edge_mat, PackedVector3Array([
					pole_pos + off, pole_pos + off + Vector3(0.0, pole_h + 0.13, 0.0)]), LAMP_NEON)
				var aoff: Vector3 = right * sx * 0.14 + Vector3(0.0, pole_h + sz * 0.14, 0.0)
				CarBuilder.neon_poly(lines, edge_mat, PackedVector3Array([
					pole_pos + aoff, pole_pos + to_track + aoff]), LAMP_NEON)
		var rim := PackedVector3Array()
		for k in range(5):
			var a := PI * 0.25 + PI * 0.5 * k
			rim.append(lamp_pos + (right * cos(a) + fwd * sin(a)) * 1.06)
		CarBuilder.neon_poly(lines, rim_mat, rim, LAMP_NEON)

		var spot := SpotLight3D.new()
		spot.position = lamp_pos + Vector3(0.0, -0.35, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # point straight down
		spot.spot_angle = 55.0
		spot.spot_range = 45.0
		spot.light_energy = 7.0
		spot.light_color = Color(0.8, 0.9, 1.0)
		spot.shadow_enabled = false
		add_child(spot)

	CarBuilder.commit_lines(self, lines)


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
	# Player car: Bolt/Golf hot hatch, purple/blue neon, red tail lights, cyan thrusters
	var vert := _neon_mat(Color(0.6, 0.1, 1.0), 2.5)   # purple
	var top := _neon_mat(Color(0.1, 0.3, 1.0), 2.5)    # blue
	var bot := _neon_mat(Color(0.6, 0.1, 1.0), 2.5)    # purple
	car = CarBuilder.make_car(CarBuilder.SHAPE_HATCH, vert, top, bot,
			Color(1.0, 0.05, 0.1), Color(0.0, 0.9, 1.0))
	player_thrusters = car.get_meta("thrusters")
	add_child(car)


func _build_ai_cars() -> void:
	# Rivals: Model S-style sedans spread ahead of the player on the two right lanes
	var rivals := [
		{"color": Color(0.25, 1.0, 0.35), "t": 0.9, "v": 38.0, "lateral": 9.0},   # green
		{"color": Color(1.0, 0.85, 0.1), "t": 1.6, "v": 41.0, "lateral": 3.0},    # yellow
		{"color": Color(0.0, 0.85, 0.8), "t": 2.6, "v": 36.0, "lateral": 9.0},    # teal
	]
	for s in rivals:
		var col: Color = s["color"]
		var mat := _neon_mat(col, 2.5)
		var node := CarBuilder.make_car(CarBuilder.SHAPE_SEDAN, mat, mat, mat, col, col)
		add_child(node)
		ai_cars.append(_ai_entry(node, s["t"], s["v"], s["lateral"], 1, [3.0, 9.0]))

	# Oncoming traffic driving towards the player on the two left lanes
	var oncoming := [
		{"t": 1.5, "v": 24.0, "lateral": -3.0},
		{"t": 3.2, "v": 22.0, "lateral": -9.0},
		{"t": 4.8, "v": 26.0, "lateral": -3.0},
		{"t": 6.1, "v": 21.0, "lateral": -9.0},
	]
	var white := _neon_mat(Color(0.9, 0.95, 1.0), 2.5)
	for s in oncoming:
		var node := CarBuilder.make_car(CarBuilder.SHAPE_SEDAN, white, white, white,
				Color(1.0, 0.05, 0.1), Color(1.0, 0.6, 0.2))
		add_child(node)
		ai_cars.append(_ai_entry(node, s["t"], s["v"], s["lateral"], -1, [-3.0, -9.0]))


func _ai_entry(node: Node3D, t: float, v: float, lateral: float, dir: int,
		lanes: Array) -> Dictionary:
	return {
		"node": node, "t": t, "v": v, "base_v": v, "dir": dir, "lanes": lanes,
		"lateral": lateral, "target_lat": lateral, "lat_vel": 0.0,
		"change_timer": randf_range(2.0, 6.0), "yaw": 0.0, "roll": 0.0,
		"phase": randf() * TAU,
	}


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.far = 2500.0
	add_child(camera)
	camera.make_current()

	_build_speed_lines()


# ---------- nitro stars ----------

func _build_nitro_stars() -> void:
	# A few spinning gold stars at fixed spots (see NITRO_SPOTS)
	var mesh := _make_star_mesh(1.0, 0.42, 0.22)
	var mat := _neon_mat(Color(1.0, 0.75, 0.1), 5.0)
	for spot in NITRO_SPOTS:
		var t: float = spot.x
		var lateral: float = spot.y
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.scale = Vector3.ONE * 0.85
		add_child(mi)
		nitro_stars.append({"node": mi, "t": t, "lateral": lateral, "respawn": 0.0,
				"phase": randf() * TAU})


func _make_star_mesh(outer: float, inner: float, depth: float) -> ArrayMesh:
	# Flat 5-point star extruded along Z (faces the travel direction)
	var pts := PackedVector2Array()
	for k in range(10):
		var r := outer if k % 2 == 0 else inner
		var a := PI * 0.5 + TAU * float(k) / 10.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth * 0.5
	for k in range(10):
		var a := pts[k]
		var b := pts[(k + 1) % 10]
		var fa := Vector3(a.x, a.y, hz)
		var fb := Vector3(b.x, b.y, hz)
		var ba := Vector3(a.x, a.y, -hz)
		var bb := Vector3(b.x, b.y, -hz)
		# front and back fans around the centre, then the side wall
		st.add_vertex(Vector3(0.0, 0.0, hz)); st.add_vertex(fb); st.add_vertex(fa)
		st.add_vertex(Vector3(0.0, 0.0, -hz)); st.add_vertex(ba); st.add_vertex(bb)
		st.add_vertex(fa); st.add_vertex(fb); st.add_vertex(bb)
		st.add_vertex(fa); st.add_vertex(bb); st.add_vertex(ba)
	st.generate_normals()
	return st.commit()


func _update_nitro_stars(delta: float, now: float) -> void:
	var tan := _track_tangent(car_t)
	var side := _side_vector(car_t)
	for s in nitro_stars:
		var node: MeshInstance3D = s["node"]
		if s["respawn"] > 0.0:
			s["respawn"] -= delta
			node.visible = s["respawn"] <= 0.0
			continue
		var t: float = s["t"]
		var bob := sin(now * 3.0 + float(s["phase"])) * 0.25
		node.position = _track_point(t) + _side_vector(t) * float(s["lateral"]) \
				+ Vector3(0.0, 1.5 + bob, 0.0)
		node.rotation = Vector3(0.0, now * 3.0 + float(s["phase"]), 0.0)
		# Pick up by driving through it
		if finished:
			continue
		var d := node.position - car.position
		if absf(d.dot(tan)) < NITRO_PICK_ALONG and absf(d.dot(side)) < NITRO_PICK_ACROSS:
			node.visible = false
			s["respawn"] = NITRO_RESPAWN
			if nitro_count < NITRO_MAX:
				nitro_count += 1
			shake = maxf(shake, 0.12)


# ---------- nitro speed lines ----------
# World-space streaks laid along the track ahead of the player, so they bend
# with the curve and rush toward the camera. Only shown while nitro burns.

func _build_speed_lines() -> void:
	var dash := BoxMesh.new()
	dash.size = Vector3(0.04, 0.04, 1.0)  # stretched along Z per instance
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash
	mm.instance_count = SPEED_LINE_COUNT
	mm.visible_instance_count = 0
	speed_lines = MultiMeshInstance3D.new()
	speed_lines.multimesh = mm
	speed_lines.material_override = _neon_mat(Color(0.55, 0.85, 1.0), 2.5)
	add_child(speed_lines)
	for i in range(SPEED_LINE_COUNT):
		speed_line_data.append(_new_speed_line(randf_range(-4.0, SPEED_LINE_REACH)))


func _new_speed_line(ahead: float) -> Vector3:
	# x = distance ahead of the player along the track, y = lateral, z = height;
	# kept clear of the car itself so lines stream around it
	var lateral := player_lateral + (1.0 if randf() < 0.5 else -1.0) * randf_range(2.6, 15.0)
	return Vector3(ahead, lateral, randf_range(0.3, 5.5))


func _update_speed_lines(delta: float) -> void:
	# Fade in/out by how many dashes are visible
	var target := 1.0 if nitro_timer > 0.0 else 0.0
	speed_line_amount = move_toward(speed_line_amount, target, delta * 3.0)
	var mm := speed_lines.multimesh
	mm.visible_instance_count = int(speed_line_amount * SPEED_LINE_COUNT)
	if mm.visible_instance_count == 0:
		return
	var rush := player_speed * 0.9 + 40.0  # how fast the dashes flow past
	var length := 2.0 + player_speed * 0.08
	var base_speed := _track_speed(car_t)
	for i in range(SPEED_LINE_COUNT):
		var l: Vector3 = speed_line_data[i]
		l.x -= rush * delta
		if l.x < -6.0:
			l = _new_speed_line(randf_range(SPEED_LINE_REACH * 0.5, SPEED_LINE_REACH))
		speed_line_data[i] = l
		var t := car_t + l.x / base_speed
		var tan := _track_tangent(t)
		var pos := _track_point(t) + _side_vector(t) * l.y + Vector3(0.0, l.z, 0.0)
		var basis := Basis.looking_at(tan, Vector3.UP).scaled(Vector3(1.0, 1.0, length))
		mm.set_instance_transform(i, Transform3D(basis, pos))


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
	hint_label.text = "W/S throttle & brake  ·  A/D steer  ·  SPACE+steer drift  ·  E nitro (grab gold stars)  ·  ESC menu"
	layer.add_child(hint_label)

	# Mobile mode: on-screen touch buttons replace the keyboard hint
	if GameSettings.mobile_mode:
		hint_label.visible = false
		touch = TouchControls.new()
		layer.add_child(touch)

	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 44)
	end_label.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0))
	end_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_label.visible = false
	layer.add_child(end_label)


func _notification(what: int) -> void:
	# Android back button returns to the start screen
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_to_menu()


func _go_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/start_screen.tscn")


func _show_finish() -> void:
	var how := "Tap II" if touch else "Press ESC"
	end_label.text = "LEVEL COMPLETE!\nTIME %.2f s\n%s for the menu" % [race_time, how]
	end_label.visible = true


func _track_speed(t: float) -> float:
	# World units travelled per radian of track parameter at t
	return Vector2(sin(t) * TRACK_A, cos(t) * TRACK_B).length()


# ---------- per-frame: driving, traffic, camera ----------

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		_go_to_menu()
		return

	var now := Time.get_ticks_msec() / 1000.0

	var steer := 0.0
	var throttle := 0.0
	if not finished:
		race_time += delta
		if Input.is_action_pressed("accelerate"):
			throttle = 1.0
		elif Input.is_action_pressed("brake"):
			throttle = -1.0
		if Input.is_action_pressed("steer_left"):
			steer -= 1.0
		if Input.is_action_pressed("steer_right"):
			steer += 1.0
		_drive_player(delta, throttle, steer)
	else:
		# Coast to a stop after the finish
		player_speed = maxf(player_speed - 20.0 * delta, 0.0)
		lat_vel = lerpf(lat_vel, 0.0, 1.0 - exp(-GRIP * delta))
		boost_timer = 0.0
		nitro_timer = 0.0
		drifting = false

	car_t += player_speed / _track_speed(car_t) * delta
	player_lateral += lat_vel * delta
	# Walls: bounce back off the track edges instead of sticking to them
	if absf(player_lateral) > LATERAL_LIMIT:
		var wall := signf(player_lateral)
		player_lateral = wall * LATERAL_LIMIT
		if lat_vel * wall > 4.0:
			# Real impact: bounce off with a small speed loss and a jolt
			lat_vel = -lat_vel * 0.5
			player_speed *= 0.92
			shake = maxf(shake, 0.25)
		elif lat_vel * wall > 0.0:
			lat_vel = 0.0  # just leaning on the wall: slide along it

	if not finished:
		laps_done = int(car_t / TAU)
		cp_now = int(fmod(car_t, TAU) / (TAU / CHECKPOINTS))
		if laps_done >= LAPS_TOTAL:
			finished = true
			_show_finish()

	_place_player(delta, now, steer, throttle)
	_check_traffic_hits(delta)
	_update_nitro_stars(delta, now)
	for c in ai_cars:
		_drive_ai(c, delta, now)
	_update_camera(delta)
	_update_speed_lines(delta)

	# HUD
	var extra := "   NITRO %s" % ("★".repeat(nitro_count) + "☆".repeat(NITRO_MAX - nitro_count))
	if nitro_timer > 0.0:
		extra += "   NITRO!!"
	elif boost_timer > 0.0:
		extra += "   BOOST!"
	elif drifting:
		extra += "   DRIFT %s" % ("READY" if drift_charge >= DRIFT_CHARGE_MIN else "...")
	if touch:
		touch.set_badge("nitro", "x%d" % nitro_count)
	hud_label.text = "TIME %6.2f   LAP %d/%d   CP %d/%d   %3d KM/H%s" % [
		race_time, mini(laps_done + 1, LAPS_TOTAL), LAPS_TOTAL, cp_now + 1, CHECKPOINTS,
		int(player_speed * 5.4), extra]


func _drive_player(delta: float, throttle: float, steer: float) -> void:
	# Forward: punchy throttle that tapers off toward top speed
	if throttle > 0.0:
		player_speed += ACCEL * clampf(1.15 - player_speed / SPEED_MAX, 0.15, 1.0) * delta
	elif throttle < 0.0:
		player_speed -= BRAKE * delta
	player_speed -= DRAG * delta
	# Nitro: press E / ENTER / the NITRO button to burn one charge
	if Input.is_action_just_pressed("nitro") and nitro_count > 0 and nitro_timer <= 0.0:
		nitro_count -= 1
		nitro_timer = NITRO_TIME
		shake = maxf(shake, 0.35)
	if nitro_timer > 0.0:
		nitro_timer -= delta
		player_speed = move_toward(player_speed, SPEED_NITRO, 90.0 * delta)
	elif boost_timer > 0.0:
		boost_timer -= delta
		player_speed = move_toward(player_speed, SPEED_BOOST, 70.0 * delta)
	elif player_speed > SPEED_MAX:
		player_speed = move_toward(player_speed, SPEED_MAX, 20.0 * delta)  # bleed off boost
	player_speed = maxf(player_speed, SPEED_MIN)

	# Drift: hold SPACE / SHIFT / the DRIFT button while steering at speed; release for a boost
	var want_drift := Input.is_action_pressed("drift") and steer != 0.0 \
			and player_speed > 20.0
	if want_drift:
		drifting = true
		drift_charge += delta
	elif drifting:
		drifting = false
		if drift_charge >= DRIFT_CHARGE_MIN:
			boost_timer = BOOST_TIME * clampf(drift_charge / 1.2, 0.7, 1.6)
			shake = maxf(shake, 0.2)
		drift_charge = 0.0

	# Sideways: speed builds quickly toward the stick and dies off when
	# centred, so the car carries a little momentum into each lane change
	var speed_n := clampf(player_speed / SPEED_MAX, 0.0, 1.4)
	if steer != 0.0:
		var target := steer * STEER_SPEED * (0.75 + 0.35 * speed_n) * (1.15 if drifting else 1.0)
		var resp := STEER_RESPONSE * (0.55 if drifting else 1.0)
		if signf(target) != signf(lat_vel):
			resp *= 1.6  # counter-steer snaps back quicker
		lat_vel = move_toward(lat_vel, target, resp * delta)
	else:
		lat_vel = lerpf(lat_vel, 0.0, 1.0 - exp(-GRIP * delta))


func _place_player(delta: float, now: float, steer: float, throttle: float) -> void:
	var p := _track_point(car_t)
	var tan := _track_tangent(car_t)
	var side := _side_vector(car_t)
	var hover := 1.1 + sin(now * 2.2) * 0.15
	car.position = p + side * player_lateral + Vector3(0.0, hover, 0.0)

	# Nose follows the actual travel direction (exaggerated for arcade feel),
	# drifting swings the tail out; the body banks into turns and squats/dives
	# on throttle and brake. Car's local +X is the player's right.
	var travel := atan2(lat_vel, maxf(player_speed, 1.0))
	var yaw_target := -(travel * 1.6 + (steer * 0.45 if drifting else 0.0))
	var roll_target := -lat_vel / STEER_SPEED * (0.32 if drifting else 0.2)
	var pitch_target := 0.05 * throttle + (0.06 if boost_timer > 0.0 else 0.0) \
			+ (0.08 if nitro_timer > 0.0 else 0.0)
	car_yaw = lerpf(car_yaw, yaw_target, 1.0 - exp(-10.0 * delta))
	car_roll = lerpf(car_roll, roll_target, 1.0 - exp(-8.0 * delta))
	car_pitch = lerpf(car_pitch, pitch_target, 1.0 - exp(-6.0 * delta))
	car.rotation = Vector3(car_pitch, atan2(tan.x, tan.z) + PI + car_yaw, car_roll)

	# Thrusters flare with speed, pulse while drifting, blaze on boost
	var glow := 4.0 + 4.0 * clampf(player_speed / SPEED_MAX, 0.0, 1.0)
	if drifting:
		glow += 4.0 + sin(now * 30.0) * 3.0
	if boost_timer > 0.0:
		glow += 12.0
	if nitro_timer > 0.0:
		glow += 20.0 + sin(now * 40.0) * 4.0
	player_thrusters.emission_energy_multiplier = glow


func _check_traffic_hits(delta: float) -> void:
	# Bump traffic: a hit shoves you sideways and costs speed, so dodging matters
	hit_cooldown -= delta
	if finished or hit_cooldown > 0.0:
		return
	var tan := _track_tangent(car_t)
	var side := _side_vector(car_t)
	for c in ai_cars:
		var node: Node3D = c["node"]
		var d := node.position - car.position
		var across := d.dot(side)
		if absf(d.dot(tan)) < HIT_ALONG and absf(across) < HIT_ACROSS:
			var away := -signf(across) if across != 0.0 else 1.0
			var oncoming: bool = c["dir"] < 0
			lat_vel = away * 14.0
			c["lat_vel"] = -away * 10.0
			player_speed *= 0.45 if oncoming else 0.7
			boost_timer = 0.0
			nitro_timer = 0.0
			drifting = false
			drift_charge = 0.0
			shake = 0.7 if oncoming else 0.45
			hit_cooldown = 0.6
			break


# ---------- AI driving ----------

func _drive_ai(c: Dictionary, delta: float, now: float) -> void:
	var dir: int = c["dir"]
	var t: float = c["t"]
	var lateral: float = c["lateral"]
	var lane: float = c["target_lat"]
	var target_v: float = c["base_v"]
	if dir > 0:
		# Rubber band: rivals push when the player is ahead and ease off once
		# they have a big lead, so the pack stays close and racy
		var gap := (car_t - t) * 50.0
		target_v += clampf(gap * 0.12, -8.0, 6.0)

	# Something slower ahead in our lane? Pull out and pass, else tuck in behind
	var ahead := _gap_ahead(c, lane)
	if ahead.x < 22.0:
		var other := _other_lane(c)
		if _gap_ahead(c, other).x > 30.0 and _lane_clear_beside(c, other):
			lane = other
			c["change_timer"] = randf_range(3.0, 6.0)
		elif dir > 0:
			target_v = minf(target_v, ahead.y - 2.0)

	# Occasional random lane swaps keep the traffic lively (never right in
	# front of the player)
	c["change_timer"] -= delta
	if c["change_timer"] <= 0.0:
		c["change_timer"] = randf_range(3.0, 7.0)
		var other := _other_lane(c)
		if _gap_ahead(c, other).x > 25.0 and _lane_clear_beside(c, other) \
				and not _player_close_in_lane(c, other):
			lane = other
	c["target_lat"] = lane

	var v: float = move_toward(c["v"], target_v, 18.0 * delta)
	t += dir * v / _track_speed(t) * delta
	# Spring toward the target lane: snappy but smooth
	var want := clampf((lane - lateral) * 3.5, -14.0, 14.0)
	var lv: float = move_toward(c["lat_vel"], want, 45.0 * delta)
	lateral += lv * delta
	c["v"] = v
	c["t"] = t
	c["lateral"] = lateral
	c["lat_vel"] = lv

	var node: Node3D = c["node"]
	var tan := _track_tangent(t)
	var hover := 1.1 + sin(now * 2.2 + float(c["phase"])) * 0.15
	node.position = _track_point(t) + _side_vector(t) * lateral + Vector3(0.0, hover, 0.0)
	# Lean and point the nose into lane changes, like the player car
	var own_lat := lv * dir  # sideways speed in the car's own right-hand frame
	var yaw: float = lerpf(c["yaw"], -atan2(own_lat, maxf(v, 1.0)) * 1.5, 1.0 - exp(-8.0 * delta))
	var roll: float = lerpf(c["roll"], -own_lat / 14.0 * 0.22, 1.0 - exp(-6.0 * delta))
	c["yaw"] = yaw
	c["roll"] = roll
	var f := tan * dir
	node.rotation = Vector3(0.0, atan2(f.x, f.z) + PI + yaw, roll)


func _other_lane(c: Dictionary) -> float:
	var lanes: Array = c["lanes"]
	return lanes[1] if is_equal_approx(float(c["target_lat"]), lanes[0]) else lanes[0]


func _gap_ahead(c: Dictionary, lane: float) -> Vector2:
	# Distance to (and speed of) the nearest same-direction car ahead in `lane`
	var dir: int = c["dir"]
	var t: float = c["t"]
	var best := Vector2(INF, 0.0)
	for o in ai_cars:
		if o == c or o["dir"] != dir:
			continue
		if absf(float(o["lateral"]) - lane) < 3.0 or absf(float(o["target_lat"]) - lane) < 3.0:
			var d := wrapf(float(o["t"]) - t, -PI, PI) * dir * 50.0
			if d > 0.0 and d < best.x:
				best = Vector2(d, o["v"])
	if dir > 0 and absf(player_lateral - lane) < 3.0:
		var d := wrapf(car_t - t, -PI, PI) * 50.0
		if d > 0.0 and d < best.x:
			best = Vector2(d, player_speed)
	return best


func _lane_clear_beside(c: Dictionary, lane: float) -> bool:
	# No same-direction car alongside in the target lane
	var dir: int = c["dir"]
	var t: float = c["t"]
	for o in ai_cars:
		if o == c or o["dir"] != dir:
			continue
		if absf(float(o["lateral"]) - lane) < 3.0 \
				and absf(wrapf(float(o["t"]) - t, -PI, PI) * 50.0) < 8.0:
			return false
	if dir > 0 and absf(player_lateral - lane) < 3.0 \
			and absf(wrapf(car_t - t, -PI, PI) * 50.0) < 8.0:
		return false
	return true


func _player_close_in_lane(c: Dictionary, lane: float) -> bool:
	# Is the player in `lane` and within ~70 units in front of this car?
	var d := wrapf(car_t - float(c["t"]), -PI, PI) * float(c["dir"]) * 50.0
	return absf(player_lateral - lane) < 4.0 and d > -6.0 and d < 70.0


func _update_camera(delta: float) -> void:
	# Low arcade chase cam: pulls back and widens with speed, lags sideways
	# so the car swings in frame, rolls with the bank, shakes on hits
	var tan := _track_tangent(car_t)
	var side := _side_vector(car_t)
	var speed_n := clampf(player_speed / SPEED_MAX, 0.0, 1.5)
	# Smooth the offset from the car (not the world position) so the camera
	# never falls behind at boost speed
	var offset := -tan * (7.0 + speed_n * 1.2) - side * (lat_vel * 0.06) \
			+ Vector3(0.0, 2.5 - speed_n * 0.25, 0.0)
	cam_offset = offset if cam_offset == Vector3.ZERO \
			else cam_offset.lerp(offset, 1.0 - exp(-6.0 * delta))
	camera.position = car.position + cam_offset
	camera.look_at(car.position + tan * 3.0 + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	camera.rotate_object_local(Vector3(0.0, 0.0, 1.0), car_roll * 0.35)

	var fov_target := 68.0 + minf(speed_n, 1.0) * 14.0 + (10.0 if boost_timer > 0.0 else 0.0) \
			+ (18.0 if nitro_timer > 0.0 else 0.0)
	camera.fov = lerpf(camera.fov, fov_target, 1.0 - exp(-4.0 * delta))

	if nitro_timer > 0.0:
		shake = maxf(shake, 0.08)  # constant rumble while nitro burns
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.35
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.25
	shake = maxf(shake - delta * 1.8, 0.0)
