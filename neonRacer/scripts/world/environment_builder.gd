extends RefCounted
# Night-time world around the track: environment (sky gradient, fog, glow),
# a dark glossy ground plane under the whole track, and a dome of stars plus a
# moon. The sky node is returned so the race can keep it centred on the camera
# (the track is long, so a fixed dome would be left behind).
#   var sky := EnvironmentBuilder.build(parent, track)

const TrackPath = preload("res://scripts/track/track_path.gd")

const STAR_COUNT := 350
const STAR_RADIUS := 850.0


static func ground_y(track: TrackPath) -> float:
	# Ground sits just below the lowest point of the road
	return track.bounds().position.y - 0.3


static func build(parent: Node3D, track: TrackPath) -> Node3D:
	_build_environment(parent)
	_build_ground(parent, track)
	return _build_sky(parent)


static func _build_environment(parent: Node3D) -> void:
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
	parent.add_child(we)


static func _build_ground(parent: Node3D, track: TrackPath) -> void:
	var box := track.bounds()
	var pm := PlaneMesh.new()
	pm.size = Vector2(box.size.x + 3000.0, box.size.z + 3000.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.01, 0.01, 0.02)
	mat.metallic = 0.6
	mat.roughness = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	var centre := box.get_center()
	mi.position = Vector3(centre.x, ground_y(track), centre.z)
	parent.add_child(mi)


static func _build_sky(parent: Node3D) -> Node3D:
	var sky := Node3D.new()
	sky.name = "Sky"
	parent.add_child(sky)

	# Stars: one multimesh of tiny unshaded spheres on a big dome
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 1.2
	star_mesh.height = 2.4
	star_mesh.radial_segments = 6
	star_mesh.rings = 4
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(1.0, 1.0, 1.0)
	var mmesh := MultiMesh.new()
	mmesh.transform_format = MultiMesh.TRANSFORM_3D
	mmesh.mesh = star_mesh
	mmesh.instance_count = STAR_COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(STAR_COUNT):
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.05, 1.0),
				rng.randf_range(-1.0, 1.0)).normalized()
		var size := rng.randf_range(0.6, 2.4)
		mmesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size),
				dir * STAR_RADIUS))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mmesh
	stars.material_override = star_mat
	sky.add_child(stars)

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
	sky.add_child(moon)
	return sky
