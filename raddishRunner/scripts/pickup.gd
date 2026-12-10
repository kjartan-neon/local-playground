class_name Pickup
extends Area3D
## Grabby bonus things that sit on the islands: gold coins now, hearts and
## power-ups later. Everything here is purely beneficial — it can never hurt
## the radish, and (being an area) it never blocks movement.

var kind := "coin"
var taken := false
var _t := randf() * TAU

var model: Node3D


func _ready() -> void:
	add_to_group("pickup")
	collision_layer = 0
	collision_mask = 1  # only sees the player's sensor layer

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.75
	shape.shape = sphere
	add_child(shape)

	model = _build_model()
	add_child(model)
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	if taken:
		return
	_t += delta
	if kind == "bounce":
		return  # shrooms stay rooted — only squash when boinged
	# Gentle spin + bob so it catches the eye from a distance.
	model.rotation.y = _t * 2.2
	model.position.y = 0.1 + abs(sin(_t * 2.0)) * 0.18


func _on_area_entered(area: Area3D) -> void:
	if not area.is_in_group("player"):
		return
	if kind == "bounce":
		# A bounce shroom only fires when the radish lands ON it from above
		# (falling), never when merely walking past on flat ground. The area
		# that enters is the player's sensor — its parent is the radish body.
		var body: Node3D = area.get_parent()
		if body is CharacterBody3D and body.has_method("bounce"):
			var vel = body.get("velocity")
			if vel is Vector3 and vel.y < -0.5 and \
					global_position.y < body.global_position.y:
				body.call("bounce", 13.5)
				Sfx.jump()
				_squash_anim()
		return
	if taken:
		return
	taken = true
	var game := get_tree().get_first_node_in_group("game")
	match kind:
		"coin":
			Sfx.coin()
			if game:
				game.on_coin(global_position)
		"heart":
			Sfx.collect(3)
			if game:
				game.on_heart(global_position)
		"shield":
			Sfx.collect(2)
			if game:
				game.on_shield(global_position)
		"magnet":
			Sfx.collect(2)
			if game:
				game.on_magnet(global_position)
		"speed":
			Sfx.collect(2)
			if game:
				game.on_speed(global_position)
		"clock":
			Sfx.collect(2)
			if game:
				game.on_clock(global_position)
		"clover":
			Sfx.clear()
			if game:
				game.on_clover(global_position)
	_free_pop()


func _squash_anim() -> void:
	## Squash-and-stretch pop when the radish boings off the cap.
	var tw := create_tween()
	tw.tween_property(model, "scale:y", 0.5, 0.08)
	tw.tween_property(model, "scale:y", 1.0, 0.25).set_ease(Tween.EASE_OUT)


func _free_pop() -> void:
	## Happy pop: grow, float up, vanish.
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(1.5, 1.5, 1.5), 0.3)
	tw.tween_property(self, "position:y", position.y + 1.0, 0.4)
	tw.chain().tween_interval(0.2)
	tw.tween_callback(queue_free)


func _build_model() -> Node3D:
	var root := Node3D.new()
	root.name = "PickupModel"
	match kind:
		"coin":
			_build_coin(root)
		"heart":
			_build_heart(root)
		"shield":
			_build_shield(root)
		"bounce":
			_build_bounce(root)
		"magnet":
			_build_magnet(root)
		"speed":
			_build_speed(root)
		"clock":
			_build_clock(root)
		"clover":
			_build_clover(root)
		_:
			_build_coin(root)
	return root


static func _build_coin(root: Node3D) -> void:
	## An upright golden coin with a soft glow.
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.82, 0.2)
	gold.roughness = 0.35
	gold.metallic = 0.5
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.65, 0.1)
	gold.emission_energy_multiplier = 0.6

	var disc := CylinderMesh.new()
	disc.top_radius = 0.28
	disc.bottom_radius = 0.28
	disc.height = 0.06
	var dm := MeshInstance3D.new()
	dm.mesh = disc
	dm.material_override = gold
	dm.rotation.x = PI / 2.0  # stand the coin upright
	root.add_child(dm)


static func _build_heart(root: Node3D) -> void:
	## A plump red heart made of three spheres — an extra life on the island.
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.95, 0.25, 0.35)
	red.roughness = 0.45
	red.emission_enabled = true
	red.emission = Color(0.8, 0.1, 0.2)
	red.emission_energy_multiplier = 0.5

	for side in [-1, 1]:
		var lobe := SphereMesh.new()
		lobe.radius = 0.16
		lobe.height = 0.32
		var lm := MeshInstance3D.new()
		lm.mesh = lobe
		lm.material_override = red
		lm.position = Vector3(side * 0.11, 0.12, 0)
		root.add_child(lm)

	var tip := CylinderMesh.new()
	tip.top_radius = 0.24
	tip.bottom_radius = 0.0
	tip.height = 0.3
	var tm := MeshInstance3D.new()
	tm.mesh = tip
	tm.material_override = red
	tm.rotation.x = PI  # point downward
	tm.position = Vector3(0, -0.1, 0)
	root.add_child(tm)


static func _build_shield(root: Node3D) -> void:
	## A bubbly blue orb — grab it to wrap the radish in a protective bubble.
	var bub := StandardMaterial3D.new()
	bub.albedo_color = Color(0.55, 0.85, 1.0, 0.55)
	bub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bub.roughness = 0.1
	bub.emission_enabled = true
	bub.emission = Color(0.4, 0.7, 1.0)
	bub.emission_energy_multiplier = 0.8

	var sph := SphereMesh.new()
	sph.radius = 0.32
	sph.height = 0.64
	var sm := MeshInstance3D.new()
	sm.mesh = sph
	sm.material_override = bub
	root.add_child(sm)

	# A tiny highlight so it reads as a bubble.
	var shine := SphereMesh.new()
	shine.radius = 0.07
	shine.height = 0.08
	var hm := MeshInstance3D.new()
	hm.mesh = shine
	hm.material_override = StandardMaterial3D.new()
	hm.material_override.albedo_color = Color.WHITE
	hm.position = Vector3(-0.12, 0.14, 0.12)
	root.add_child(hm)


static func _build_bounce(root: Node3D) -> void:
	## A big springy toadstool — land on the cap from above and boing!
	var stem := CylinderMesh.new()
	stem.top_radius = 0.16
	stem.bottom_radius = 0.2
	stem.height = 0.35
	var sm := MeshInstance3D.new()
	sm.mesh = stem
	sm.material_override = StandardMaterial3D.new()
	sm.material_override.albedo_color = Color(0.95, 0.9, 0.78)
	sm.position = Vector3(0, 0.17, 0)
	root.add_child(sm)

	var cap := SphereMesh.new()
	cap.radius = 0.5
	cap.height = 0.5
	var cm := MeshInstance3D.new()
	cm.mesh = cap
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.95, 0.45, 0.25)
	cap_mat.roughness = 0.5
	cm.material_override = cap_mat
	cm.position = Vector3(0, 0.42, 0)
	cm.scale = Vector3(1.0, 0.75, 1.0)
	root.add_child(cm)

	# Pale speckles so it reads as a friendly bouncy shroom.
	var spot_mat := StandardMaterial3D.new()
	spot_mat.albedo_color = Color(1.0, 0.95, 0.85)
	for i in 4:
		var spot := SphereMesh.new()
		spot.radius = 0.07
		spot.height = 0.05
		var pm := MeshInstance3D.new()
		pm.mesh = spot
		pm.material_override = spot_mat
		var ang := i * TAU / 4.0 + 0.4
		pm.position = Vector3(sin(ang) * 0.3, 0.55, cos(ang) * 0.3)
		root.add_child(pm)


static func _build_magnet(root: Node3D) -> void:
	## A horseshoe magnet — grab it and nearby veggies float over to the
	## radish for a few seconds. No hopping required.
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.9, 0.2, 0.2)
	red.roughness = 0.4
	var tip := StandardMaterial3D.new()
	tip.albedo_color = Color(0.9, 0.9, 0.95)
	tip.roughness = 0.3
	tip.metallic = 0.6

	# The horseshoe: a torus cut in look via two legs + an arc of segments.
	var arc := TorusMesh.new()
	arc.inner_radius = 0.2
	arc.outer_radius = 0.32
	var am := MeshInstance3D.new()
	am.mesh = arc
	am.material_override = red
	am.rotation.x = PI / 2.0
	am.position = Vector3(0, 0.3, 0)
	root.add_child(am)

	for side in [-1, 1]:
		var leg := CylinderMesh.new()
		leg.top_radius = 0.12
		leg.bottom_radius = 0.12
		leg.height = 0.24
		var lm := MeshInstance3D.new()
		lm.mesh = leg
		lm.material_override = red
		lm.position = Vector3(side * 0.26, 0.14, 0)
		root.add_child(lm)
		var cap := CylinderMesh.new()
		cap.top_radius = 0.12
		cap.bottom_radius = 0.12
		cap.height = 0.1
		var cm := MeshInstance3D.new()
		cm.mesh = cap
		cm.material_override = tip
		cm.position = Vector3(side * 0.26, 0.02, 0)
		root.add_child(cm)


static func _build_speed(root: Node3D) -> void:
	## A pair of speedy winged sneakers — grab them for a burst of speed.
	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.25, 0.55, 0.95)
	shoe_mat.roughness = 0.5
	var sole_mat := StandardMaterial3D.new()
	sole_mat.albedo_color = Color(0.95, 0.95, 0.98)
	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = Color(1.0, 0.9, 0.4)
	wing_mat.emission_enabled = true
	wing_mat.emission = Color(1.0, 0.8, 0.3)
	wing_mat.emission_energy_multiplier = 0.8

	for side in [-1, 1]:
		var shoe := BoxMesh.new()
		shoe.size = Vector3(0.16, 0.12, 0.34)
		var sm := MeshInstance3D.new()
		sm.mesh = shoe
		sm.material_override = shoe_mat
		sm.position = Vector3(side * 0.14, 0.1, 0)
		sm.rotation.y = side * 0.25
		root.add_child(sm)

		var sole := BoxMesh.new()
		sole.size = Vector3(0.18, 0.05, 0.36)
		var om := MeshInstance3D.new()
		om.mesh = sole
		om.material_override = sole_mat
		om.position = Vector3(side * 0.14, 0.03, 0)
		om.rotation.y = side * 0.25
		root.add_child(om)

		var wing := BoxMesh.new()
		wing.size = Vector3(0.04, 0.1, 0.16)
		var wm := MeshInstance3D.new()
		wm.mesh = wing
		wm.material_override = wing_mat
		wm.position = Vector3(side * 0.24, 0.18, -0.06)
		wm.rotation.z = side * 0.5
		root.add_child(wm)


static func _build_clock(root: Node3D) -> void:
	## A golden pocket watch — grab it and the veggie combo stops ticking.
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.3)
	gold.roughness = 0.35
	gold.metallic = 0.5
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.7, 0.2)
	gold.emission_energy_multiplier = 0.5

	var face := CylinderMesh.new()
	face.top_radius = 0.26
	face.bottom_radius = 0.26
	face.height = 0.06
	var fm := MeshInstance3D.new()
	fm.mesh = face
	fm.material_override = gold
	fm.rotation.x = PI / 2.0
	root.add_child(fm)

	# White face inset.
	var dial := CylinderMesh.new()
	dial.top_radius = 0.21
	dial.bottom_radius = 0.21
	dial.height = 0.02
	var dm := MeshInstance3D.new()
	dm.mesh = dial
	dm.material_override = StandardMaterial3D.new()
	dm.material_override.albedo_color = Color(0.98, 0.96, 0.9)
	dm.rotation.x = PI / 2.0
	dm.position = Vector3(0, 0, 0.04)
	root.add_child(dm)

	# Two little hands.
	var hand_mat := StandardMaterial3D.new()
	hand_mat.albedo_color = Color(0.2, 0.2, 0.25)
	var hour := BoxMesh.new()
	hour.size = Vector3(0.03, 0.12, 0.02)
	var hm := MeshInstance3D.new()
	hm.mesh = hour
	hm.material_override = hand_mat
	hm.position = Vector3(0, 0.05, 0.06)
	root.add_child(hm)
	var minute := BoxMesh.new()
	minute.size = Vector3(0.03, 0.18, 0.02)
	var mm := MeshInstance3D.new()
	mm.mesh = minute
	mm.material_override = hand_mat
	mm.position = Vector3(0.06, 0.03, 0.06)
	mm.rotation.z = -1.1
	root.add_child(mm)

	# The little crown on top.
	var crown := CylinderMesh.new()
	crown.top_radius = 0.05
	crown.bottom_radius = 0.05
	crown.height = 0.06
	var cm := MeshInstance3D.new()
	cm.mesh = crown
	cm.material_override = gold
	cm.position = Vector3(0, 0.3, 0)
	root.add_child(cm)


static func _build_clover(root: Node3D) -> void:
	## A four-leaf clover — grab it and fortune picks you a surprise gift.
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.3, 0.8, 0.35)
	green.roughness = 0.5
	green.emission_enabled = true
	green.emission = Color(0.2, 0.7, 0.25)
	green.emission_energy_multiplier = 0.5

	for i in 4:
		var leaf := SphereMesh.new()
		leaf.radius = 0.14
		leaf.height = 0.14
		var lm := MeshInstance3D.new()
		lm.mesh = leaf
		lm.material_override = green
		var ang := i * TAU / 4.0 + PI / 4.0
		lm.position = Vector3(sin(ang) * 0.15, 0.1, cos(ang) * 0.15)
		lm.scale = Vector3(1.0, 0.4, 1.3)
		lm.rotation.y = -ang
		root.add_child(lm)

	# A little stem curl.
	var stem := CylinderMesh.new()
	stem.top_radius = 0.03
	stem.bottom_radius = 0.03
	stem.height = 0.22
	var sm := MeshInstance3D.new()
	sm.mesh = stem
	sm.material_override = green
	sm.position = Vector3(0.04, -0.05, 0.04)
	sm.rotation.z = 0.35
	root.add_child(sm)