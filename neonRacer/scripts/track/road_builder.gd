extends RefCounted
# Builds the road along a TrackPath: driving surface, neon edge strips
# (magenta left, cyan right), solid white centre line, dashed lane dividers,
# dark verges beyond the edges and embankment walls down to the ground (so hills
# look like raised road, not a floating ribbon).
# The road is cut into chunks: smaller meshes cull better and each chunk is
# only lit by the lamps near it.
#   RoadBuilder.build(parent, track, ground_y)

const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const CHUNK := 80.0       # road length per mesh chunk
const STEP := 2.0         # mesh resolution along the road
const EDGE_W := 0.6       # neon edge strip width
const VERGE := 8.0        # flat verge beyond the edge (fences and lamps stand on it)
const DASH_EVERY := 8.0   # lane divider dash spacing...
const DASH_LEN := 2.4     # ...and length


static func build(parent: Node3D, track: TrackPath, ground_y: float) -> void:
	var hw := TrackPath.HALF_WIDTH
	var outer := hw + EDGE_W + VERGE
	var road := Neon.solid(Color(0.02, 0.02, 0.05), 0.85, 0.12)
	var verge := Neon.solid(Color(0.012, 0.012, 0.025), 0.6, 0.35)
	var left_edge := Neon.mat(Color(1.0, 0.1, 0.8), 4.0)
	var right_edge := Neon.mat(Color(0.0, 0.9, 1.0), 4.0)
	var centre := Neon.mat(Color(1.0, 1.0, 1.0), 2.0)
	var dash := Neon.mat(Color(1.0, 1.0, 1.0), 1.5)

	var s0 := 0.0
	while s0 < track.length - 0.01:
		var s1 := minf(s0 + CHUNK, track.length)
		var tools := {}
		_strip(tools, road, track, s0, s1, -hw, hw, 0.0)
		_strip(tools, left_edge, track, s0, s1, -hw - EDGE_W, -hw, 0.05)
		_strip(tools, right_edge, track, s0, s1, hw, hw + EDGE_W, 0.05)
		_strip(tools, centre, track, s0, s1, -0.15, 0.15, 0.04)
		_strip(tools, verge, track, s0, s1, -outer, -hw - EDGE_W, 0.0)
		_strip(tools, verge, track, s0, s1, hw + EDGE_W, outer, 0.0)
		_wall(tools, verge, track, s0, s1, -outer, ground_y)
		_wall(tools, verge, track, s0, s1, outer, ground_y)
		# Dashed dividers between the two lanes of each direction
		var d := ceilf(s0 / DASH_EVERY) * DASH_EVERY
		while d < s1:
			var de := minf(d + DASH_LEN, track.length)
			for line in [-6.0, 6.0]:
				_strip(tools, dash, track, d, de, line - 0.15, line + 0.15, 0.03)
			d += DASH_EVERY
		var chunk := Node3D.new()
		chunk.name = "RoadChunk%d" % int(s0)
		parent.add_child(chunk)
		Neon.commit(chunk, tools, false)
		s0 = s1


static func _strip(tools: Dictionary, material: Material, track: TrackPath,
		s0: float, s1: float, lat_a: float, lat_b: float, lift: float) -> void:
	# A flat band between two lateral offsets, following the road
	var st := Neon.tool(tools, material)
	var up := Vector3(0.0, lift, 0.0)
	var steps := maxi(1, ceili((s1 - s0) / STEP))
	for i in range(steps):
		var a := lerpf(s0, s1, float(i) / steps)
		var b := lerpf(s0, s1, float(i + 1) / steps)
		var p0 := track.position(a, lat_a) + up
		var p1 := track.position(a, lat_b) + up
		var p2 := track.position(b, lat_b) + up
		var p3 := track.position(b, lat_a) + up
		st.set_normal(Vector3.UP)
		for p in [p0, p1, p2, p0, p2, p3]:
			st.add_vertex(p)


static func _wall(tools: Dictionary, material: Material, track: TrackPath,
		s0: float, s1: float, lateral: float, ground_y: float) -> void:
	# Embankment side from the verge edge straight down to the ground
	var st := Neon.tool(tools, material)
	var steps := maxi(1, ceili((s1 - s0) / STEP))
	for i in range(steps):
		var a := lerpf(s0, s1, float(i) / steps)
		var b := lerpf(s0, s1, float(i + 1) / steps)
		var ta := track.position(a, lateral)
		var tb := track.position(b, lateral)
		var ba := Vector3(ta.x, ground_y, ta.z)
		var bb := Vector3(tb.x, ground_y, tb.z)
		st.set_normal(track.right(a) * signf(lateral))
		for p in [ta, tb, bb, ta, bb, ba]:
			st.add_vertex(p)
