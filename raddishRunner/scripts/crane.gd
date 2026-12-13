class_name Crane
extends Node3D
## A little floating rescue crane. When the radish splashes into the ocean,
## the crane rises up beside them, hooks them, lifts them into the air,
## carries them over to the nearest island — then floats to the *side* of the
## platform, swings its jib arm out over the top and lowers the radish gently
## onto it. The crane never passes through the island itself.

const JIB_LEN_DEFAULT := 5.5

var _mast: MeshInstance3D
var _cable: MeshInstance3D
var _hook: Node3D
var _boom_yaw: Node3D  # rotates the jib to point at the platform
var _boom_pitch: Node3D  # swings the jib up (folded) and down (extended)
var _boom_tip: Node3D  # where the cable hangs from

var _mast_max := 12.0  # how tall the mast grows for this rescue
var _jib_len := JIB_LEN_DEFAULT  # jib reach: crane side position -> platform centre
var _home := Vector3.ZERO  # drop point: just above the platform top
var _stand := Vector3.ZERO  # where the crane floats, safely beside the platform
var _from := Vector3.ZERO


func _ready() -> void:
	# Floating pontoon base.
	var pontoon_mat := StandardMaterial3D.new()
	pontoon_mat.albedo_color = Color(0.95, 0.62, 0.2)
	var pontoon := BoxMesh.new()
	pontoon.size = Vector3(2.4, 0.6, 2.4)
	var pm := MeshInstance3D.new()
	pm.mesh = pontoon
	pm.material_override = pontoon_mat
	pm.position = Vector3(0, 0.15, 0)
	add_child(pm)

	# Little cabin with a bright window.
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.albedo_color = Color(0.95, 0.8, 0.25)
	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.0, 0.8, 1.0)
	var cm := MeshInstance3D.new()
	cm.mesh = cabin
	cm.material_override = cabin_mat
	cm.position = Vector3(0, 0.85, 0.6)
	add_child(cm)

	# Mast — a unit-height cylinder we scale upward when the rescue starts.
	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = Color(0.9, 0.55, 0.15)
	_mast = MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.12
	mast_mesh.bottom_radius = 0.24
	mast_mesh.height = 1.0
	_mast.mesh = mast_mesh
	_mast.material_override = mast_mat
	add_child(_mast)

	# Jib arm: yaw node (aims at the platform) -> pitch node (folds up/down)
	# -> tip (the cable hangs from here).
	_boom_yaw = Node3D.new()
	add_child(_boom_yaw)
	_boom_pitch = Node3D.new()
	_boom_pitch.rotation.z = PI / 2.0  # folded straight up while carrying
	_boom_yaw.add_child(_boom_pitch)
	_boom_tip = Node3D.new()
	_boom_tip.position = Vector3(JIB_LEN_DEFAULT, 0, 0)
	_boom_pitch.add_child(_boom_tip)

	# Cable — a unit-length cylinder we scale to the wanted length.
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.3, 0.3, 0.35)
	_cable = MeshInstance3D.new()
	var cable_mesh := CylinderMesh.new()
	cable_mesh.top_radius = 0.035
	cable_mesh.bottom_radius = 0.035
	cable_mesh.height = 1.0
	_cable.mesh = cable_mesh
	_cable.material_override = cable_mat
	_boom_tip.add_child(_cable)

	# Hook: a little ball with a claw at the end of the cable.
	_hook = Node3D.new()
	var hook_mat := StandardMaterial3D.new()
	hook_mat.albedo_color = Color(0.6, 0.62, 0.7)
	var ball := SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.28
	var bm := MeshInstance3D.new()
	bm.mesh = ball
	bm.material_override = hook_mat
	_hook.add_child(bm)
	var claw := CylinderMesh.new()
	claw.top_radius = 0.16
	claw.bottom_radius = 0.02
	claw.height = 0.3
	var km := MeshInstance3D.new()
	km.mesh = claw
	km.material_override = hook_mat
	km.position = Vector3(0, -0.25, 0)
	km.rotation_degrees.x = 180
	_hook.add_child(km)
	_boom_tip.add_child(_hook)
	_set_rise(0.4)
	_set_cable(0.0)


func rescue(player: CharacterBody3D, info: Dictionary) -> void:
	## The full rescue sequence: stand up beside the splash, hook the radish,
	## lift, carry over to the island, float to the side of the platform,
	## swing the jib over the top, lower them gently onto it, then fold away.
	## `info` carries: respawn (above the platform top), stand (a water spot
	## beside the platform) and jib (the arm reach from stand to platform).
	_home = info["respawn"]
	_stand = info["stand"]
	_jib_len = float(info.get("jib", JIB_LEN_DEFAULT))
	_from = global_position
	# The mast top ends up a little above the platform top, so the crane and
	# its jib always stay clear of the island.
	_mast_max = maxf(_home.y + 2.5 - Player.WATER_Y, 9.0)

	# Build the jib arm to reach from the side position to the platform centre.
	var boom_mat := StandardMaterial3D.new()
	boom_mat.albedo_color = Color(0.9, 0.55, 0.15)
	var boom := BoxMesh.new()
	boom.size = Vector3(_jib_len, 0.22, 0.22)
	var bm := MeshInstance3D.new()
	bm.mesh = boom
	bm.material_override = boom_mat
	bm.position = Vector3(_jib_len / 2.0, 0, 0)
	_boom_pitch.add_child(bm)
	_boom_tip.position = Vector3(_jib_len, 0, 0)

	# Aim the jib at the platform (from where the crane will float).
	var to_plat := _home - _stand
	to_plat.y = 0
	if to_plat.length_squared() > 0.0001:
		_boom_yaw.rotation.y = atan2(-to_plat.z, to_plat.x)

	# Cable length that parks the hook just above the platform top.
	var drop_len := _mast_max - (_home.y + 1.2 - Player.WATER_Y)

	var tw := create_tween()

	# 1. The crane stands up out of the water while the hook lowers toward the
	#    bobbing radish at the splash point.
	tw.set_parallel(true)
	tw.tween_method(_set_rise, 0.4, _mast_max, 0.5)
	tw.tween_method(_set_cable, 0.0, _mast_max + _jib_len - 0.3, 0.5)

	# 2. Hook them.
	tw.chain().tween_callback(func():
		player.grabbed = true
		var p := player.get_parent()
		if p:
			p.remove_child(player)
		_hook.add_child(player)
		player.position = Vector3(0, -0.35, 0))

	# 3. Lift high above the waves — the radish rides under the folded jib.
	tw.chain().tween_method(_set_cable, _mast_max + _jib_len - 0.3, 0.35, 0.7)

	# 4. Carry over to the water beside the island.
	tw.chain().tween_method(_carry, 0.0, 1.0, 0.9)

	# 5. Swing the jib down over the platform — the radish arcs gently above it.
	tw.chain().tween_method(_swing, PI / 2.0, 0.0, 0.7)

	# 6. Lower them to just above the platform top.
	tw.chain().tween_method(_set_cable, 0.35, drop_len, 0.45)

	# 7. Release them onto the island and tell the game we're done.
	tw.chain().tween_callback(func():
		var p := player.get_parent()
		if p:
			p.remove_child(player)
		get_parent().add_child(player)
		# Drop onto the island's CURRENT top, a little above it so the radish
		# settles gently. A drifting island may have swayed since the rescue
		# began, so re-check now rather than trusting the splash-time point —
		# this guarantees a landing on solid ground, never back in the sea.
		player.global_position = _current_island_top() + Vector3(0, 1.2, 0)
		player.velocity = Vector3.ZERO
		player.grabbed = false
		player.rescued = false
		player.invincible_for = 1.5
		var game := get_tree().get_first_node_in_group("game")
		if game:
			game.finish_rescue())

	# 8. Fold the jib back up, retract the cable and sink back into the sea.
	tw.chain().tween_method(_set_cable, drop_len, 0.2, 0.4)
	tw.chain().tween_method(_swing, 0.0, PI / 2.0, 0.4)
	tw.chain().tween_property(self, "position:y", position.y - 4.0, 0.6)
	tw.chain().tween_callback(queue_free)


func _current_island_top() -> Vector3:
	## The top of whichever island is nearest right now. Islands drift (levels
	## 3+), so the spot beside the platform chosen when the rescue started may
	## no longer be beside it — re-find the nearest island at drop time so the
	## radish always lands on solid ground.
	var best: Node3D = null
	var best_d := 1e18
	for p in get_tree().get_nodes_in_group("platform"):
		var d := Vector2(p.global_position.x - _stand.x,
			p.global_position.z - _stand.z).length_squared()
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return _home
	var size: Vector3 = best.get_meta("size", Vector3(5.0, 1.0, 5.0))
	return best.get_meta("respawn_point",
		best.global_position + Vector3(0, size.y / 2.0, 0))


func _carry(t: float) -> void:
	## Glide across the water to the spot beside the platform.
	position = _from.lerp(_stand, t)


func _set_rise(h: float) -> void:
	## Grow the mast to height `h` and ride the jib up with its top.
	_mast.scale.y = h
	_mast.position.y = h / 2.0
	_boom_yaw.position.y = h


func _swing(pitch: float) -> void:
	## Fold (PI/2, straight up) or extend (0, horizontal) the jib arm.
	_boom_pitch.rotation.z = pitch


func _set_cable(len: float) -> void:
	## Hang the cable (and hook) `len` metres below the jib tip.
	_cable.scale.y = maxf(len, 0.01)
	_cable.position.y = -len / 2.0
	_hook.position.y = -len