extends Node3D
# Holographic crosswalk: zebra stripes across the road, barrier posts at the
# verges and a red laser grid between them that lights up while pedestrian
# robots patrol across. Bots bump the player (race calls check_hit while
# racing). Everything is built from one track distance s.
#   const Crosswalk = preload("res://scripts/world/crosswalk.gd")
#   var cw := Crosswalk.new(); cw.track = track; cw.s = mid; cw.gy = gy; cw.rng = rng

const Neon = preload("res://scripts/core/neon.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const BOTS := 2
const WALK_SPEED := 1.7
const CROSS_HALF := 13.5      # kerb-to-kerb walking range
const HIT_ALONG := 2.2        # bump box against the player: along the road
const HIT_ACROSS := 1.6       # ...and across it
const HIT_COOLDOWN := 0.8

var track: TrackPath
var s := 0.0
var gy := 0.0
var rng := RandomNumberGenerator.new()

var _bots: Array = []         # {node, lat, dir, pause}
var _grid_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _hit_cd := 0.0
var _time := 0.0


func _ready() -> void:
	_build_statics()
	_spawn_bots()


func _process(delta: float) -> void:
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_time += delta
	var active := false
	for b in _bots:
		if b["pause"] > 0.0:
			b["pause"] -= delta
		else:
			b["lat"] += b["dir"] * WALK_SPEED * delta
			if absf(b["lat"]) >= CROSS_HALF:
				b["lat"] = signf(b["lat"]) * CROSS_HALF
				b["dir"] = -b["dir"]
				b["pause"] = 1.6
			elif absf(b["lat"]) < CROSS_HALF - 0.5:
				active = true
		var node: Node3D = b["node"]
		node.position = track.position(s, b["lat"])
		node.rotation.y = track.yaw(s) + (PI * 0.5 if b["dir"] > 0.0 else -PI * 0.5)
	# laser grid bright while bots are on the road, dimmed at the kerbs
	var target := 3.0 if active else 0.35
	_grid_mat.emission_energy_multiplier = lerpf(
		_grid_mat.emission_energy_multiplier, target, minf(1.0, delta * 3.0))
	# robot beacons blink
	_beacon_mat.emission_energy_multiplier = 1.2 + 1.2 * sin(_time * 5.0)


func check_hit(player) -> void:
	if _hit_cd > 0.0 or absf(player.s - s) > HIT_ALONG:
		return
	for b in _bots:
		if absf(player.lateral - b["lat"]) < HIT_ACROSS:
			var away := 1.0 if player.lateral < b["lat"] else -1.0
			player.hit(away, false)
			_hit_cd = HIT_COOLDOWN
			return


func _build_statics() -> void:
	var up := Vector3.UP
	var stripe_mat := Neon.mat(Color(0.85, 0.85, 0.95), 1.1)
	var post_mat := Neon.solid(Color(0.06, 0.06, 0.1), 0.7, 0.3)
	_grid_mat = Neon.mat(Color(1.0, 0.08, 0.1), 2.2)
	var lines := {}

	# zebra stripes: flat white bars across the road, slightly above asphalt
	var st := Neon.tool(lines, stripe_mat)
	for i in range(6):
		var s0 := s - 5.0 + float(i) * 2.0
		var s1 := s0 + 1.2
		var p0 := track.position(s0, -11.0) + up * 0.06
		var p1 := track.position(s0, 11.0) + up * 0.06
		var p2 := track.position(s1, 11.0) + up * 0.06
		var p3 := track.position(s1, -11.0) + up * 0.06
		st.set_normal(up)
		for p in [p0, p1, p2, p0, p2, p3]:
			st.add_vertex(p)

	# barrier posts at the verges with red caps
	for side in [-1.0, 1.0]:
		var pb := track.position(s, side * 13.2)
		var pt := pb + up * 2.4
		Neon.segment(lines, post_mat, pb, pt, 0.28)
		Neon.segment(lines, _grid_mat, pt, pt + up * 0.25, 0.16)

	# laser grid between the posts: three rails + verticals every 2.5
	for y in [0.6, 1.3, 2.0]:
		Neon.segment(lines, _grid_mat, track.position(s, -12.6) + up * y,
				track.position(s, 12.6) + up * y, 0.06)
	var l := -12.5
	while l <= 12.51:
		Neon.segment(lines, _grid_mat, track.position(s, l) + up * 0.15,
				track.position(s, l) + up * 2.0, 0.045)
		l += 2.5
	Neon.commit(self, lines)


func _spawn_bots() -> void:
	_beacon_mat = Neon.mat(Color(1.0, 0.2, 0.1), 2.0)
	for i in range(BOTS):
		var bot := Node3D.new()
		var lines := {}
		var leg_mat := Neon.mat(Color(0.0, 0.9, 1.0), 1.4)
		var body_mat := Neon.mat(Color(0.9, 0.9, 1.0), 1.5)
		var head_mat := Neon.mat(Color(1.0, 0.6, 0.15), 2.0)
		# legs, torso and head in the bot's local frame (feet at the origin)
		Neon.segment(lines, leg_mat, Vector3(-0.22, 0.0, 0.0), Vector3(-0.22, 0.55, 0.0), 0.1)
		Neon.segment(lines, leg_mat, Vector3(0.22, 0.0, 0.0), Vector3(0.22, 0.55, 0.0), 0.1)
		Neon.poly(lines, body_mat, PackedVector3Array([
			Vector3(-0.4, 0.55, 0.0), Vector3(0.4, 0.55, 0.0),
			Vector3(0.4, 1.35, 0.0), Vector3(-0.4, 1.35, 0.0),
			Vector3(-0.4, 0.55, 0.0)]), 0.12)
		Neon.poly(lines, head_mat, PackedVector3Array([
			Vector3(-0.25, 1.35, 0.0), Vector3(0.25, 1.35, 0.0),
			Vector3(0.25, 1.8, 0.0), Vector3(-0.25, 1.8, 0.0),
			Vector3(-0.25, 1.35, 0.0)]), 0.1)
		Neon.segment(lines, _beacon_mat, Vector3(0.0, 1.8, 0.0),
				Vector3(0.0, 2.05, 0.0), 0.08)
		Neon.commit(bot, lines)
		add_child(bot)
		var lat := -CROSS_HALF if i == 0 else CROSS_HALF
		_bots.append({"node": bot, "lat": lat,
				"dir": 1.0 if i == 0 else -1.0,
				"pause": rng.randf_range(0.0, 2.0)})