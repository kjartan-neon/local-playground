extends Node3D
# Nitro: spinning gold stars to pick up, and the speed lines shown while a
# nitro charge burns. Stars respawn after NITRO_RESPAWN seconds; the speed
# lines are world-space dashes laid along the road ahead, so they bend with
# the curves and hills and rush toward the car.

const Neon = preload("res://scripts/core/neon.gd")
const PlayerCar = preload("res://scripts/race/player_car.gd")
const TrackPath = preload("res://scripts/track/track_path.gd")

const NITRO_RESPAWN := 25.0    # seconds before a collected star comes back
const PICK_ALONG := 3.0        # pickup box: along the road...
const PICK_ACROSS := 2.2       # ...and across it
const LINE_COUNT := 110
const LINE_REACH := 90.0       # how far down the road the speed lines start

var track: TrackPath
var _stars: Array = []         # {node, s, lateral, respawn, phase}
var _lines: MultiMeshInstance3D
var _line_data: Array = []     # per dash: Vector3(distance ahead, lateral, height)
var _line_amount := 0.0


func spawn_stars(spots: Array) -> void:
	# spots: [Vector2(s, lateral)]
	var mesh := _make_star_mesh(1.0, 0.42, 0.22)
	var mat := Neon.mat(Color(1.0, 0.75, 0.1), 5.0)
	for spot in spots:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.scale = Vector3.ONE * 0.85
		add_child(mi)
		_stars.append({"node": mi, "s": spot.x, "lateral": spot.y, "respawn": 0.0,
				"phase": randf() * TAU})
	_build_lines()


func update(delta: float, time: float, player: PlayerCar, can_pick: bool) -> void:
	_update_stars(delta, time, player, can_pick)
	_update_lines(delta, player)


func _update_stars(delta: float, time: float, player: PlayerCar, can_pick: bool) -> void:
	for star in _stars:
		var node: MeshInstance3D = star["node"]
		if star["respawn"] > 0.0:
			star["respawn"] -= delta
			node.visible = star["respawn"] <= 0.0
			continue
		var bob := sin(time * 3.0 + float(star["phase"])) * 0.25
		node.position = track.position(star["s"], star["lateral"]) + Vector3(0.0, 1.5 + bob, 0.0)
		node.rotation = Vector3(0.0, time * 3.0 + float(star["phase"]), 0.0)
		if can_pick and absf(float(star["s"]) - player.s) < PICK_ALONG \
				and absf(float(star["lateral"]) - player.lateral) < PICK_ACROSS:
			node.visible = false
			star["respawn"] = NITRO_RESPAWN
			player.nitro_count = mini(player.nitro_count + 1, PlayerCar.NITRO_MAX)
			if player.camera:
				player.camera.add_shake(0.12)


func _make_star_mesh(outer: float, inner: float, depth: float) -> ArrayMesh:
	# Flat 5-point star extruded along Z
	var pts := PackedVector2Array()
	for k in range(10):
		var r := outer if k % 2 == 0 else inner
		var a := PI * 0.5 + TAU * float(k) / 10.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth * 0.5
	for k in range(10):
		var a := pts[k]
		var b := pts[(k + 1) % 10]
		var fa := Vector3(a.x, a.y, hz)
		var fb := Vector3(b.x, b.y, hz)
		var ba := Vector3(a.x, a.y, -hz)
		var bb := Vector3(b.x, b.y, -hz)
		# front and back fans around the centre, then the side wall
		st.add_vertex(Vector3(0.0, 0.0, hz)); st.add_vertex(fb); st.add_vertex(fa)
		st.add_vertex(Vector3(0.0, 0.0, -hz)); st.add_vertex(ba); st.add_vertex(bb)
		st.add_vertex(fa); st.add_vertex(fb); st.add_vertex(bb)
		st.add_vertex(fa); st.add_vertex(bb); st.add_vertex(ba)
	st.generate_normals()
	return st.commit()


# ---------- speed lines ----------

func _build_lines() -> void:
	var dash := BoxMesh.new()
	dash.size = Vector3(0.04, 0.04, 1.0)  # stretched along Z per instance
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash
	mm.instance_count = LINE_COUNT
	mm.visible_instance_count = 0
	_lines = MultiMeshInstance3D.new()
	_lines.multimesh = mm
	_lines.material_override = Neon.mat(Color(0.55, 0.85, 1.0), 2.5)
	add_child(_lines)
	for i in range(LINE_COUNT):
		_line_data.append(_new_line(randf_range(-4.0, LINE_REACH), 3.0))


func _new_line(ahead: float, around: float) -> Vector3:
	# Kept clear of the car itself so the lines stream around it
	var lateral := around + (1.0 if randf() < 0.5 else -1.0) * randf_range(2.6, 15.0)
	return Vector3(ahead, lateral, randf_range(0.3, 5.5))


func _update_lines(delta: float, player: PlayerCar) -> void:
	# Fade in/out by how many dashes are visible
	var target := 1.0 if player.nitro_timer > 0.0 else 0.0
	_line_amount = move_toward(_line_amount, target, delta * 3.0)
	var mm := _lines.multimesh
	mm.visible_instance_count = int(_line_amount * LINE_COUNT)
	if mm.visible_instance_count == 0:
		return
	var rush := player.speed * 0.9 + 40.0  # how fast the dashes flow past
	var length := 2.0 + player.speed * 0.08
	for i in range(LINE_COUNT):
		var l: Vector3 = _line_data[i]
		l.x -= rush * delta
		if l.x < -6.0:
			l = _new_line(randf_range(LINE_REACH * 0.5, LINE_REACH), player.lateral)
		_line_data[i] = l
		var s := player.s + l.x
		var pos := track.position(s, l.y) + Vector3(0.0, l.z, 0.0)
		var basis := Basis.looking_at(track.forward(s), Vector3.UP).scaled(Vector3(1.0, 1.0, length))
		mm.set_instance_transform(i, Transform3D(basis, pos))
