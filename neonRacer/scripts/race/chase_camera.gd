extends Camera3D
# Low arcade chase cam: stays locked to the car at any speed, pulls back and
# widens its FOV with speed (more on boost, most on nitro), lags sideways so
# the car swings in frame, rolls with the car's bank and shakes on impacts.

const PlayerCar = preload("res://scripts/race/player_car.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

var _shake := 0.0
var _offset := Vector3.ZERO    # smoothed offset from the car


func _ready() -> void:
	fov = 68.0
	far = 2500.0


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func follow(player: PlayerCar, track: TrackPath, delta: float) -> void:
	var fwd := track.forward_flat(player.s)
	var right := track.right(player.s)
	var speed_n := clampf(player.speed / PlayerCar.SPEED_MAX, 0.0, 1.5)
	# Smooth the offset from the car (not the world position) so the camera
	# never falls behind at boost speed
	var offset := -fwd * (7.0 + speed_n * 1.2) - right * (player.lat_vel * 0.06) \
			+ Vector3(0.0, 2.5 - speed_n * 0.25, 0.0)
	_offset = offset if _offset == Vector3.ZERO \
			else _offset.lerp(offset, 1.0 - exp(-6.0 * delta))
	position = player.position + _offset
	look_at(player.position + track.forward(player.s) * 3.0 + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	rotate_object_local(Vector3(0.0, 0.0, 1.0), player.roll_angle() * 0.35)

	var fov_target := 68.0 + minf(speed_n, 1.0) * 14.0 \
			+ (10.0 if player.boost_timer > 0.0 else 0.0) \
			+ (18.0 if player.nitro_timer > 0.0 else 0.0)
	fov = lerpf(fov, fov_target, 1.0 - exp(-4.0 * delta))

	if player.nitro_timer > 0.0:
		_shake = maxf(_shake, 0.08)  # constant rumble while nitro burns
	h_offset = randf_range(-1.0, 1.0) * _shake * 0.35
	v_offset = randf_range(-1.0, 1.0) * _shake * 0.25
	_shake = maxf(_shake - delta * 1.8, 0.0)
