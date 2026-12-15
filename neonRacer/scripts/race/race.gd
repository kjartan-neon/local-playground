extends Node3D
# A race level: loads a level description (JSON), builds the track and world
# from it, spawns the cars and runs the race:
#   countdown -> racing (start line, checkpoints, finish line) -> finished
# Every level scene uses this script; only `level_file` differs.

const LevelData = preload("res://scripts/track/level_data.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")
const RoadBuilder = preload("res://scripts/track/road_builder.gd")
const RoadsideBuilder = preload("res://scripts/track/roadside_builder.gd")
const GatesBuilder = preload("res://scripts/track/gates_builder.gd")
const EnvironmentBuilder = preload("res://scripts/world/environment_builder.gd")
const CityBuilder = preload("res://scripts/world/city_builder.gd")
const GameSettings = preload("res://scripts/core/game_settings.gd")
const LevelRecords = preload("res://scripts/core/level_records.gd")
const PlayerCar = preload("res://scripts/race/player_car.gd")
const AiTraffic = preload("res://scripts/race/ai_traffic.gd")
const Nitro = preload("res://scripts/race/nitro.gd")
const ChaseCamera = preload("res://scripts/race/chase_camera.gd")
const Hud = preload("res://scripts/race/hud.gd")

const COUNTDOWN := 3.0
const START_MENU := "res://scenes/level_select.tscn"

@export_file("*.json") var level_file := "res://levels/level_1.json"

enum State { COUNTDOWN, RACING, FINISHED }

var level: Dictionary
var track := TrackPath.new()
var state := State.COUNTDOWN
var race_time := 0.0
var start_s := 0.0
var finish_s := 0.0
var checkpoint_s: Array = []
var checkpoints_passed := 0
var finish_time := -1.0         # player's race time at the finish line

var player: PlayerCar
var traffic: AiTraffic
var nitro: Nitro
var camera: ChaseCamera
var hud: Hud
var _sky: Node3D
var _countdown := COUNTDOWN
var _time := 0.0               # wall time since the level loaded (animations)


func _ready() -> void:
	GameSettings.ensure_input_actions()
	if GameSettings.selected_level != "":  # set by the level select screen
		level_file = GameSettings.selected_level
		GameSettings.selected_level = ""
	level = LevelData.load_level(level_file)
	var pieces: Array = level["pieces"].duplicate()
	pieces.append({"piece": "straight", "length": level["runoff"]})  # run-off after the finish
	track.build(pieces)
	start_s = float(level["start_s"])
	finish_s = LevelData.finish_s(level, track.length)
	for f in level["checkpoints"]:
		checkpoint_s.append(LevelData.race_s(level, track.length, float(f)))

	_sky = EnvironmentBuilder.build(self, track)
	RoadBuilder.build(self, track, EnvironmentBuilder.ground_y(track))
	RoadsideBuilder.build(self, track, float(level["lamp_spacing"]))
	CityBuilder.build(self, track, _level_seed(level))
	GatesBuilder.build(self, track, start_s, checkpoint_s, finish_s)
	_spawn_cars()
	_disable_shadows(self)
	hud.show_message(level["name"].to_upper() + "\n3", Color(0.0, 0.9, 1.0))


func _level_seed(level: Dictionary) -> int:
	# A stable seed per level so its city layout is deterministic. Levels may set
	# an explicit "seed"; otherwise derive one from the level name (FNV-1a).
	if level.has("seed"):
		return int(level["seed"])
	var h := 2166136261
	for b in String(level["name"]).to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


func _spawn_cars() -> void:
	camera = ChaseCamera.new()
	add_child(camera)
	camera.make_current()

	player = PlayerCar.new()
	player.track = track
	player.camera = camera
	player.s = float(level["player"]["s"])
	player.lateral = float(level["player"]["lane"])
	add_child(player)

	traffic = AiTraffic.new()
	traffic.track = track
	traffic.finish_s = finish_s
	add_child(traffic)
	traffic.spawn(level, func(f: float) -> float: return LevelData.race_s(level, track.length, f))

	nitro = Nitro.new()
	nitro.track = track
	add_child(nitro)
	var spots := []
	for n in level["nitro"]:
		spots.append(Vector2(LevelData.race_s(level, track.length, float(n["at"])), float(n["lane"])))
	nitro.spawn_stars(spots)

	hud = Hud.new()
	add_child(hud)
	hud.setup(GameSettings.mobile_mode)

	player.place(0.0)
	traffic.update(0.0, player, 0.0, false)
	camera.follow(player, track, 1.0)


func _notification(what: int) -> void:
	# Android back button returns to the start screen
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_to_menu()


func _go_to_menu() -> void:
	get_tree().change_scene_to_file(START_MENU)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		_go_to_menu()
		return
	_time += delta
	match state:
		State.COUNTDOWN:
			_update_countdown(delta)
		State.RACING:
			race_time += delta
			player.drive(delta, _throttle_input(), _steer_input(),
					Input.is_action_pressed("drift"), Input.is_action_just_pressed("nitro"))
			_update_progress()
		State.FINISHED:
			race_time += delta  # keeps running so rivals still get finish times
			player.coast(delta, track.length - 8.0)

	player.place(delta)
	traffic.update(delta, player, race_time, state != State.COUNTDOWN)
	if state == State.RACING:
		traffic.check_hits(delta, player)
		for cw in CityBuilder.crosswalk_nodes:
			cw.check_hit(player)
	nitro.update(delta, _time, player, state == State.RACING)
	camera.follow(player, track, delta)
	_sky.position = Vector3(camera.position.x, 0.0, camera.position.z)
	hud.update(delta, player, {
		"time": finish_time if finish_time >= 0.0 else race_time, "cp": checkpoints_passed, "cp_total": checkpoint_s.size(),
		"pos": traffic.place_count(player, finish_time), "cars": traffic.rivals.size() + 1})


func _update_countdown(delta: float) -> void:
	var before := ceili(_countdown)
	_countdown -= delta
	var now := ceili(_countdown)
	if _countdown <= 0.0:
		state = State.RACING
		hud.show_message("GO!", Color(0.25, 1.0, 0.45), 0.8)
	elif now != before:
		hud.show_message(str(now), Color(0.0, 0.9, 1.0))


func _update_progress() -> void:
	# Checkpoints flash a split time; crossing the finish line ends the race
	while checkpoints_passed < checkpoint_s.size() \
			and player.s >= checkpoint_s[checkpoints_passed]:
		checkpoints_passed += 1
		hud.show_message("CHECKPOINT %d\n%s" % [checkpoints_passed, Hud.format_time(race_time)],
				Color(0.0, 0.9, 1.0), 1.6)
	if player.s >= finish_s:
		state = State.FINISHED
		finish_time = race_time
		var pos := traffic.place_count(player, finish_time)
		LevelRecords.record(level_file, finish_time, pos)  # save best time / placement
		var suffix: String = ["ST", "ND", "RD"][pos - 1] if pos <= 3 else "TH"
		hud.show_message("FINISHED %d%s!\nTIME %s\n%s for the menu" % [
			pos, suffix, Hud.format_time(race_time), hud.menu_hint()], Color(1.0, 0.3, 0.85))


func _throttle_input() -> float:
	if Input.is_action_pressed("accelerate"):
		return 1.0
	if Input.is_action_pressed("brake"):
		return -1.0
	return 0.0


func _steer_input() -> float:
	return Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")


func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows(child)
