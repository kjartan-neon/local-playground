extends RefCounted
# Neon gates across the road with a floating label: START (white),
# CHECKPOINT n (cyan) and FINISH (magenta posts, checkered white/magenta bar).
#   GatesBuilder.build(parent, track, start_s, [checkpoint s...], finish_s)

const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const HEIGHT := 6.0
const WHITE := Color(1.0, 1.0, 1.0)
const CYAN := Color(0.0, 0.9, 1.0)
const MAGENTA := Color(1.0, 0.1, 0.8)


static func build(parent: Node3D, track: TrackPath, start_s: float,
		checkpoints: Array, finish_s: float) -> void:
	var white := Neon.mat(WHITE, 3.0)
	var cyan := Neon.mat(CYAN, 3.0)
	var magenta := Neon.mat(MAGENTA, 3.0)
	_gate(parent, track, start_s, white, [white], "START", WHITE)
	for i in range(checkpoints.size()):
		_gate(parent, track, checkpoints[i], cyan, [cyan], "CHECKPOINT %d" % (i + 1), CYAN)
	_gate(parent, track, finish_s, magenta, [white, magenta], "FINISH", MAGENTA)


static func _gate(parent: Node3D, track: TrackPath, s: float, post_mat: Material,
		bar_mats: Array, text: String, color: Color) -> void:
	var base := track.point(s)
	var right := track.right(s)
	var up := Vector3(0.0, HEIGHT, 0.0)
	var off := TrackPath.HALF_WIDTH + 0.6
	var lines := {}
	for side in [-1.0, 1.0]:
		var foot: Vector3 = base + right * side * off
		Neon.segment(lines, post_mat, foot, foot + up + Vector3(0.0, 0.2, 0.0), 0.5)
	# Top bar in blocks; alternating materials give the finish its checkered look
	var blocks := 1 if bar_mats.size() == 1 else 12
	for b in range(blocks):
		var x0 := lerpf(-off, off, float(b) / blocks)
		var x1 := lerpf(-off, off, float(b + 1) / blocks)
		Neon.segment(lines, bar_mats[b % bar_mats.size()],
				base + right * x0 + up, base + right * x1 + up, 0.45)
	Neon.commit(parent, lines)

	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.02
	label.outline_size = 12
	label.modulate = color
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.8)
	label.position = base + up + Vector3(0.0, 1.3, 0.0)
	label.rotation.y = track.yaw(s)  # face the cars driving towards it
	parent.add_child(label)
