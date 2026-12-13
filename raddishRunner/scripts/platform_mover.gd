class_name PlatformMover
extends AnimatableBody3D
## Makes a floating island drift gently so the radish can ride it. The body is
## an AnimatableBody3D with `sync_to_physics`, so anything standing on top —
## the radish, the bunny, veggies, crabs and decorations parented to it — is
## carried along smoothly in every axis it sways in. The motion is a slow
## sine wave; the x, y and z axes use slightly different frequencies so a
## platform that sways in more than one axis wanders in a lively, organic
## path instead of a stiff straight line.

var _base := Vector3.ZERO  # the island's home spot
var _amp := Vector3.ZERO   # metres of sway per axis
var _speed := 1.0          # radians per second
var _phase := 0.0          # starting point in the wave
var _t := 0.0
var _top := 0.5            # half the platform height — where riders stand


func configure(base: Vector3, size: Vector3, amp: Vector3, speed: float,
		phase: float) -> void:
	## Set up the drift. `base` is the home spot, `amp` the per-axis sway in
	## metres (zero on an axis means that axis stays still).
	_base = base
	_amp = amp
	_speed = maxf(speed, 0.05)
	_phase = phase
	_top = size.y / 2.0
	sync_to_physics = true
	global_position = base
	# Park the crane's drop point at the island top right away.
	set_meta("respawn_point", base + Vector3(0, _top, 0))


func _physics_process(delta: float) -> void:
	_t += delta
	# Each axis waves at its own rate so mixed motion feels hand-made, not
	# robotic. Keep amplitudes modest so hops between islands stay fair.
	var off := Vector3(
		sin(_t * _speed + _phase) * _amp.x,
		sin(_t * _speed * 0.79 + _phase * 1.31 + 1.0) * _amp.y,
		sin(_t * _speed * 0.61 + _phase * 0.73) * _amp.z)
	global_position = _base + off
	# Keep the rescue drop point glued to the drifting island top, so the
	# crane always lowers the radish onto solid ground even mid-sway.
	set_meta("respawn_point", global_position + Vector3(0, _top, 0))