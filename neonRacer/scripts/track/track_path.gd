extends RefCounted
# The centreline of a race track, built from road pieces and sampled every
# 1 world unit. Everything on the track is addressed by
#   s        distance along the road from the start (world units)
#   lateral  sideways offset from the centre line (+ = right, road is +-12)
# Lanes: -9 and -3 are the oncoming lanes (left), 3 and 9 go your way.
#   const TrackPath = preload("res://scripts/track/track_path.gd")
#   var track := TrackPath.new()
#   track.build(level["pieces"])
#   var pos := track.position(s, lateral)

const RoadPieces = preload("res://scripts/track/road_pieces.gd")

const WIDTH := 24.0
const HALF_WIDTH := 12.0
const LANES := [-9.0, -3.0, 3.0, 9.0]

var points := PackedVector3Array()     # centreline position at s = index
var headings := PackedFloat32Array()   # travel direction (radians, 0 = -Z, + = right)
var piece_starts := PackedFloat32Array()  # s where each piece begins (for editors)
var length := 0.0


func build(entries: Array) -> void:
	# Lay the pieces end to end: each 1-unit step turns a little (constant
	# curvature over a turn piece) and follows an eased height curve (hills).
	points = PackedVector3Array([Vector3.ZERO])
	headings = PackedFloat32Array([0.0])
	piece_starts = PackedFloat32Array()
	var pos := Vector3.ZERO
	var heading := 0.0
	for entry in entries:
		var piece := RoadPieces.resolve(entry)
		piece_starts.append(points.size() - 1)
		var n := maxi(1, roundi(float(piece["length"])))
		var turn := deg_to_rad(float(piece["turn"]))
		var rise: float = piece["rise"]
		var h0 := heading
		var y0 := pos.y
		for j in range(1, n + 1):
			var u := float(j) / n
			var mid_heading := h0 + turn * (float(j) - 0.5) / n
			pos.x += sin(mid_heading)
			pos.z -= cos(mid_heading)
			pos.y = y0 + rise * u * u * (3.0 - 2.0 * u)  # smoothstep
			points.append(pos)
			headings.append(h0 + turn * u)
		heading = h0 + turn
	length = float(points.size() - 1)


func point(s: float) -> Vector3:
	var i := _index(s)
	return points[i].lerp(points[i + 1], clampf(s - i, 0.0, 1.0))


func heading(s: float) -> float:
	var i := _index(s)
	return lerpf(headings[i], headings[i + 1], clampf(s - i, 0.0, 1.0))


func position(s: float, lateral: float) -> Vector3:
	return point(s) + right(s) * lateral


func right(s: float) -> Vector3:
	# Horizontal right-hand direction (the road has no banking)
	var h := heading(s)
	return Vector3(cos(h), 0.0, sin(h))


func forward_flat(s: float) -> Vector3:
	var h := heading(s)
	return Vector3(sin(h), 0.0, -cos(h))


func slope(s: float) -> float:
	# Rise per unit of road (positive = uphill)
	return (point(s + 1.0).y - point(s - 1.0).y) * 0.5


func forward(s: float) -> Vector3:
	return (forward_flat(s) + Vector3(0.0, slope(s), 0.0)).normalized()


func yaw(s: float) -> float:
	# rotation.y for a node whose nose points along -Z
	return -heading(s)


func pitch(s: float) -> float:
	# rotation.x (nose up on climbs)
	return atan(slope(s))


func bounds() -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


func _index(s: float) -> int:
	return clampi(int(floor(s)), 0, maxi(points.size() - 2, 0))
