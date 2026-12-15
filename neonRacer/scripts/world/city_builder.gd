extends RefCounted
# City detail props beside the track. The whole world is seeded per level, so
# every level grows a stable, distinctive skyline of buildings, signs and street
# furniture. Details attach to the road pieces ("level parts"): for each piece
# the seed decides whether a detail appears and where it stands, so the same
# level always looks the same while different levels differ.
#
# Each detail type gets its own RNG derived from the level seed (a salt per
# type), so adding or removing a detail never shifts the ones already placed
# (salt 3 belonged to the removed curve chevrons; it is free).
# To add a detail: write a _build_* function and call it from build().
#   CityBuilder.build(parent, track, seed)
#
# Salts: 1 buildings, 2 billboards, 4 street furniture, 5 power cables,
#        6 koi, 7 diner signs, 8 wanted posters, 9 crosswalks, 10 glitch ads,
#        11 charge docks.
#
# Crosswalk nodes are kept in `crosswalk_nodes` so the race can call
# check_hit() on them while racing (pedestrian robots bump the player).

const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")
const Crosswalk = preload("res://scripts/world/crosswalk.gd")

# Placements recorded during build(): detail type -> Array of {"s", "lat"}.
# The probe tool (and gameplay that needs prop positions) reads this.
static var placements := {}
static var crosswalk_nodes: Array = []

const NEON_COLORS := [
	Color(1.0, 0.12, 0.8),   # magenta
	Color(0.0, 0.9, 1.0),    # cyan
	Color(0.62, 0.2, 1.0),   # violet
	Color(1.0, 0.6, 0.15),   # amber
	Color(0.25, 1.0, 0.55),  # green
]
const WINDOW_COLOR := Color(1.0, 0.76, 0.42)


static func build(parent: Node3D, track: TrackPath, seed: int) -> void:
	placements = {}
	crosswalk_nodes = []
	var gy := track.bounds().position.y - 0.3
	var spans := _piece_spans(track)
	_build_buildings(parent, track, _rng(seed, 1), gy, spans)
	_build_billboards(parent, track, _rng(seed, 2), gy, spans)
	_build_street_furniture(parent, track, _rng(seed, 4), gy, spans)
	_build_power_cables(parent, track, _rng(seed, 5))
	_build_koi(parent, track, _rng(seed, 6))
	_build_diner_signs(parent, track, _rng(seed, 7), gy, spans)
	_build_wanted_posters(parent, track, _rng(seed, 8), gy, spans)
	_build_crosswalks(parent, track, _rng(seed, 9), gy, spans)
	_build_glitch_signs(parent, track, _rng(seed, 10), gy, spans)
	_build_charge_docks(parent, track, _rng(seed, 11), gy, spans)
	# future details plug in here, e.g.:
	#   _build_signs(parent, track, _rng(seed, 12), gy, spans)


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


# --- detail: flickering neon diner sign ("free coffee + muffin") ----------
static func _build_diner_signs(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		if rng.randf() > 0.12:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_place_diner_sign(parent, track, rng, gy, s0, s1, side)


static func _place_diner_sign(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, s0: float, s1: float,
		side: float) -> void:
	var s := rng.randf_range(s0 + 8.0, s1 - 8.0)
	var lateral := side * rng.randf_range(18.0, 23.0)
	if not placements.has("diner_sign"):
		placements["diner_sign"] = []
	placements["diner_sign"].append({"s": s, "lat": lateral})
	var p := track.position(s, lateral)
	var base := Vector3(p.x, gy, p.z)
	var right := track.right(s)
	var up := Vector3.UP
	var post_h := rng.randf_range(4.5, 6.0)
	var w := 8.5
	var ph := 4.6
	var amber := Neon.mat(Color(1.0, 0.62, 0.16), 3.2)
	var dim := Neon.mat(Color(1.0, 0.75, 0.35), 1.6)
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)
	var lines := {}

	var pL := base + right * (-w * 0.5)
	var pR := base + right * (w * 0.5)
	Neon.segment(lines, post_mat, pL, pL + up * post_h, 0.3)
	Neon.segment(lines, post_mat, pR, pR + up * post_h, 0.3)
	var c0 := pL + up * post_h
	var c1 := pR + up * post_h
	var c2 := pR + up * (post_h + ph)
	var c3 := pL + up * (post_h + ph)
	Neon.poly(lines, amber, PackedVector3Array([c0, c1, c2, c3, c0]), 0.2)

	# Coffee cup icon on the left of the panel: rim with a broken chunk out,
	# tapering sides, handle, a crack zig-zag down the middle and steam wisps.
	var ix := -w * 0.28            # icon centre along the panel
	var iy := post_h + ph * 0.40   # icon centre height
	Neon.segment(lines, dim, _cup_pt(base, right, up, ix, iy, -1.1, 1.0),
			_cup_pt(base, right, up, ix, iy, -0.55, 1.0), 0.12)
	Neon.segment(lines, dim, _cup_pt(base, right, up, ix, iy, -0.15, 1.0),
			_cup_pt(base, right, up, ix, iy, 0.5, 1.0), 0.12)
	Neon.poly(lines, dim, PackedVector3Array([
		_cup_pt(base, right, up, ix, iy, -1.1, 1.0),
		_cup_pt(base, right, up, ix, iy, -0.8, -0.9),
		_cup_pt(base, right, up, ix, iy, 0.2, -0.9),
		_cup_pt(base, right, up, ix, iy, 0.5, 1.0)]), 0.12)
	Neon.poly(lines, dim, PackedVector3Array([
		_cup_pt(base, right, up, ix, iy, 0.5, 0.75),
		_cup_pt(base, right, up, ix, iy, 0.95, 0.55),
		_cup_pt(base, right, up, ix, iy, 0.9, 0.15),
		_cup_pt(base, right, up, ix, iy, 0.35, 0.0)]), 0.12)
	Neon.poly(lines, amber, PackedVector3Array([
		_cup_pt(base, right, up, ix, iy, -0.35, 1.0),
		_cup_pt(base, right, up, ix, iy, -0.5, 0.6),
		_cup_pt(base, right, up, ix, iy, -0.25, 0.3),
		_cup_pt(base, right, up, ix, iy, -0.45, -0.1),
		_cup_pt(base, right, up, ix, iy, -0.3, -0.9)]), 0.1)
	Neon.poly(lines, dim, PackedVector3Array([
		_cup_pt(base, right, up, ix, iy, -0.7, 1.3),
		_cup_pt(base, right, up, ix, iy, -0.85, 1.6),
		_cup_pt(base, right, up, ix, iy, -0.6, 1.9),
		_cup_pt(base, right, up, ix, iy, -0.75, 2.2)]), 0.09)
	Neon.poly(lines, dim, PackedVector3Array([
		_cup_pt(base, right, up, ix, iy, -0.05, 1.35),
		_cup_pt(base, right, up, ix, iy, 0.1, 1.65),
		_cup_pt(base, right, up, ix, iy, -0.1, 1.95),
		_cup_pt(base, right, up, ix, iy, 0.05, 2.25)]), 0.09)
	Neon.commit(parent, lines)

	# "FREE COFFEE / + MUFFIN" on the right of the panel, facing any camera
	var label := Label3D.new()
	label.text = "FREE COFFEE\n+ MUFFIN"
	label.font_size = 110
	label.modulate = Color(1.0, 0.72, 0.3)
	label.outline_size = 16
	label.outline_modulate = Color(0.15, 0.03, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = base + right * (w * 0.18) + up * (post_h + ph * 0.5)
	parent.add_child(label)

	# Faulty tube: the whole sign flickers (never fully dark)
	var tw := parent.create_tween().set_loops()
	tw.tween_property(amber, "emission_energy_multiplier", 3.2, 0.08)
	tw.tween_property(amber, "emission_energy_multiplier", 0.5, 0.06)
	tw.tween_property(amber, "emission_energy_multiplier", 2.8, 0.1)
	tw.tween_property(amber, "emission_energy_multiplier", 3.2, 0.9)
	tw.tween_property(amber, "emission_energy_multiplier", 0.3, 0.05)
	tw.tween_property(amber, "emission_energy_multiplier", 3.1, 0.09)
	var lt := parent.create_tween().set_loops()
	lt.tween_property(label, "modulate", Color(1.0, 0.72, 0.3, 0.25), 0.06)
	lt.tween_property(label, "modulate", Color(1.0, 0.72, 0.3, 1.0), 0.1)
	lt.tween_property(label, "modulate", Color(1.0, 0.72, 0.3, 0.9), 0.5)
	lt.tween_property(label, "modulate", Color(1.0, 0.72, 0.3, 0.2), 0.05)
	lt.tween_property(label, "modulate", Color(1.0, 0.72, 0.3, 1.0), 0.09)
	lt.tween_property(label, "modulate", Color(1.0, 0.72, 0.3, 0.85), 0.7)


static func _cup_pt(base: Vector3, right: Vector3, up: Vector3,
		ix: float, iy: float, x: float, y: float) -> Vector3:
	# Point on the diner sign panel (icon space -> world)
	return base + right * (ix + x) + up * (iy + y)


# --- detail: hover-bike charging docks -------------------------------------
static func _build_charge_docks(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		if rng.randf() > 0.08:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_place_charge_dock(parent, track, rng, gy, s0, s1, side)


static func _place_charge_dock(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, s0: float, s1: float,
		side: float) -> void:
	var s := rng.randf_range(s0 + 8.0, s1 - 8.0)
	var lateral := side * rng.randf_range(14.0, 16.0)
	if not placements.has("charge_dock"):
		placements["charge_dock"] = []
	placements["charge_dock"].append({"s": s, "lat": lateral})
	var p := track.position(s, lateral)
	var base := Vector3(p.x, gy, p.z)
	var right := track.right(s)
	var fwd := track.forward_flat(s)
	var up := Vector3.UP
	var pad_mat := Neon.mat(Color(0.0, 0.9, 1.0), 2.4)
	var bike_mat := Neon.mat(Color(0.62, 0.2, 1.0), 2.4)
	var charge_mat := Neon.mat(Color(1.0, 0.6, 0.15), 1.0)
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)

	var lines := {}
	# charging pad: dark deck with a cyan edge ring
	var deck_mat := Neon.solid(Color(0.015, 0.02, 0.04), 0.5, 0.6)
	var st := Neon.tool(lines, deck_mat)
	var d0 := base + fwd * -1.7 + right * -1.1 + up * 0.02
	var d1 := base + fwd * 1.7 + right * -1.1 + up * 0.02
	var d2 := base + fwd * 1.7 + right * 1.1 + up * 0.02
	var d3 := base + fwd * -1.7 + right * 1.1 + up * 0.02
	st.set_normal(up)
	for v in [d0, d1, d2, d0, d2, d3]:
		st.add_vertex(v)
	var ring := PackedVector3Array()
	for k in range(9):
		var a := PI * 2.0 * float(k) / 8.0
		ring.append(base + fwd * (cos(a) * 1.5) + right * (sin(a) * 1.0) + up * 0.04)
	Neon.poly(lines, pad_mat, ring, 0.08)

	# parked hoverbike: two wheel rings, body, seat, handlebar
	var wb := base + fwd * -0.9 + up * 0.55
	var wf := base + fwd * 0.9 + up * 0.55
	var rw := PackedVector3Array()
	for k in range(8):
		var a := PI * 2.0 * float(k) / 7.0
		rw.append(wb + up * (sin(a) * 0.5) + fwd * (cos(a) * 0.5))
	Neon.poly(lines, bike_mat, rw, 0.09)
	var rf := PackedVector3Array()
	for k in range(8):
		var a := PI * 2.0 * float(k) / 7.0
		rf.append(wf + up * (sin(a) * 0.5) + fwd * (cos(a) * 0.5))
	Neon.poly(lines, bike_mat, rf, 0.09)
	Neon.poly(lines, bike_mat, PackedVector3Array([
		wb + up * 0.5, wb + up * 1.0, wb + fwd * 0.6 + up * 1.15,
		wf + fwd * -0.3 + up * 1.0, wf + up * 0.5, wb + up * 0.5]), 0.09)
	Neon.segment(lines, bike_mat, wf + up * 1.0, wf + up * 1.5 + fwd * -0.2, 0.08)
	# pulsing battery bar on the frame
	Neon.segment(lines, charge_mat, base + fwd * -0.2 + up * 0.85,
			base + fwd * 0.45 + up * 0.85, 0.14)

	# pylon beside the pad with a charging coil and status LED
	var pp := base + right * (side * 1.5)
	var pt := pp + up * 2.2
	Neon.segment(lines, post_mat, pp, pt, 0.22)
	var coil := PackedVector3Array()
	for k in range(8):
		var a := PI * 2.0 * float(k) / 7.0
		coil.append(pt + up * (sin(a) * 0.35) + right * (cos(a) * 0.35))
	Neon.poly(lines, pad_mat, coil, 0.07)
	Neon.segment(lines, charge_mat, pt + up * 0.5, pt + up * 0.7, 0.12)
	# sagging charge cable from pylon top to the battery bar (neon segments)
	var cable_mat := Neon.mat(Color(0.0, 0.9, 1.0), 1.2)
	var sag := base + right * (side * 0.9) + up * 1.15
	Neon.segment(lines, cable_mat, pt + right * (side * -0.2) + up * 0.1, sag, 0.06)
	Neon.segment(lines, cable_mat, sag, base + fwd * 0.1 + up * 0.95, 0.06)
	Neon.commit(parent, lines)

	# pulse the charge light: slow breathe
	var tw := parent.create_tween().set_loops()
	tw.tween_property(charge_mat, "emission_energy_multiplier", 3.0, 0.7)
	tw.tween_property(charge_mat, "emission_energy_multiplier", 0.5, 0.7)


# --- detail: malfunctioning ad sign (soda ad vs glitched error) ------------
static func _build_glitch_signs(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		if rng.randf() > 0.10:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_place_glitch_sign(parent, track, rng, gy, s0, s1, side)


static func _place_glitch_sign(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, s0: float, s1: float,
		side: float) -> void:
	var s := rng.randf_range(s0 + 8.0, s1 - 8.0)
	var lateral := side * rng.randf_range(18.0, 24.0)
	if not placements.has("glitch_sign"):
		placements["glitch_sign"] = []
	placements["glitch_sign"].append({"s": s, "lat": lateral})
	var p := track.position(s, lateral)
	var base := Vector3(p.x, gy, p.z)
	var right := track.right(s)
	var fwd := track.forward_flat(s)
	var up := Vector3.UP
	var post_h := rng.randf_range(4.5, 6.0)
	var w := 7.0
	var ph := 5.0
	var C := base + up * (post_h + ph * 0.5)   # panel centre
	var frame_mat := Neon.mat(Color(0.62, 0.2, 1.0), 2.6)
	var soda_mat := Neon.mat(Color(0.0, 0.9, 1.0), 2.6)
	var err_mat := Neon.mat(Color(1.0, 0.1, 0.15), 2.6)
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)

	var pL := base + right * (-w * 0.5)
	var pR := base + right * (w * 0.5)
	var lines := {}
	Neon.segment(lines, post_mat, pL, pL + up * post_h, 0.3)
	Neon.segment(lines, post_mat, pR, pR + up * post_h, 0.3)
	var c0 := pL + up * post_h
	var c1 := pR + up * post_h
	var c2 := pR + up * (post_h + ph)
	var c3 := pL + up * (post_h + ph)
	Neon.poly(lines, frame_mat, PackedVector3Array([c0, c1, c2, c3, c0]), 0.18)
	Neon.commit(parent, lines)
	var back := MeshInstance3D.new()
	var bm := QuadMesh.new()
	bm.size = Vector2(w, ph)
	back.mesh = bm
	back.material_override = Neon.solid(Color(0.012, 0.012, 0.025), 0.5, 0.6)
	back.position = base + fwd * 0.06 + up * (post_h + ph * 0.5)
	back.rotation.y = track.yaw(s)
	parent.add_child(back)

	# soda ad: a can with rising bubbles
	var soda_lines := {}
	for hy in [0.9, -0.7]:
		var ring := PackedVector3Array()
		for k in range(9):
			var a := PI * 2.0 * float(k) / 8.0
			ring.append(C + right * (cos(a) * 0.55) + up * (hy + sin(a) * 0.16))
		Neon.poly(soda_lines, soda_mat, ring, 0.1)
	Neon.segment(soda_lines, soda_mat, C + right * -0.55 + up * 0.9,
			C + right * -0.55 + up * -0.7, 0.1)
	Neon.segment(soda_lines, soda_mat, C + right * 0.55 + up * 0.9,
			C + right * 0.55 + up * -0.7, 0.1)
	for b in range(3):
		var bc := C + right * (0.18 * float(b) - 0.18) + up * (1.35 + 0.32 * float(b))
		var ring := PackedVector3Array()
		for k in range(6):
			var a := PI * 2.0 * float(k) / 5.0
			ring.append(bc + right * (cos(a) * 0.12) + up * (sin(a) * 0.12))
		Neon.poly(soda_lines, soda_mat, ring, 0.08)
	Neon.commit(parent, soda_lines)

	# glitched error: static dashes and a lightning zigzag
	var err_lines := {}
	for i in range(10):
		var y := rng.randf_range(-2.0, 2.0)
		var x0 := rng.randf_range(-2.6, 1.6)
		Neon.segment(err_lines, err_mat, C + right * x0 + up * y,
				C + right * (x0 + rng.randf_range(0.3, 1.0)) + up * y, 0.07)
	Neon.poly(err_lines, err_mat, PackedVector3Array([
		C + right * -1.6 + up * 1.6, C + right * -0.9 + up * 0.5,
		C + right * -1.2 + up * 0.3, C + right * -0.3 + up * -0.8,
		C + right * -0.6 + up * -1.0, C + right * 0.3 + up * -2.0]), 0.12)
	Neon.commit(parent, err_lines)

	var soda_lbl := Label3D.new()
	soda_lbl.text = "FIZZ COLA"
	soda_lbl.font_size = 70
	soda_lbl.modulate = Color(0.2, 0.95, 1.0)
	soda_lbl.outline_size = 12
	soda_lbl.outline_modulate = Color(0.0, 0.05, 0.08)
	soda_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	soda_lbl.position = C + right * -1.1 + up * (-ph * 0.5 + 0.55)
	parent.add_child(soda_lbl)
	var err_lbl := Label3D.new()
	err_lbl.text = "SYS//ERR"
	err_lbl.font_size = 70
	err_lbl.modulate = Color(1.0, 0.2, 0.25, 0.0)
	err_lbl.outline_size = 12
	err_lbl.outline_modulate = Color(0.08, 0.0, 0.02)
	err_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	err_lbl.position = C + right * 1.1 + up * (-ph * 0.5 + 0.55)
	parent.add_child(err_lbl)

	# rapid cycling: soda ad -> error -> glitch stutter -> repeat
	var tw := parent.create_tween().set_loops()
	tw.tween_property(soda_mat, "emission_energy_multiplier", 2.6, 0.02)
	tw.tween_property(err_mat, "emission_energy_multiplier", 0.04, 0.02)
	tw.tween_property(soda_lbl, "modulate:a", 1.0, 0.02)
	tw.tween_property(err_lbl, "modulate:a", 0.0, 0.02)
	tw.tween_interval(0.65)
	tw.tween_property(err_mat, "emission_energy_multiplier", 2.6, 0.02)
	tw.tween_property(soda_mat, "emission_energy_multiplier", 0.04, 0.02)
	tw.tween_property(err_lbl, "modulate:a", 1.0, 0.02)
	tw.tween_property(soda_lbl, "modulate:a", 0.0, 0.02)
	tw.tween_interval(0.4)
	for k in range(3):
		tw.tween_property(err_mat, "emission_energy_multiplier", 0.5, 0.04)
		tw.tween_property(soda_mat, "emission_energy_multiplier", 0.4, 0.04)
		tw.tween_property(err_lbl, "modulate:a", 0.35, 0.04)
		tw.tween_property(soda_lbl, "modulate:a", 0.35, 0.04)
		tw.tween_interval(0.07)
		tw.tween_property(err_mat, "emission_energy_multiplier", 2.6, 0.04)
		tw.tween_property(soda_mat, "emission_energy_multiplier", 0.04, 0.04)
		tw.tween_interval(0.05)


# --- detail: holographic crosswalks on straight stretches ------------------
static func _build_crosswalks(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	for span in spans:
		var mid := (float(span[0]) + float(span[1])) * 0.5
		if mid < 90.0 or mid > track.length - 90.0:
			continue
		if not _is_straight(track, mid):
			continue
		if rng.randf() > 0.30:
			continue
		var cw := Crosswalk.new()
		cw.track = track
		cw.s = mid
		cw.gy = gy
		cw.rng = rng
		parent.add_child(cw)
		crosswalk_nodes.append(cw)
		if not placements.has("crosswalk"):
			placements["crosswalk"] = []
		placements["crosswalk"].append({"s": mid, "lat": 0.0})


static func _is_straight(track: TrackPath, s: float) -> bool:
	# Straight when the heading barely changes over 10 units either side
	return absf(track.heading(s + 5.0) - track.heading(s - 5.0)) < 0.05


# --- detail: digital wanted poster with a live mugshot of your car ---------
static func _build_wanted_posters(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, spans: Array) -> void:
	for span in spans:
		var s0: float = span[0]
		var s1: float = span[1]
		if rng.randf() > 0.14:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_place_wanted_poster(parent, track, rng, gy, s0, s1, side)


static func _place_wanted_poster(parent: Node3D, track: TrackPath,
		rng: RandomNumberGenerator, gy: float, s0: float, s1: float,
		side: float) -> void:
	var s := rng.randf_range(s0 + 8.0, s1 - 8.0)
	var lateral := side * rng.randf_range(19.0, 25.0)
	if not placements.has("wanted_poster"):
		placements["wanted_poster"] = []
	placements["wanted_poster"].append({"s": s, "lat": lateral})
	var p := track.position(s, lateral)
	var base := Vector3(p.x, gy, p.z)
	var right := track.right(s)
	var fwd := track.forward_flat(s)
	var up := Vector3.UP
	var post_h := rng.randf_range(4.0, 5.5)
	var w := 7.0
	var ph := 7.0
	var red := Neon.mat(Color(1.0, 0.12, 0.18), 3.0)
	var dot_mat := Neon.mat(Color(1.0, 0.25, 0.3), 3.0)
	var purple := Neon.mat(Color(0.6, 0.1, 1.0), 2.6)   # your car
	var cyan := Neon.mat(Color(0.0, 0.9, 1.0), 2.6)
	var white := Neon.mat(Color(0.9, 0.9, 1.0), 1.4)
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)
	var lines := {}

	var pL := base + right * (-w * 0.5)
	var pR := base + right * (w * 0.5)
	Neon.segment(lines, post_mat, pL, pL + up * post_h, 0.3)
	Neon.segment(lines, post_mat, pR, pR + up * post_h, 0.3)
	var c0 := pL + up * post_h
	var c1 := pR + up * post_h
	var c2 := pR + up * (post_h + ph)
	var c3 := pL + up * (post_h + ph)
	Neon.poly(lines, red, PackedVector3Array([c0, c1, c2, c3, c0]), 0.2)

	# dark backing panel so the neon reads against the night (faces traffic)
	var back := MeshInstance3D.new()
	var bm := QuadMesh.new()
	bm.size = Vector2(w, ph)
	back.mesh = bm
	back.material_override = Neon.solid(Color(0.012, 0.012, 0.025), 0.5, 0.6)
	back.position = base + fwd * 0.06 + up * (post_h + ph * 0.5)
	back.rotation.y = track.yaw(s)
	parent.add_child(back)

	# mugshot: front-on silhouette of your car, height chart at the left
	var pc := post_h + ph * 0.44   # photo centre height
	Neon.poly(lines, purple, PackedVector3Array([
		base + right * -2.0 + up * (pc - 1.5), base + right * -2.1 + up * (pc - 0.2),
		base + right * -1.7 + up * (pc + 0.6), base + right * -1.1 + up * (pc + 1.1),
		base + right * -0.5 + up * (pc + 1.35), base + right * 0.5 + up * (pc + 1.35),
		base + right * 1.1 + up * (pc + 1.1), base + right * 1.7 + up * (pc + 0.6),
		base + right * 2.1 + up * (pc - 0.2), base + right * 2.0 + up * (pc - 1.5),
		base + right * -2.0 + up * (pc - 1.5)]), 0.14)
	Neon.poly(lines, purple, PackedVector3Array([
		base + right * -1.0 + up * (pc + 0.35), base + right * -0.7 + up * (pc + 1.0),
		base + right * 0.7 + up * (pc + 1.0), base + right * 1.0 + up * (pc + 0.35),
		base + right * -1.0 + up * (pc + 0.35)]), 0.12)
	Neon.segment(lines, cyan, base + right * -1.8 + up * (pc - 0.35),
			base + right * -1.1 + up * (pc - 0.35), 0.12)
	Neon.segment(lines, cyan, base + right * 1.1 + up * (pc - 0.35),
			base + right * 1.8 + up * (pc - 0.35), 0.12)
	Neon.segment(lines, white, base + right * -0.6 + up * (pc - 0.85),
			base + right * 0.6 + up * (pc - 0.85), 0.1)
	Neon.segment(lines, white, base + right * -2.6 + up * (pc - 1.5),
			base + right * -2.6 + up * (pc + 1.4), 0.08)
	for hy in [-1.2, -0.6, 0.0, 0.6, 1.2]:
		Neon.segment(lines, white, base + right * -2.6 + up * (pc + hy),
				base + right * -2.35 + up * (pc + hy), 0.08)

	# "LIVE" badge: blinking red dot + tiny label, top right of the photo
	var dot := PackedVector3Array()
	for k in range(7):
		var a := PI * 2.0 * float(k) / 6.0
		dot.append(base + right * (2.5 + cos(a) * 0.14)
				+ up * (pc + 1.55 + sin(a) * 0.14))
	Neon.poly(lines, dot_mat, dot, 0.08)
	Neon.commit(parent, lines)

	var wanted := Label3D.new()
	wanted.text = "WANTED"
	wanted.font_size = 90
	wanted.modulate = Color(1.0, 0.2, 0.25)
	wanted.outline_size = 14
	wanted.outline_modulate = Color(0.12, 0.0, 0.02)
	wanted.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	wanted.position = base + up * (post_h + ph - 0.75)
	parent.add_child(wanted)
	var live := Label3D.new()
	live.text = "LIVE"
	live.font_size = 40
	live.modulate = Color(1.0, 0.25, 0.3)
	live.outline_size = 8
	live.outline_modulate = Color(0.12, 0.0, 0.02)
	live.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	live.position = base + right * 3.1 + up * (pc + 1.55)
	parent.add_child(live)

	# scanline sweeping up the photo (the "live feed")
	var scan := Node3D.new()
	var scan_lines := {}
	Neon.segment(scan_lines, cyan, base + right * -2.2 + up * (pc - 1.6),
			base + right * 2.2 + up * (pc - 1.6), 0.06)
	Neon.commit(scan, scan_lines)
	parent.add_child(scan)

	# animations: scanline sweep, LIVE dot blink, occasional poster glitch
	var st := scan.create_tween().set_loops()
	st.tween_property(scan, "position:y", 3.1, 1.6)
	st.tween_property(scan, "position:y", 0.0, 0.0)
	var bt := parent.create_tween().set_loops()
	bt.tween_property(dot_mat, "emission_energy_multiplier", 0.2, 0.35)
	bt.tween_property(dot_mat, "emission_energy_multiplier", 3.0, 0.35)
	var gt := parent.create_tween().set_loops()
	gt.tween_interval(rng.randf_range(2.0, 5.0))
	gt.tween_property(red, "emission_energy_multiplier", 0.4, 0.05)
	gt.tween_property(red, "emission_energy_multiplier", 3.0, 0.08)
	gt.tween_interval(rng.randf_range(2.0, 4.0))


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