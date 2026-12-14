extends Node3D
# One AI car (Model S-style sedan): its driving state and how it is placed on
# the track. The decisions (speed, lane changes) are made by ai_traffic.gd.

const CarBuilder = preload("res://scripts/cars/car_builder.gd")
const CarShapes = preload("res://scripts/cars/car_shapes.gd")
const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const HOVER := 1.1

var s := 0.0               # distance along the road
var v := 0.0               # speed (units/s, always >= 0)
var base_v := 0.0          # cruising speed
var dir := 1               # +1 races your way, -1 oncoming traffic
var lanes: Array = []      # the two lanes this car may use
var lateral := 0.0
var target_lat := 0.0
var lat_vel := 0.0
var change_timer := 0.0    # countdown to the next random lane swap
var finish_time := -1.0    # rivals: race time when they crossed the finish
var active := true         # oncoming cars park (hidden) when they can't respawn

var _phase := randf() * TAU
var _yaw := 0.0
var _roll := 0.0


func setup(color: Color, tail: Color, glow: Color, start_s: float, lane: float,
		speed: float, direction: int, lane_pair: Array) -> void:
	var mat := Neon.mat(color, 2.5)
	add_child(CarBuilder.make_car(CarShapes.SEDAN, mat, mat, mat, tail, glow))
	s = start_s
	base_v = speed
	dir = direction
	lanes = lane_pair
	lateral = lane
	target_lat = lane
	change_timer = randf_range(2.0, 6.0)


func other_lane() -> float:
	return lanes[1] if is_equal_approx(target_lat, lanes[0]) else lanes[0]


func steer_to_lane(delta: float) -> void:
	# Spring toward the target lane: snappy but smooth
	var want := clampf((target_lat - lateral) * 3.5, -14.0, 14.0)
	lat_vel = move_toward(lat_vel, want, 45.0 * delta)
	lateral += lat_vel * delta


func place(track: TrackPath, delta: float, time: float) -> void:
	visible = active
	if not active:
		return
	var hover := HOVER + sin(time * 2.2 + _phase) * 0.15
	position = track.position(s, lateral) + Vector3(0.0, hover, 0.0)
	# Lean and point the nose into lane changes, like the player car
	var own_lat := lat_vel * dir  # sideways speed in the car's own frame
	_yaw = lerpf(_yaw, -atan2(own_lat, maxf(v, 1.0)) * 1.5, 1.0 - exp(-8.0 * delta))
	_roll = lerpf(_roll, -own_lat / 14.0 * 0.22, 1.0 - exp(-6.0 * delta))
	var turn_round := 0.0 if dir > 0 else PI
	var pitch: float = track.pitch(s) * dir
	rotation = Vector3(pitch, track.yaw(s) + turn_round + _yaw, _roll)
