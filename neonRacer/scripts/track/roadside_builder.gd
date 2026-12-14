extends RefCounted
# Builds what stands beside the road: fences along both edges (posts, two
# rails and a neon top strip matching the edge colour) and overhead lamp posts
# that alternate sides, each traced in neon with a spotlight on the road.
#   RoadsideBuilder.build(parent, track, lamp_spacing)

const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const FENCE_OFFSET := 13.8   # from the centre line (just outside the neon edge)
const POST_EVERY := 8.0
const RAIL_STEP := 4.0
const CHUNK := 80.0
const LAMP_OFFSET := 18.0
const LAMP_HEIGHT := 12.0
const LAMP_NEON := 0.1       # neon outline thickness on the lamp posts
const LEFT_COLOR := Color(1.0, 0.1, 0.8)    # matches the magenta left edge
const RIGHT_COLOR := Color(0.0, 0.9, 1.0)   # matches the cyan right edge


static func build(parent: Node3D, track: TrackPath, lamp_spacing: float) -> void:
	_build_fences(parent, track)
	_build_lamps(parent, track, lamp_spacing)


static func _build_fences(parent: Node3D, track: TrackPath) -> void:
	var post_mat := Neon.solid(Color(0.05, 0.05, 0.08), 0.7, 0.3)
	var rail_mat := Neon.solid(Color(0.08, 0.08, 0.12), 0.8, 0.25)
	var side_neon := {-1.0: Neon.mat(LEFT_COLOR, 3.0), 1.0: Neon.mat(RIGHT_COLOR, 3.0)}
	var up := Vector3.UP
	var s0 := 0.0
	while s0 < track.length - 0.01:
		var s1 := minf(s0 + CHUNK, track.length)
		var lines := {}
		for side in [-1.0, 1.0]:
			var lat: float = side * FENCE_OFFSET
			var p := ceilf(s0 / POST_EVERY) * POST_EVERY
			while p <= s1:
				var base := track.position(p, lat)
				Neon.segment(lines, post_mat, base, base + up * 3.0, 0.25)
				p += POST_EVERY
			for h in [1.4, 2.4, 3.05]:
				var pts := PackedVector3Array()
				var r := s0
				while r < s1:
					pts.append(track.position(r, lat) + up * h)
					r += RAIL_STEP
				pts.append(track.position(s1, lat) + up * h)
				if h > 3.0:
					Neon.poly(lines, side_neon[side], pts, 0.16)
				else:
					Neon.poly(lines, rail_mat, pts, 0.12)
		var chunk := Node3D.new()
		chunk.name = "FenceChunk%d" % int(s0)
		parent.add_child(chunk)
		Neon.commit(chunk, lines)
		s0 = s1


static func _build_lamps(parent: Node3D, track: TrackPath, spacing: float) -> void:
	var pole_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)
	var lamp_mat := Neon.mat(Color(0.85, 0.95, 1.0), 5.0)
	var rim_mat := Neon.mat(Color(0.85, 0.95, 1.0), 3.0)
	var lines := {}
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(1.4, 0.3, 1.4)
	var side := 1.0
	var s := 60.0
	while s < track.length - 20.0:
		var edge_mat := Neon.mat(RIGHT_COLOR if side > 0.0 else LEFT_COLOR, 2.5)
		var base := track.position(s, side * LAMP_OFFSET)
		var top := base + Vector3(0.0, LAMP_HEIGHT, 0.0)
		var centre := track.point(s)
		var to_road := Vector3(centre.x - base.x, 0.0, centre.z - base.z)
		var lamp_pos := top + to_road + Vector3(0.0, -0.3, 0.0)
		Neon.segment(lines, pole_mat, base, top, 0.4)
		Neon.segment(lines, pole_mat, top, top + to_road, 0.25)

		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.material_override = lamp_mat
		head.position = lamp_pos
		head.rotation.y = track.yaw(s)
		parent.add_child(head)

		# Neon outline: 4 edges up the pole, 4 along the arm, a rim round the head
		var fwd := to_road.normalized()
		var right := fwd.cross(Vector3.UP)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var off: Vector3 = right * sx * 0.22 + fwd * sz * 0.22
				Neon.segment(lines, edge_mat, base + off, top + off + Vector3(0.0, 0.13, 0.0), LAMP_NEON)
				var aoff: Vector3 = right * sx * 0.14 + Vector3(0.0, sz * 0.14, 0.0)
				Neon.segment(lines, edge_mat, top + aoff, top + to_road + aoff, LAMP_NEON)
		var rim := PackedVector3Array()
		for k in range(5):
			var a := PI * 0.25 + PI * 0.5 * k
			rim.append(lamp_pos + (right * cos(a) + fwd * sin(a)) * 1.06)
		Neon.poly(lines, rim_mat, rim, LAMP_NEON)

		var spot := SpotLight3D.new()
		spot.position = lamp_pos + Vector3(0.0, -0.35, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)  # straight down
		spot.spot_angle = 55.0
		spot.spot_range = 45.0
		spot.light_energy = 7.0
		spot.light_color = Color(0.8, 0.9, 1.0)
		spot.shadow_enabled = false
		parent.add_child(spot)

		side = -side
		s += spacing
	Neon.commit(parent, lines)
