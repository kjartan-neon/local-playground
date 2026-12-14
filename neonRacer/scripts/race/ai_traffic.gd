extends Node3D
# All AI cars and their driving decisions:
#   rivals    race your way to the finish: rubber-banding toward the player,
#             overtaking slower cars, then braking to a stop on the run-off
#   traffic   oncoming cars in the left lanes, swapping lanes now and then
#             (never right in front of you) and respawning further up the road
# Also detects bumps between the player and any AI car.

const AiCar = preload("res://scripts/race/ai_car.gd")
const PlayerCar = preload("res://scripts/race/player_car.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const RIVAL_LANES := [3.0, 9.0]
const TRAFFIC_LANES := [-3.0, -9.0]
const HIT_ALONG := 4.8         # bump box against the player: along the road...
const HIT_ACROSS := 2.1        # ...and across it
const RESPAWN_AHEAD := 260.0   # oncoming cars reappear this far ahead of you

var track: TrackPath
var finish_s := 0.0
var rivals: Array = []
var traffic: Array = []
var _hit_cooldown := 0.0


func spawn(level: Dictionary, race_s: Callable) -> void:
	# race_s converts a race fraction (0 = start, 1 = finish) to a distance s
	for r in level["rivals"]:
		var col := Color.html(String(r.get("color", "#40ff59")))
		var car := _add_car()
		car.setup(col, col, col, float(r["s"]), float(r["lane"]), float(r["speed"]),
				1, RIVAL_LANES)
		rivals.append(car)
	for t in level["traffic"]:
		var car := _add_car()
		car.setup(Color(0.9, 0.95, 1.0), Color(1.0, 0.05, 0.1), Color(1.0, 0.6, 0.2),
				race_s.call(float(t["at"])), float(t["lane"]), float(t["speed"]),
				-1, TRAFFIC_LANES)
		car.v = car.base_v
		traffic.append(car)


func all_cars() -> Array:
	return rivals + traffic


func update(delta: float, player: PlayerCar, race_time: float, racing: bool) -> void:
	for car in all_cars():
		if racing and car.active:
			_drive(car, delta, player, race_time)
		car.place(track, delta, race_time)


func check_hits(delta: float, player: PlayerCar) -> void:
	_hit_cooldown -= delta
	if _hit_cooldown > 0.0:
		return
	for car in all_cars():
		if not car.active:
			continue
		var across: float = car.lateral - player.lateral
		if absf(car.s - player.s) < HIT_ALONG and absf(across) < HIT_ACROSS:
			var away := -signf(across) if across != 0.0 else 1.0
			player.hit(away, car.dir < 0)
			car.lat_vel = -away * 10.0
			_hit_cooldown = 0.6
			return


func place_count(player: PlayerCar, player_finish: float = -1.0) -> int:
	# Race position of the player (1 = leading) among the rivals; pass the
	# player's finish time once they've crossed the line
	var pos := 1
	for car in rivals:
		if car.finish_time >= 0.0:
			if player_finish < 0.0 or car.finish_time < player_finish:
				pos += 1
		elif player_finish < 0.0 and car.s > player.s:
			pos += 1
	return pos


func _add_car() -> AiCar:
	var car := AiCar.new()
	add_child(car)
	return car


func _drive(car: AiCar, delta: float, player: PlayerCar, race_time: float) -> void:
	var target_v: float = car.base_v
	if car.dir > 0:
		if car.finish_time < 0.0 and car.s >= finish_s:
			car.finish_time = race_time
		if car.finish_time >= 0.0:
			# Finished: brake to a stop before the end of the run-off
			var room := maxf(track.length - 8.0 - car.s, 1.0)
			car.v = maxf(car.v - maxf(15.0, car.v * car.v / (2.0 * room)) * delta, 0.0)
			car.s += car.v * delta
			car.steer_to_lane(delta)
			return
		# Rubber band: push when the player is ahead, ease off with a big lead
		target_v += clampf((player.s - car.s) * 0.12, -8.0, 7.0)

	# Something slower ahead in our lane? Pull out and pass, else tuck in behind
	var ahead := _gap_ahead(car, car.target_lat, player)
	if ahead.x < 22.0:
		var other: float = car.other_lane()
		if _gap_ahead(car, other, player).x > 30.0 and _lane_clear(car, other, player):
			car.target_lat = other
			car.change_timer = randf_range(3.0, 6.0)
		elif car.dir > 0:
			target_v = minf(target_v, ahead.y - 2.0)

	# Occasional random lane swaps keep the traffic lively
	car.change_timer -= delta
	if car.change_timer <= 0.0:
		car.change_timer = randf_range(3.0, 7.0)
		var other: float = car.other_lane()
		if _gap_ahead(car, other, player).x > 25.0 and _lane_clear(car, other, player) \
				and not _player_close_ahead(car, other, player):
			car.target_lat = other

	car.v = move_toward(car.v, maxf(target_v, 0.0), 18.0 * delta)
	car.s += car.dir * car.v * delta
	car.steer_to_lane(delta)
	if car.dir < 0 and car.s < 15.0:
		_respawn(car, player)


func _respawn(car: AiCar, player: PlayerCar) -> void:
	# Oncoming car reached the start: bring it back further up the road, or
	# park it if the player is already near the end
	var new_s: float = player.s + RESPAWN_AHEAD
	if new_s > track.length - 20.0:
		car.active = false
		return
	car.s = new_s


func _gap_ahead(car: AiCar, lane: float, player: PlayerCar) -> Vector2:
	# Distance to (and speed of) the nearest same-direction car ahead in `lane`
	var best := Vector2(INF, 0.0)
	for o in all_cars():
		if o == car or o.dir != car.dir or not o.active:
			continue
		if absf(o.lateral - lane) < 3.0 or absf(o.target_lat - lane) < 3.0:
			var d: float = (o.s - car.s) * car.dir
			if d > 0.0 and d < best.x:
				best = Vector2(d, o.v)
	if car.dir > 0 and absf(player.lateral - lane) < 3.0:
		var d: float = player.s - car.s
		if d > 0.0 and d < best.x:
			best = Vector2(d, player.speed)
	return best


func _lane_clear(car: AiCar, lane: float, player: PlayerCar) -> bool:
	# No same-direction car alongside in the target lane
	for o in all_cars():
		if o == car or o.dir != car.dir or not o.active:
			continue
		if absf(o.lateral - lane) < 3.0 and absf(o.s - car.s) < 8.0:
			return false
	if car.dir > 0 and absf(player.lateral - lane) < 3.0 and absf(player.s - car.s) < 8.0:
		return false
	return true


func _player_close_ahead(car: AiCar, lane: float, player: PlayerCar) -> bool:
	# Is the player in `lane` within ~70 units in front of this car?
	var d: float = (player.s - car.s) * car.dir
	return absf(player.lateral - lane) < 4.0 and d > -6.0 and d < 70.0
