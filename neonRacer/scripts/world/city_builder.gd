extends RefCounted
# City detail props beside the track. The whole world is seeded per level, so
# every level grows a stable, distinctive skyline of buildings, signs and street
# furniture. Details attach to the road pieces ("level parts"): for each piece
# the seed decides whether a detail appears and where it stands, so the same
# level always looks the same while different levels differ.
#
# Each detail type gets its own RNG derived from the level seed (a salt per
# type), so adding a new detail never shifts the ones already placed.
# To add a detail: write a _build_* function and call it from build().
#   CityBuilder.build(parent, track, seed)

const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const NEON_COLORS := [
	Color(1.0, 0.12, 0.8),   # magenta
	Color(0.0, 0.9, 1.0),    # cyan
	Color(0.62, 0.2, 1.0),   # violet
	Color(1.0, 0.6, 0.15),   # amber
	Color(0.25, 1.0, 0.55),  # green
]
const WINDOW_COLOR := Color(1.0, 0.76, 0.42)


static func build(parent: Node3D, track: TrackPath, seed: int) -> void:
	var gy := track.bounds().position.y - 0.3
	var spans := _piece_spans(track)
	_build_buildings(parent, track, _rng(seed, 1), gy, spans)
	_build_billboards(parent, track, _rng(seed, 2), gy, spans)
	_build_chevrons(parent, track, _rng(seed, 3), gy, spans)
	_build_street_furniture(parent, track, _rng(seed, 4), gy, spans)
	_build_power_cables(parent, track, _rng(seed, 5))
	_build_koi(parent, track, _rng(seed, 6))
	# future details plug in here, e.g.:
	#   _build_signs(parent, track, _rng(seed, 7), gy, spans)


static func _rng(seed: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed ^ (salt * 0x9E3779B1)) & 0x7FFFFFFF
	return rng


static func _piece_spans(track: TrackPath) -> Array:
	# [s0, s1] for every road piece long enough to carry a detail
	var spans := []
	var starts := track.piece_starts
	for i in range(starts.size()):
		var s0 := float(starts[i])
		var s1 := float(starts[i + 1]) if i + 1 < starts.size() else track.length
		if s1 - s0 >= 12.0:
			spans.append([s0, s1])
	return spans


# --- detail: giant holographic koi fish floating above the road ------------
static func _build_koi(parent: Node3D, track: TrackPath, rng: RandomNumberGenerator) -> void:
	var lines := {}
	var koi_mat := Neon.mat(Color(1.0, 0.62, 0.2), 2.6)
	var s := rng.randf_range(90.0, 220.0)
	while s < track.length - 70.0:
		if rng.randf() < 0.72:
			_place_koi(parent, track, rng, s, lines, koi_mat)
		s += rng.randf_range(170.0, 340.0)
	Neon.commit(parent, lines)


static func _place_koi(parent: Node3D, track: TrackPath, rng: RandomNumberGenerator,
		s: float, lines: Dictionary, mat: Material) -> void:
	var up := Vector3.UP
	var right := track.right(s)
	var lift := rng.randf_range(9.0, 14.0)
	var L := rng.randf_range(12.0, 20.0)
	var H := L * rng.randf_range(0.34, 0.42)
	var center := track.position(s, 0.0) + up * lift
	# body + forked tail outline (side profile faces the approaching driver)
	var body_profile := [
		Vector2(0.5, 0.0), Vector2(0.3, 0.35), Vector2(0.0, 0.5), Vector2(-0.3, 0.3),
		Vector2(-0.5, 0.12), Vector2(-0.62, 0.32), Vector2(-0.52, 0.0),
		Vector2(-0.62, -0.32), Vector2(-0.5, -0.12), Vector2(-0.3, -0.3),
		Vector2(0.0, -0.5), Vector2(0.3, -0.35), Vector2(0.5, 0.0),
	]
	var body := PackedVector3Array()
	for p in body_profile:
		body.append(center + right * (p.x * L) + up * (p.y * H))
	Neon.poly(lines, mat, body, 0.2)
	# dorsal fin
	var dorsal := PackedVector3Array()
	for p in [Vector2(0.05, 0.5), Vector2(-0.12, 0.8), Vector2(-0.28, 0.42), Vector2(0.05, 0.5)]:
		dorsal.append(center + right * (p.x * L) + up * (p.y * H))
	Neon.poly(lines, mat, dorsal, 0.16)
	# pectoral fin
	var pec := PackedVector3Array()
	for p in [Vector2(0.15, -0.3), Vector2(0.0, -0.62), Vector2(-0.12, -0.35), Vector2(0.15, -0.3)]:
		pec.append(center + right * (p.x * L) + up * (p.y * H))
	Neon.poly(lines, mat, pec, 0.16)
	# eye
	var eye_center := center + right * (0.34 * L) + up * (0.12 * H)
	var eye := PackedVector3Array()
	for k in range(6):
		var a := PI * 2.0 * float(k) / 5.0
		eye.append(eye_center + right * cos(a) * (0.05 * L) + up * sin(a) * (0.05 * L))
	Neon.poly(lines, mat, eye, 0.1)


# --- detail: overhead power cables spanning the road -----------------------
static func _build_power_cables(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator) -> void:
	var lines := {}
	var pole_mat := Neon.solid(Color(0.05, 0.05, 0.09), 0.7, 0.35)
	var cable_mat := Neon.mat(Color(0.5, 0.62, 0.9), 1.3)
	var s := 45.0
	while s < track.length - 25.0:
		if rng.randf() < 0.75:
			_place_cable_span(parent, track, rng, s, lines, pole_mat, cable_mat)
		s += rng.randf_range(48.0, 85.0)
	Neon.commit(parent, lines)


static func _place_cable_span(parent: Node3D, track: TrackPath, rng: RandomNumberGenerator,
		s: float, lines: Dictionary, pole_mat: Material, cable_mat: Material) -> void:
	var pole_h := rng.randf_range(9.0, 12.5)
	var lb := track.position(s, -14.0)
	var rb := track.position(s, 14.0)
	var lt := Vector3(lb.x, lb.y + pole_h, lb.z)
	var rt := Vector3(rb.x, rb.y + pole_h, rb.z)
	Neon.segment(lines, pole_mat, lb, lt, 0.35)
	Neon.segment(lines, pole_mat, rb, rt, 0.35)
	var n := rng.randi_range(1, 2)
	for c in range(n):
		var sag := rng.randf_range(1.6, 3.2) - float(c) * 0.4
		var pts := PackedVector3Array()
		var steps := 12
		for i in range(steps + 1):
			var t := float(i) / steps
			var p := lt.lerp(rt, t)
			p.y -= sag * 4.0 * t * (1.0 - t)
			pts.append(p)
		Neon.poly(lines, cable_mat, pts, 0.09)
		# glowing insulators where the cable meets each pole
		Neon.segment(lines, cable_mat, lt, lt + Vector3(0.0, 0.5, 0.0), 0.16)
		Neon.segment(lines, cable_mat, rt, rt + Vector3(0.0, 0.5, 0.0), 0.16)


# --- detail: roadside street furniture (barriers, cones, barrels) ----------
static func _build_street_furniture(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	var barrier_mat := Neon.solid(Color(0.09, 0.09, 0.13), 0.6, 0.5)
	var cone_mat := Neon.mat(Color(1.0, 0.55, 0.1), 3.0)
	var barrel_mat := Neon.mat(Color(0.3, 1.0, 0.6), 2.6)
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		if rng.randf() < 0.55:
			_place_barrier(parent, track, rng, gy, s0, s1, barrier_mat)
		if rng.randf() < 0.4:
			_place_cones(parent, track, rng, gy, s0, s1, cone_mat)
		if rng.randf() < 0.35:
			_place_barrels(parent, track, rng, gy, s0, s1, barrel_mat, post_mat)


static func _place_barrier(parent: Node3D, track: TrackPath, rng: RandomNumberGenerator,
		gy: float, s0: float, s1: float, mat: Material) -> void:
	var s := rng.randf_range(s0 + 4.0, s1 - 4.0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var lateral := side * rng.randf_range(13.2, 14.2)
	var length := rng.randf_range(5.0, 9.0)
	var height := 1.0
	var up := Vector3.UP
	var p0 := track.position(s - length * 0.5, lateral)
	var p1 := track.position(s + length * 0.5, lateral)
	var b0 := Vector3(p0.x, gy, p0.z)
	var b1 := Vector3(p1.x, gy, p1.z)
	var t0 := b0 + up * height
	var t1 := b1 + up * height
	var lines := {}
	Neon.poly(lines, mat, PackedVector3Array([b0, b1, t1, t0, b0]), 0.5)
	Neon.commit(parent, lines)


static func _place_cones(parent: Node3D, track: TrackPath, rng: RandomNumberGenerator,
		gy: float, s0: float, s1: float, mat: Material) -> void:
	var s := rng.randf_range(s0 + 3.0, s1 - 3.0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var lateral := side * rng.randf_range(12.8, 13.6)
	var n := rng.randi_range(2, 4)
	var up := Vector3.UP
	var lines := {}
	for i in range(n):
		var cs := s + float(i) * 2.2
		var base := track.position(cs, lateral)
		var g := Vector3(base.x, gy, base.z)
		var apex := g + up * 1.1
		Neon.segment(lines, mat, g, apex, 0.16)
		# a small ring near the top so it reads as a cone
		var ring := PackedVector3Array()
		for k in range(5):
			var a := PI * 2.0 * float(k) / 4.0
			ring.append(g + up * 0.45 + track.right(cs) * cos(a) * 0.3
					+ track.forward_flat(cs) * sin(a) * 0.3)
		Neon.poly(lines, mat, ring, 0.1)
	Neon.commit(parent, lines)


static func _place_barrels(parent: Node3D, track: TrackPath, rng: RandomNumberGenerator,
		gy: float, s0: float, s1: float, mat: Material, post_mat: Material) -> void:
	var s := rng.randf_range(s0 + 4.0, s1 - 4.0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var lateral := side * rng.randf_range(15.0, 17.0)
	var up := Vector3.UP
	var lines := {}
	var n := rng.randi_range(2, 4)
	for i in range(n):
		var bs := s + float(i) * 1.3
		var base := track.position(bs, lateral)
		var g := Vector3(base.x, gy, base.z)
		var top := g + up * 1.5
		# glowing barrel outline (a cylinder suggested by two rings + sides)
		for h in [0.15, 1.35]:
			var ring := PackedVector3Array()
			for k in range(9):
				var a := PI * 2.0 * float(k) / 8.0
				ring.append(g + up * h + track.right(bs) * cos(a) * 0.55
					+ track.forward_flat(bs) * sin(a) * 0.55)
			Neon.poly(lines, mat, ring, 0.12)
		Neon.segment(lines, mat, g + track.right(bs) * 0.55, top + track.right(bs) * 0.55, 0.1)
		Neon.segment(lines, mat, g - track.right(bs) * 0.55, top - track.right(bs) * 0.55, 0.1)
	Neon.commit(parent, lines)


# --- detail: floating directional arrow chevrons over curves ---------------
static func _build_chevrons(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	var lines := {}
	var glow := Neon.mat(Color(0.35, 1.0, 1.0), 3.4)
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		var turn := track.heading(s1) - track.heading(s0)
		if abs(turn) < deg_to_rad(14.0):
			continue  # only bends get chevrons
		if rng.randf() > 0.7:
			continue  # seeded: not every bend carries them
		_place_chevrons(parent, track, rng, s0, s1, turn, lines, glow)
	Neon.commit(parent, lines)


static func _place_chevrons(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, s0: float, s1: float, turn: float,
		lines: Dictionary, glow: Material) -> void:
	var up := Vector3.UP
	var n := 3
	var lift := rng.randf_range(5.0, 6.5)
	for i in range(n):
		var s := lerpf(s0 + 6.0, s1 - 6.0, float(i) / maxi(1, n - 1))
		var fwd := track.forward_flat(s)
		var right := track.right(s)
		var tip := track.position(s, 0.0) + up * lift
		var len := 2.4
		var width := 1.7
		# arrowhead pointing along the road (so it leads you through the bend)
		var w1 := tip - fwd * len + right * width
		var w2 := tip - fwd * len - right * width
		Neon.poly(lines, glow, PackedVector3Array([w1, tip, w2]), 0.24)


# --- detail: neon advertisement billboards ---------------------------------
static func _build_billboards(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	var lines := {}
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		for side in [-1.0, 1.0]:
			if rng.randf() > 0.30:
				continue
			_place_billboard(parent, track, rng, gy, s0, s1, side, lines, post_mat)
	Neon.commit(parent, lines)


static func _place_billboard(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, s0: float, s1: float, side: float,
		lines: Dictionary, post_mat: Material) -> void:
	var s := rng.randf_range(s0 + 8.0, s1 - 8.0)
	var lateral := side * rng.randf_range(19.0, 25.0)
	var w := rng.randf_range(7.0, 11.0)       # panel width (runs sideways)
	var ph := rng.randf_range(4.0, 6.0)       # panel height
	var post_h := rng.randf_range(4.5, 7.0)   # post height
	var p := track.position(s, lateral)
	var base := Vector3(p.x, gy, p.z)
	var right := track.right(s)
	var fwd := track.forward_flat(s)
	var up := Vector3.UP
	var colour: Color = NEON_COLORS[rng.randi_range(0, NEON_COLORS.size() - 1)]
	var neon := Neon.mat(colour, 3.2)
	var dim := Neon.mat(colour, 1.4)

	var hw := w * 0.5
	var pL := base + right * -hw
	var pR := base + right * hw
	Neon.segment(lines, post_mat, pL, pL + up * post_h, 0.3)
	Neon.segment(lines, post_mat, pR, pR + up * post_h, 0.3)

	# panel frame, facing approaching traffic (-fwd) so drivers can read it
	var c0 := pL + up * post_h
	var c1 := pR + up * post_h
	var c2 := pR + up * (post_h + ph)
	var c3 := pL + up * (post_h + ph)
	Neon.poly(lines, neon, PackedVector3Array([c0, c1, c2, c3, c0]), 0.2)

	var mid_v := post_h + ph * 0.5
	# logo: a diamond on the left of the panel
	var lu := -w * 0.27
	var ls := ph * 0.26
	Neon.poly(lines, neon, PackedVector3Array([
		base + right * lu + up * (mid_v - ls),
		base + right * (lu + ls) + up * mid_v,
		base + right * lu + up * (mid_v + ls),
		base + right * (lu - ls) + up * mid_v,
		base + right * lu + up * (mid_v - ls),
	]), 0.14)
	# "text": a few horizontal bars on the right
	var nb := rng.randi_range(2, 3)
	for b in range(nb):
		var v := mid_v + float(b - (nb - 1) * 0.5) * ph * 0.26
		var len := rng.randf_range(w * 0.22, w * 0.42)
		Neon.segment(lines, dim, base + right * (w * 0.02) + up * v,
				base + right * (w * 0.02 + len) + up * v, 0.12)


# --- detail: city buildings / skyline --------------------------------------
static func _build_buildings(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	var lines := {}
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	var body_mat := Neon.solid(Color(0.015, 0.015, 0.03), 0.7, 0.4)
	var win_mat := Neon.mat(WINDOW_COLOR, 1.6)
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		for side in [-1.0, 1.0]:
			if rng.randf() > 0.42:
				continue
			_place_building(parent, track, rng, gy, s0, s1, side,
					lines, box_mesh, body_mat, win_mat)
	Neon.commit(parent, lines)


static func _place_building(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, s0: float, s1: float, side: float,
		lines: Dictionary, box_mesh: BoxMesh, body_mat: Material,
		win_mat: Material) -> void:
	var s := rng.randf_range(s0 + 5.0, s1 - 5.0)
	var lateral := side * rng.randf_range(27.0, 46.0)
	var w := rng.randf_range(9.0, 18.0)
	var d := rng.randf_range(9.0, 16.0)
	var h := rng.randf_range(12.0, 46.0)
	var p := track.position(s, lateral)
	var base := Vector3(p.x, gy, p.z)
	var right := track.right(s)
	var fwd := track.forward_flat(s)
	var up := Vector3.UP
	var colour: Color = NEON_COLORS[rng.randi_range(0, NEON_COLORS.size() - 1)]
	var outline := Neon.mat(colour, 2.6)

	# dark solid body so the building reads as a volume, not just a wireframe
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh
	mi.material_override = body_mat
	mi.scale = Vector3(w, h, d)
	mi.position = base + up * (h * 0.5)
	mi.rotation.y = track.yaw(s)
	parent.add_child(mi)

	var hx := w * 0.5
	var hz := d * 0.5
	var b0 := base + right * -hx + fwd * -hz
	var b1 := base + right * hx + fwd * -hz
	var b2 := base + right * hx + fwd * hz
	var b3 := base + right * -hx + fwd * hz
	var t0 := b0 + up * h
	var t1 := b1 + up * h
	var t2 := b2 + up * h
	var t3 := b3 + up * h
	Neon.poly(lines, outline, PackedVector3Array([b0, b1, b2, b3, b0]), 0.2)
	Neon.poly(lines, outline, PackedVector3Array([t0, t1, t2, t3, t0]), 0.2)
	Neon.segment(lines, outline, b0, t0, 0.2)
	Neon.segment(lines, outline, b1, t1, 0.2)
	Neon.segment(lines, outline, b2, t2, 0.2)
	Neon.segment(lines, outline, b3, t3, 0.2)

	# occasional lit floor bands (windows) up the road-facing faces
	var floors := int(h / 8.0)
	for f in range(1, floors + 1):
		if rng.randf() < 0.5:
			continue
		var y := float(f) * 8.0
		if y > h - 2.0:
			continue
		var o := up * y
		Neon.poly(lines, win_mat, PackedVector3Array([
			base + right * -hx + fwd * -hz + o,
			base + right * hx + fwd * -hz + o,
			base + right * hx + fwd * hz + o,
			base + right * -hx + fwd * hz + o,
			base + right * -hx + fwd * -hz + o,
		]), 0.09)