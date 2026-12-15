extends Node3D
# The player's hover car: arcade handling (punchy throttle, steering with
# momentum, drift boost, nitro), wall bounces, traffic hits and placement on the
# track (it follows hills and leans/yaws into its own movement).
# The race calls drive() (or coast()) and then place() every frame.

const CarBuilder = preload("res://scripts/cars/car_builder.gd")
const CarShapes = preload("res://scripts/cars/car_shapes.gd")
const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

# Driving (world units per second; 1 unit ~ 1 m, HUD km/h = speed * 5.4)
const SPEED_MIN := 8.0
const SPEED_START := 0.0
const SPEED_MAX := 46.0
const SPEED_BOOST := 66.0
const SPEED_NITRO := 84.0
const ACCEL := 26.0            # throttle at low speed, tapering off near top speed
const BRAKE := 50.0
const DRAG := 5.0
const STEER_SPEED := 16.0      # top sideways speed across the lanes
const STEER_RESPONSE := 58.0   # how fast sideways speed builds up
const GRIP := 6.5              # how fast sideways speed dies off when centred
const STEER_RAMP_IN := 3.2     # steer input per second toward lock (keys ease in)
const STEER_RAMP_OUT := 7.0    # ...and back toward centre / the other way
const STEER_CURVE := 1.5       # >1 = gentler around centre for analog input
const DRIFT_CHARGE_MIN := 0.5  # seconds of drifting needed to earn a boost
const DRIFT_MIN_SPEED := 20.0
const BOOST_TIME := 1.4
const NITRO_TIME := 2.2
const NITRO_MAX := 3           # nitro charges you can carry
const LATERAL_LIMIT := 10.0    # stay on the 4-lane road (the edges bounce you)
const HOVER := 1.1

var track: TrackPath
var camera = null              # chase camera (for shake), optional
var s := 0.0                   # distance along the road
var lateral := 3.0             # sideways offset (+ = right)
var speed := SPEED_START
var lat_vel := 0.0             # sideways speed
var drifting := false
var drift_charge := 0.0
var boost_timer := 0.0
var nitro_timer := 0.0
var nitro_count := 1           # you start the race with one nitro charge

var _steer := 0.0              # smoothed steer input, -1..1
var _throttle := 0.0
var _yaw := 0.0                # smoothed visual offsets
var _roll := 0.0
var _pitch := 0.0
var _time := 0.0
var _thrusters: StandardMaterial3D


func _ready() -> void:
	var purple := Neon.mat(Color(0.6, 0.1, 1.0), 2.5)
	var blue := Neon.mat(Color(0.1, 0.3, 1.0), 2.5)
	var body := CarBuilder.make_car(CarShapes.HATCH, purple, blue, purple,
			Color(1.0, 0.05, 0.1), Color(0.0, 0.9, 1.0))
	_thrusters = body.get_meta("thrusters")
	add_child(body)


func drive(delta: float, throttle: float, steer: float, drift_held: bool,
		nitro_pressed: bool) -> void:
	_throttle = throttle
	# Keys are all-or-nothing, so the input eases toward the target: a tap
	# nudges, holding builds to full lock; letting go or reversing is quicker
	var easing_off := absf(steer) < absf(_steer) or signf(steer) != signf(_steer)
	_steer = move_toward(_steer, steer, (STEER_RAMP_OUT if easing_off else STEER_RAMP_IN) * delta)
	var steer_amt := signf(_steer) * pow(absf(_steer), STEER_CURVE)
	# Forward: punchy throttle that tapers off toward top speed
	if throttle > 0.0:
		speed += ACCEL * clampf(1.15 - speed / SPEED_MAX, 0.15, 1.0) * delta
	elif throttle < 0.0:
		speed -= BRAKE * delta
	speed -= DRAG * delta

	if nitro_pressed and nitro_count > 0 and nitro_timer <= 0.0:
		nitro_count -= 1
		nitro_timer = NITRO_TIME
		_shake(0.35)
	if nitro_timer > 0.0:
		nitro_timer -= delta
		speed = move_toward(speed, SPEED_NITRO, 90.0 * delta)
	elif boost_timer > 0.0:
		boost_timer -= delta
		speed = move_toward(speed, SPEED_BOOST, 70.0 * delta)
	elif speed > SPEED_MAX:
		speed = move_toward(speed, SPEED_MAX, 20.0 * delta)  # bleed off boosts
	speed = maxf(speed, SPEED_MIN)

	# Drift: hold drift while steering at speed; release for a boost
	if drift_held and absf(_steer) > 0.3 and speed > DRIFT_MIN_SPEED:
		drifting = true
		drift_charge += delta
	elif drifting:
		drifting = false
		if drift_charge >= DRIFT_CHARGE_MIN:
			boost_timer = BOOST_TIME * clampf(drift_charge / 1.2, 0.7, 1.6)
			_shake(0.2)
		drift_charge = 0.0

	# Sideways: speed builds quickly toward the stick and dies off when
	# centred, so the car carries a little momentum into each lane change
	var speed_n := clampf(speed / SPEED_MAX, 0.0, 1.4)
	if absf(steer_amt) > 0.01:
		var target := steer_amt * STEER_SPEED * (0.85 + 0.2 * speed_n) * (1.2 if drifting else 1.0)
		var resp := STEER_RESPONSE * (0.55 if drifting else 1.0)
		if signf(target) != signf(lat_vel):
			resp *= 1.5  # counter-steer catches quicker
		lat_vel = move_toward(lat_vel, target, resp * delta)
	else:
		lat_vel = lerpf(lat_vel, 0.0, 1.0 - exp(-GRIP * delta))
	_advance(delta)


func coast(delta: float, stop_s: float) -> void:
	# No input (countdown is handled by not calling this): brake smoothly so the
	# car stops before stop_s (end of the run-off)
	_throttle = 0.0
	_steer = 0.0
	drifting = false
	boost_timer = 0.0
	nitro_timer = 0.0
	var room := maxf(stop_s - s, 1.0)
	speed = maxf(speed - maxf(20.0, speed * speed / (2.0 * room)) * delta, 0.0)
	lat_vel = lerpf(lat_vel, 0.0, 1.0 - exp(-GRIP * delta))
	_advance(delta)


func hit(away: float, oncoming: bool) -> void:
	# Bumped by traffic: shoved sideways, lose speed and any boost
	lat_vel = away * 14.0
	speed *= 0.45 if oncoming else 0.7
	boost_timer = 0.0
	nitro_timer = 0.0
	drifting = false
	drift_charge = 0.0
	_shake(0.7 if oncoming else 0.45)


func place(delta: float) -> void:
	_time += delta
	position = track.position(s, lateral) + Vector3(0.0, HOVER + sin(_time * 2.2) * 0.15, 0.0)
	# Nose follows the actual travel direction (exaggerated for arcade feel),
	# drifting swings the tail out; the body banks into turns and squats/dives
	# on throttle and brake, on top of the road's own slope
	var travel := atan2(lat_vel, maxf(speed, 1.0))
	var yaw_target := -(travel * 1.4 + (_steer * 0.45 if drifting else 0.0))
	var roll_target := -lat_vel / STEER_SPEED * (0.32 if drifting else 0.2)
	var pitch_target := 0.05 * _throttle + (0.06 if boost_timer > 0.0 else 0.0) \
			+ (0.08 if nitro_timer > 0.0 else 0.0)
	_yaw = lerpf(_yaw, yaw_target, 1.0 - exp(-10.0 * delta))
	_roll = lerpf(_roll, roll_target, 1.0 - exp(-8.0 * delta))
	_pitch = lerpf(_pitch, pitch_target, 1.0 - exp(-6.0 * delta))
	rotation = Vector3(track.pitch(s) + _pitch, track.yaw(s) + _yaw, _roll)

	# Thrusters flare with speed, pulse while drifting, blaze on boost / nitro
	var glow := 4.0 + 4.0 * clampf(speed / SPEED_MAX, 0.0, 1.0)
	if drifting:
		glow += 4.0 + sin(_time * 30.0) * 3.0
	if boost_timer > 0.0:
		glow += 12.0
	if nitro_timer > 0.0:
		glow += 20.0 + sin(_time * 40.0) * 4.0
	_thrusters.emission_energy_multiplier = glow


func roll_angle() -> float:
	return _roll


func _advance(delta: float) -> void:
	s = minf(s + speed * delta, track.length - 1.0)
	lateral += lat_vel * delta
	# Road edges: bounce back on real impacts, slide along when just leaning
	if absf(lateral) > LATERAL_LIMIT:
		var wall := signf(lateral)
		lateral = wall * LATERAL_LIMIT
		if lat_vel * wall > 4.0:
			lat_vel = -lat_vel * 0.5
			speed *= 0.92
			_shake(0.25)
		elif lat_vel * wall > 0.0:
			lat_vel = 0.0


func _shake(amount: float) -> void:
	if camera:
		camera.add_shake(amount)
