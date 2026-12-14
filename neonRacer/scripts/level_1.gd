extends Node3D

# --- Track shape (oval) ---
const TRACK_A := 60.0          # half-width (x)
const TRACK_B := 40.0          # half-depth (z)
const TRACK_WIDTH := 14.0
const SEGMENTS := 128
const FENCE_STEPS := 48
const LAMP_COUNT := 8

var camera: Camera3D
var car: Node3D
var car_t := 0.0
const CAR_SPEED := 0.22        # radians of track parameter per second

var _box_mesh: BoxMesh


func _ready() -> void:
	_box_mesh = BoxMesh.new() # unit cube, scaled per instance
	_setup_environment()
	_build_ground()
	_build_track()
	_build_neon_edges()
	_build_center_dashes()
	_build_fences()
	_build_overhead_lights()
	_build_sky()
	_build_car()
	_setup_camera()
	_disable_shadows(self)


# ---------- helpers ----------

func _track_point(t: float) -> Vector3:
	return Vector3(cos(t) * TRACK_A, 0.0, sin(t) * TRACK_B)


func _track_tangent(t: float) -> Vector3:
	return Vector3(-sin(t) * TRACK_A, 0.0, cos(t) * TRACK_B).normalized()


func _track_normal(t: float) -> Vector3:
	var tan := _track_tangent(t)
	return Vector3(tan.z, 0.0, -tan.x)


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


func _build_center_dashes() -> void:
	var mat := _neon_mat(Color(0.7, 0.9, 1.0), 1.5)
	for i in range(0, SEGMENTS, 4):
		var t := float(i) / SEGMENTS * TAU
		var c := _track_point(t)
		var d := _track_tangent(t)
		var side := Vector3(d.z, 0.0, -d.x) * 0.25
		var fwd := d * 1.2
		var y := 0.03
		_make_quad_mesh(PackedVector3Array([
			Vector3(c.x - fwd.x + side.x, y, c.z - fwd.z + side.z),
			Vector3(c.x + fwd.x + side.x, y, c.z + fwd.z + side.z),
			Vector3(c.x + fwd.x - side.x, y, c.z + fwd.z - side.z),
			Vector3(c.x - fwd.x + side.x, y, c.z - fwd.z + side.z),
			Vector3(c.x + fwd.x - side.x, y, c.z + fwd.z - side.z),
			Vector3(c.x - fwd.x - side.x, y, c.z - fwd.z - side.z),
		]), mat)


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


# ---------- flying car ----------

func _build_car() -> void:
	car = Node3D.new()
	add_child(car)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.01, 0.01, 0.015)
	body_mat.metallic = 0.9
	body_mat.roughness = 0.18

	var body := _add_box(car, body_mat, Vector3(2.2, 0.55, 4.6), Vector3.ZERO)

	var canopy_mat := StandardMaterial3D.new()
	canopy_mat.albedo_color = Color(0.02, 0.04, 0.08)
	canopy_mat.metallic = 1.0
	canopy_mat.roughness = 0.05
	_add_box(car, canopy_mat, Vector3(1.5, 0.45, 2.0), Vector3(0.0, 0.45, -0.3))

	# Neon tail lights (rear is +Z since the car flies along its -Z axis)
	var tail_mat := _neon_mat(Color(1.0, 0.05, 0.1), 10.0)
	_add_box(car, tail_mat, Vector3(0.55, 0.18, 0.12), Vector3(-0.7, 0.05, 2.32))
	_add_box(car, tail_mat, Vector3(0.55, 0.18, 0.12), Vector3(0.7, 0.05, 2.32))
	var tail_light := OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.2, 2.9)
	tail_light.light_color = Color(1.0, 0.1, 0.15)
	tail_light.light_energy = 3.0
	tail_light.omni_range = 9.0
	car.add_child(tail_light)

	# Cyan hover glow underneath
	var under_mat := _neon_mat(Color(0.0, 0.9, 1.0), 3.0)
	_add_box(car, under_mat, Vector3(1.8, 0.06, 3.6), Vector3(0.0, -0.3, 0.0))
	var under_light := OmniLight3D.new()
	under_light.position = Vector3(0.0, -0.7, 0.0)
	under_light.light_color = Color(0.0, 0.9, 1.0)
	under_light.light_energy = 4.0
	under_light.omni_range = 10.0
	car.add_child(under_light)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 2500.0
	add_child(camera)
	camera.make_current()


# ---------- per-frame: car flies the track, camera follows ----------

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
		return

	car_t += delta * CAR_SPEED
	var p := _track_point(car_t)
	var tan := _track_tangent(car_t)
	var hover := 5.5 + sin(Time.get_ticks_msec() / 1000.0 * 2.0) * 0.4
	car.position = Vector3(p.x, hover, p.z)
	# Face travel direction (car's nose is -Z)
	car.rotation = Vector3(0.0, atan2(tan.x, tan.z) + PI, 0.0)

	var cam_pos := car.position - tan * 16.0 + Vector3(0.0, 7.0, 0.0)
	camera.position = camera.position.lerp(cam_pos, 1.0 - exp(-4.0 * delta))
	camera.look_at(car.position + Vector3(0.0, 1.0, 0.0), Vector3.UP)