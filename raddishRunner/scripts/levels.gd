class_name Levels
extends RefCounted
## Builds all ten levels. Levels 1-2 are handcrafted (Sunny Sprout Meadow and
## Wiggly Windy Ridge); levels 3-10 are generated procedurally from a fixed
## seed, so every playthrough gets the same fair, gradually harder islands.

const CrabScript := preload("res://scripts/crab.gd")
const NatureScript := preload("res://scripts/nature.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const PlatformMoverScript := preload("res://scripts/platform_mover.gd")

# Deliberately mid-to-dark tones: bright pastel albedos blow out to white
# under the sky light, which washed every island out. These read as their
# intended hues instead.
const PALETTES: Array[Color] = [
	Color(0.32, 0.62, 0.24),  # 1: meadow green
	Color(0.48, 0.56, 0.42),  # 2: ridge stone
	Color(0.82, 0.66, 0.38),  # 3: sunny sand
	Color(0.80, 0.42, 0.38),  # 4: coral
	Color(0.28, 0.54, 0.36),  # 5: moss
	Color(0.86, 0.58, 0.32),  # 6: sunset
	Color(0.58, 0.74, 0.82),  # 7: foam
	Color(0.50, 0.54, 0.82),  # 8: starlit sky
	Color(0.32, 0.62, 0.70),  # 9: wavy teal
	Color(0.82, 0.82, 0.90),  # 10: cloud white
]

static func build(level_index: int, world: Node3D, game: Node) -> Dictionary:
	match level_index:
		0:
			return _build_meadow(world)
		1:
			return _build_ridge(world)
		_:
			return _build_procedural(level_index, world)


static func make_platform(pos: Vector3, size: Vector3, top_color: Color,
		motion: Dictionary = {}) -> PhysicsBody3D:
	## Builds one floating island. Pass a `motion` dictionary with an `amp`
	## vector (plus optional `speed`/`phase`) to make the island drift; leave it
	## empty for a still island. Drifting islands are AnimatableBody3D platforms
	## (see PlatformMover) so riders are carried along; still islands are the
	## classic StaticBody3D.
	var amp: Vector3 = motion.get("amp", Vector3.ZERO)
	var moving: bool = amp.length_squared() > 0.0001
	var body: PhysicsBody3D
	var mover = null  # set only for a drifting island
	if moving:
		mover = PlatformMoverScript.new()
		body = mover
	else:
		body = StaticBody3D.new()
	# Tagged so the game can find the nearest island when the radish splashes.
	body.add_to_group("platform")
	# Top-center of the collision box — where a rescued radish gets dropped.
	body.set_meta("respawn_point", pos + Vector3(0, size.y / 2.0, 0))
	# Footprint, so the crane knows how far to the side it must float.
	body.set_meta("size", size)

	var dirt_mat := StandardMaterial3D.new()
	dirt_mat.albedo_color = Color(0.55, 0.38, 0.25)
	dirt_mat.roughness = 0.9

	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = dirt_mat
	body.add_child(mesh)

	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = top_color
	grass_mat.roughness = 0.85

	var grass := BoxMesh.new()
	grass.size = Vector3(size.x * 1.04, size.y * 0.35, size.z * 1.04)
	var gmesh := MeshInstance3D.new()
	gmesh.mesh = grass
	gmesh.material_override = grass_mat
	gmesh.position = Vector3(0, size.y * 0.4, 0)
	body.add_child(gmesh)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)

	body.position = pos
	if mover != null:
		mover.configure(pos, size, amp,
			float(motion.get("speed", 1.0)), float(motion.get("phase", 0.0)))
	return body


# ---------------------------------------------------------------- island drift

static func _motion_for(i: int, count: int, level_index: int,
		rng: RandomNumberGenerator) -> Dictionary:
	## Decides how island `i` drifts. The launch island (0) and the bunny's
	## island (count-1) stay put — a steady place to start and a steady goal to
	## reach. Every other island now travels a generous distance in BOTH
	## left/right and up/down, so the whole archipelago feels alive and spread
	## out. The level still picks a character (which axis leads), the drift runs
	## as a travelling wave so neighbours move together, and hops stay fair.
	if i == 0 or i == count - 1:
		return {}
	var ramp := clampf(float(level_index - 2) / 7.0, 0.0, 1.0)
	var liveliness := 0.85 + ramp * 0.25  # gentle at level 3, livelier by level 10
	var style := (level_index - 2) % 3    # 0 side-to-side leads, 1 up-down leads, 2 mixed
	var amp_x := 0.0
	var amp_y := 0.0
	var speed := 0.8
	match style:
		0:  # slides side to side, with a gentle bob up and down
			amp_x = rng.randf_range(1.2, 1.6) * liveliness
			amp_y = rng.randf_range(0.5, 0.8) * liveliness
			speed = rng.randf_range(0.6, 1.0) * liveliness
		1:  # floats up and down, with a gentle slide left and right
			amp_y = rng.randf_range(1.0, 1.35) * liveliness
			amp_x = rng.randf_range(0.5, 0.8) * liveliness
			speed = rng.randf_range(0.5, 0.8) * liveliness
		2:  # wanders in a loop — left/right and up/down equally
			amp_x = rng.randf_range(1.0, 1.4) * liveliness
			amp_y = rng.randf_range(0.7, 1.0) * liveliness
			speed = rng.randf_range(0.55, 0.9) * liveliness
	# Travelling wave down the archipelago, with a little jitter so it never
	# looks mechanical.
	var phase := i * 0.65 + rng.randf_range(-0.35, 0.35)
	return {
		"amp": Vector3(amp_x, amp_y, 0.0),
		"speed": speed,
		"phase": phase,
	}


# ---------------------------------------------------------------- Level 1

static func _build_meadow(world: Node3D) -> Dictionary:
	var player := Player.new()
	player.name = "Player"
	world.add_child(player)

	var start := Vector3(0, 1.6, 10)
	var green := Color(0.45, 0.78, 0.32)

	# Main path: a gentle chain of islands heading -Z.
	var spots: Array[Vector3] = [
		Vector3(0, 0, 10),
		Vector3(0, 0.4, 3),
		Vector3(4, 0.8, -3),
		Vector3(-2, 1.2, -8),
		Vector3(3, 1.6, -14),
		Vector3(-3, 2.0, -19),
		Vector3(0, 2.4, -25),
	]
	for i in spots.size():
		var s := spots[i]
		var w := 7.0 if i == 0 else 5.5
		world.add_child(make_platform(s, Vector3(w, 1.0, w), green))

	# A side island for an extra veggie (rewards exploring).
	world.add_child(make_platform(Vector3(-5.5, 0.5, 2), Vector3(4, 1, 4), green))

	# Decorations: trees + flowers on the big islands.
	for i in spots.size():
		if i % 2 == 0:
			_decorate(world, spots[i] + Vector3(1.8, 0.5, 1.4))

	# Grass tufts scatter across every island, kept inside the edges.
	var tuft_rng := RandomNumberGenerator.new()
	tuft_rng.seed = 777001
	for i in spots.size():
		_scatter_tufts(world, spots[i], 7.0 if i == 0 else 5.5, tuft_rng, 9)
		_scatter_flowers(world, spots[i], 7.0 if i == 0 else 5.5, tuft_rng)
		_scatter_rocks(world, spots[i], 7.0 if i == 0 else 5.5, tuft_rng, 3)
		_scatter_mushrooms(world, spots[i], 7.0 if i == 0 else 5.5, tuft_rng, 3)
		if i % 2 == 0:
			_place_bushes(world, spots[i], 7.0 if i == 0 else 5.5, tuft_rng, 2)
	_scatter_tufts(world, Vector3(-5.5, 0.5, 2), 4.0, tuft_rng, 5)
	_scatter_flowers(world, Vector3(-5.5, 0.5, 2), 4.0, tuft_rng)
	_scatter_rocks(world, Vector3(-5.5, 0.5, 2), 4.0, tuft_rng, 2)
	_scatter_mushrooms(world, Vector3(-5.5, 0.5, 2), 4.0, tuft_rng, 2)
	_add_butterflies(world, spots, tuft_rng, 3)
	_add_birds(world, spots, tuft_rng, 2)
	_add_petals(world, spots, tuft_rng, 8,
		[Color(1.0, 0.75, 0.85), Color(1.0, 0.9, 0.5), Color(0.85, 0.95, 0.75)])
	_place_pond(world, spots[0], Vector3(-1.6, 0.5, 1.4), tuft_rng)
	_hang_vines(world, spots[1], 5.5, tuft_rng, 2)
	_hang_vines(world, spots[3], 5.5, tuft_rng, 2)
	_hang_vines(world, spots[5], 5.5, tuft_rng, 2)
	_add_float_rocks(world, spots[2], tuft_rng, 2)
	_add_float_rocks(world, spots[4], tuft_rng, 2)
	_add_float_rocks(world, spots[6], tuft_rng, 2)
	_scatter_coins(world, spots, tuft_rng, 6)
	_scatter_coins(world, [Vector3(-5.5, 0.5, 2)], tuft_rng, 2)
	_scatter_bounce(world, [spots[0]], tuft_rng, 1)

	var kinds := ["carrot", "tomato", "corn", "eggplant"]
	var veggie_spots := [
		Vector3(0, 1.3, 7),
		Vector3(0.5, 1.7, 1.5),
		Vector3(4, 2.1, -3),
		Vector3(-2, 2.5, -8),
		Vector3(3, 2.9, -14),
		Vector3(-5.5, 1.3, 2),  # on the side island
	]
	var count := 0
	for v in veggie_spots:
		var veg := Veggie.new()
		veg.kind = kinds[count % kinds.size()]
		veg.position = v
		world.add_child(veg)
		count += 1

	# The goal bunny waits at its post near the middle of the level.
	var rabbit := Rabbit.new()
	rabbit.position = Vector3(0, 2.2, -6)
	world.add_child(rabbit)

	player.home = start
	return {"player": player, "start": start, "veggies": count}


# ---------------------------------------------------------------- Level 2

static func _build_ridge(world: Node3D) -> Dictionary:
	var player := Player.new()
	player.name = "Player"
	world.add_child(player)

	var start := Vector3(0, 1.6, 12)
	var stone := Color(0.62, 0.72, 0.55)

	# Zig-zag climb up the ridge: smaller platforms, bigger gaps.
	var spots: Array[Vector3] = [
		Vector3(0, 0, 12),
		Vector3(4, 0.6, 7),
		Vector3(-3, 1.2, 3),
		Vector3(2, 1.8, -2),
		Vector3(-4, 2.4, -6),
		Vector3(0, 3.0, -11),
		Vector3(5, 3.6, -15),
		Vector3(-2, 4.2, -19),
		Vector3(1, 4.8, -24),
	]
	for i in spots.size():
		var s := spots[i]
		var w := 6.0 if i == 0 else 4.2
		world.add_child(make_platform(s, Vector3(w, 1.0, w), stone))

	for i in spots.size():
		if i % 3 == 0:
			_decorate(world, spots[i] + Vector3(1.3, 0.5, -1.2))

	var tuft_rng := RandomNumberGenerator.new()
	tuft_rng.seed = 777002
	for i in spots.size():
		_scatter_tufts(world, spots[i], 6.0 if i == 0 else 4.2, tuft_rng, 7)
		_scatter_flowers(world, spots[i], 6.0 if i == 0 else 4.2, tuft_rng)
		_scatter_rocks(world, spots[i], 6.0 if i == 0 else 4.2, tuft_rng, 3)
		_scatter_mushrooms(world, spots[i], 6.0 if i == 0 else 4.2, tuft_rng, 2)
		if i % 3 == 1:
			_place_bushes(world, spots[i], 6.0 if i == 0 else 4.2, tuft_rng, 1)
		if i % 3 == 2:
			_add_float_rocks(world, spots[i], tuft_rng, 2)
	_add_butterflies(world, spots, tuft_rng, 2)
	_add_petals(world, spots, tuft_rng, 6,
		[Color(0.95, 0.6, 0.25), Color(0.9, 0.45, 0.2), Color(0.95, 0.75, 0.35)])
	_scatter_coins(world, spots, tuft_rng, 5)
	_scatter_hearts(world, spots, tuft_rng, 1)
	_scatter_shields(world, spots, tuft_rng, 1)
	_scatter_bounce(world, [spots[0]], tuft_rng, 1)
	_scatter_magnets(world, spots, tuft_rng, 1)
	_scatter_speeds(world, spots, tuft_rng, 1)
	_scatter_clocks(world, spots, tuft_rng, 1)
	_scatter_clovers(world, spots, tuft_rng, 1)

	# One pinchy crab guards the middle of the ridge — a first taste of danger
	# that is easy to hop over. It stays leashed to its patch of the island.
	var crab := CrabScript.new()
	crab.position = Vector3(-3.6, 2.9, -6.2)
	world.add_child(crab)

	var kinds := ["carrot", "tomato", "corn", "eggplant"]
	var veggie_spots := [
		Vector3(4, 1.9, 7),
		Vector3(-3, 2.5, 3),
		Vector3(2, 3.1, -2),
		Vector3(-4, 3.7, -6),
		Vector3(0, 4.3, -11),
		Vector3(5, 4.9, -15),
		Vector3(-2, 5.5, -19),
		Vector3(1, 6.1, -24),
	]
	var count := 0
	for v in veggie_spots:
		var veg := Veggie.new()
		veg.kind = kinds[count % kinds.size()]
		veg.position = v
		world.add_child(veg)
		count += 1

	# Two goal bunnies wait at their posts on the ridge — reaching either one
	# after all veggies are saved completes the level.
	var r1 := Rabbit.new()
	r1.position = Vector3(-4.5, 2.5, 4.5)
	world.add_child(r1)
	var r2 := Rabbit.new()
	r2.position = Vector3(1.5, 4.6, -12.5)
	world.add_child(r2)

	player.home = start
	return {"player": player, "start": start, "veggies": count}


# ---------------------------------------------------------------- Generated levels (3-10)

static func _build_procedural(level_index: int, world: Node3D) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242 + level_index * 9781  # fixed seed — same level every time

	var player := Player.new()
	player.name = "Player"
	world.add_child(player)

	var grass := PALETTES[level_index % PALETTES.size()]
	var platform_count := 9 + (level_index - 2) / 2
	var veg_count := clampi(6 + (level_index - 2) / 3, 6, 9)

	# A winding path of islands heading -Z, gently climbing. The zig-zag is wide
	# (like the handcrafted levels 1-2) so the archipelago feels spread out and
	# varied. Islands are generous, so edge-to-edge gaps stay well inside the
	# radish's hop range (speed 7, jump 10 → ~5.8 m, plus an air-jump and glide).
	var pos := Vector3(0, 0, 10 + level_index)
	var spots: Array[Vector3] = [pos]
	var side_sign := 1.0 if rng.randf() < 0.5 else -1.0
	for i in platform_count - 1:
		var dz := -(4.6 + rng.randf() * 1.1)
		var dx := rng.randf_range(2.4, 4.0) * side_sign
		side_sign = -side_sign
		pos += Vector3(dx, rng.randf_range(0.3, 0.75), dz)
		spots.append(pos)

	var widths: Array[float] = []
	var islands: Array[Node3D] = []
	for i in platform_count:
		var w := 6.5 if i == 0 else clampf(rng.randf_range(5.2, 6.2) - level_index * 0.10, 4.4, 6.2)
		if i == platform_count - 1:
			w += 1.5  # the bunny's island is extra roomy — a forgiving goal.
		widths.append(w)
		# Middle islands drift (levels 3+); start and bunny islands stay put.
		var motion := _motion_for(i, platform_count, level_index, rng)
		var island := make_platform(spots[i], Vector3(w, 1.0, w), grass, motion)
		world.add_child(island)
		islands.append(island)

	# Veggies spread evenly along the path — the final island is saved for
	# the bunny. Each veggie rides its island, so a drifting island carries its
	# veggies along too. No tricky side jumps: the zig-zag climb is the challenge.
	var kinds := ["carrot", "tomato", "corn", "eggplant"]
	var count := 0
	for i in range(1, mini(veg_count + 1, platform_count - 1)):
		var veg := Veggie.new()
		veg.kind = kinds[count % kinds.size()]
		veg.position = Vector3(rng.randf_range(-0.6, 0.6), 1.2, rng.randf_range(-0.6, 0.6))
		islands[i].add_child(veg)
		count += 1

	# Decorations every third island — sandy islands grow palms, mossy and
	# starlit islands grow pines, the rest mix round and birch trees.
	var tree_kind := ""
	if level_index in [2, 5]:
		tree_kind = "palm"
	elif level_index in [4, 7]:
		tree_kind = "pine"
	elif level_index == 3:
		tree_kind = "cactus"
	# Decorations are parented to their island (local offsets) so a drifting
	# island carries its trees, flowers and rocks along with it.
	for i in platform_count:
		if i % 3 == 0:
			_decorate(islands[i], Vector3(1.4, 0.5, -1.0), tree_kind)

	# Wildflower colors follow each level's theme; empty means the cheerful
	# defaults.
	var flower_colors: Array[Color] = []
	match level_index:
		3:  # Coral Crab Cove — coral pinks
			flower_colors = [Color(1.0, 0.5, 0.55), Color(1.0, 0.7, 0.6), Color(0.95, 0.45, 0.5)]
		4:  # Mossy Stone Steps — pale meadow tones
			flower_colors = [Color(0.95, 0.95, 0.8), Color(0.8, 0.9, 0.5), Color(1.0, 0.85, 0.4)]
		7:  # Starry Sky Spiral — moonlit blues and violets
			flower_colors = [Color(0.6, 0.65, 1.0), Color(0.75, 0.55, 1.0), Color(0.55, 0.85, 1.0)]
		9:  # Carrot Cloud Top — cloud whites and soft pinks
			flower_colors = [Color(1.0, 1.0, 1.0), Color(1.0, 0.85, 0.9), Color(0.85, 0.95, 1.0)]

	var tuft_rng := RandomNumberGenerator.new()
	tuft_rng.seed = 777003 + level_index
	for i in platform_count:
		_scatter_tufts(islands[i], Vector3.ZERO, widths[i], tuft_rng, 8)
		_scatter_flowers(islands[i], Vector3.ZERO, widths[i], tuft_rng, flower_colors)
		_scatter_rocks(islands[i], Vector3.ZERO, widths[i], tuft_rng, 3)
		# Toadstools love damp moss; they stay away from sand and clouds.
		if level_index not in [2, 5, 9]:
			_scatter_mushrooms(islands[i], Vector3.ZERO, widths[i], tuft_rng, 4 if level_index == 4 else 2)
		if level_index in [2, 3, 5]:
			_scatter_shores(islands[i], Vector3.ZERO, widths[i], tuft_rng, 3)
		if level_index in [6, 9]:
			_ring_clouds(islands[i], Vector3.ZERO, widths[i], tuft_rng, 5)
		if level_index in [0, 4, 7, 8] and i % 2 == 0:
			_hang_vines(islands[i], Vector3.ZERO, widths[i], tuft_rng, 2)
		if i % 2 == 1:
			_add_float_rocks(islands[i], Vector3.ZERO, tuft_rng, 2)
		if i % 2 == 1 and i < platform_count - 1:
			_place_bushes(islands[i], Vector3.ZERO, widths[i], tuft_rng, 1)
	# Day butterflies skip the dim levels — fireflies own the night instead.
	# Butterflies and fireflies ride their island; birds soar over the whole level.
	if level_index not in [5, 7]:
		_add_butterflies(world, spots, tuft_rng, mini(2 + level_index / 4, 3), islands)
	_add_birds(world, spots, tuft_rng, 2)
	if level_index in [5, 7]:
		_add_fireflies(world, spots, tuft_rng, 5, islands)
	if level_index == 5:
		_add_petals(world, spots, tuft_rng, 8,
			[Color(1.0, 0.7, 0.4), Color(0.95, 0.55, 0.3), Color(1.0, 0.85, 0.5)], islands)
	_place_pond(islands[0], Vector3.ZERO, Vector3(-1.5, 0.5, 1.3), tuft_rng)
	_scatter_coins(world, spots, tuft_rng, mini(4 + level_index / 3, 7), islands)
	if level_index >= 3:
		_scatter_hearts(world, spots, tuft_rng, 2 if level_index >= 6 else 1, islands)
	if level_index >= 2:
		_scatter_shields(world, spots, tuft_rng, 1, islands)
	_scatter_bounce(world, [spots[0]], tuft_rng, 1, [islands[0]])
	if level_index >= 4:
		_scatter_bounce(world, spots, tuft_rng, 1, islands)  # one extra mid-path shroom
	if level_index >= 3:
		_scatter_magnets(world, spots, tuft_rng, 1, islands)
	if level_index >= 1:
		_scatter_speeds(world, spots, tuft_rng, 1, islands)
	if level_index >= 5:
		_scatter_clocks(world, spots, tuft_rng, 1, islands)
	if level_index >= 2:
		_scatter_clovers(world, spots, tuft_rng, 1, islands)

	# Pinchy crabs guard the late islands — never on the start island, the
	# bunny's island, or an island that already has a veggie on it (no forced
	# contact), and leashed so they can never wander off the edge.
	var crab_count := mini(1 + (level_index - 2) / 3, 3)
	var crab_islands: Array[int] = []
	for i in range(mini(veg_count + 1, platform_count - 1), platform_count - 1):
		crab_islands.append(i)
	for i in range(crab_islands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = crab_islands[i]
		crab_islands[i] = crab_islands[j]
		crab_islands[j] = tmp
	for k in mini(crab_count, crab_islands.size()):
		var i: int = crab_islands[k]
		# Keep the crab's whole patch on the island: placement radius plus
		# leash must fit inside the platform half-width. The crab is parented to
		# its island (local offset) so it rides along when the island drifts.
		var lim := maxf(0.3, widths[i] / 2.0 - CrabScript.LEASH - 0.5)
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.2, lim)
		var crab := CrabScript.new()
		crab.position = Vector3(sin(ang) * r, 0.5, cos(ang) * r)
		islands[i].add_child(crab)

	# The goal bunny waits on the final island.
	var rabbit := Rabbit.new()
	rabbit.position = spots[platform_count - 1] + Vector3(0, 1.4, 0)
	world.add_child(rabbit)

	var start := spots[0] + Vector3(0, 1.4, 0)
	player.home = start
	return {"player": player, "start": start, "veggies": count}


# ---------------------------------------------------------------- decorations

static func _attach_to_island(hosts: Array, world: Node3D, spots: Array,
		s: int, node: Node3D, offset: Vector3) -> void:
	## Parent `node` to island `hosts[s]` with a local offset when hosts are
	## provided (so it rides along when that island drifts); otherwise parent it
	## to the world at the absolute spot — the levels 1-2 path, where islands
	## never drift. The local position is set before add_child so anything that
	## anchors to its start position (DecoAnim, Crab) picks up the right spot.
	if hosts.size() > s and hosts[s] is Node3D:
		node.position = offset
		(hosts[s] as Node3D).add_child(node)
	else:
		var p: Vector3 = spots[s]
		node.position = p + offset
		world.add_child(node)


static func _scatter_coins(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## A little trail of golden coins scattered across random islands —
	## a bonus for exploring, never required to finish a level.
	for i in count:
		var s: int = rng.randi_range(0, spots.size() - 1)
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.5, 1.8)
		var coin := PickupScript.new()
		coin.kind = "coin"
		_attach_to_island(hosts, world, spots, s, coin,
			Vector3(sin(ang) * r, 1.05, cos(ang) * r))


static func _scatter_hearts(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Extra-life hearts tucked onto the back half of the level, where
	## splashes and pinches hurt the most.
	for i in count:
		var s: int = rng.randi_range(maxi(1, spots.size() / 2), spots.size() - 1)
		var heart := PickupScript.new()
		heart.kind = "heart"
		_attach_to_island(hosts, world, spots, s, heart,
			Vector3(rng.randf_range(-1.5, 1.5), 1.1, rng.randf_range(-1.5, 1.5)))


static func _scatter_clovers(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Lucky clovers tucked along the way — a surprise gift is never a letdown.
	for i in count:
		var s: int = rng.randi_range(0, spots.size() - 1)
		var p := PickupScript.new()
		p.kind = "clover"
		_attach_to_island(hosts, world, spots, s, p,
			Vector3(rng.randf_range(-1.4, 1.4), 1.0, rng.randf_range(-1.4, 1.4)))


static func _scatter_clocks(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Golden pocket watches on the middle islands — keep the combo alive
	## while crossing between veggie clusters.
	for i in count:
		var s: int = rng.randi_range(maxi(1, spots.size() / 3), maxi(1, spots.size() - 2))
		var p := PickupScript.new()
		p.kind = "clock"
		_attach_to_island(hosts, world, spots, s, p,
			Vector3(rng.randf_range(-1.2, 1.2), 1.15, rng.randf_range(-1.2, 1.2)))


static func _scatter_speeds(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Winged sneakers on the wide-open islands — zoom across the big gaps.
	for i in count:
		var s: int = rng.randi_range(0, maxi(1, spots.size() - 2))
		var p := PickupScript.new()
		p.kind = "speed"
		_attach_to_island(hosts, world, spots, s, p,
			Vector3(rng.randf_range(-1.2, 1.2), 1.15, rng.randf_range(-1.2, 1.2)))


static func _scatter_shields(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Shield bubbles on the crab islands — a bubble before the pinch makes
	## the crabs fair game to hop near.
	for i in count:
		var s: int = rng.randi_range(maxi(1, spots.size() / 2), spots.size() - 1)
		var p := PickupScript.new()
		p.kind = "shield"
		_attach_to_island(hosts, world, spots, s, p,
			Vector3(rng.randf_range(-1.2, 1.2), 1.15, rng.randf_range(-1.2, 1.2)))


static func _scatter_bounce(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Springy toadstools standing on island ground — boing up for a fun
	## shortcut or a higher reach. Placed away from island rims.
	for i in count:
		var s: int = rng.randi_range(0, spots.size() - 1)
		var shroom := PickupScript.new()
		shroom.kind = "bounce"
		_attach_to_island(hosts, world, spots, s, shroom,
			Vector3(rng.randf_range(-1.2, 1.2), 0.5, rng.randf_range(-1.2, 1.2)))


static func _scatter_magnets(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Veggie magnets on the busier middle islands — a grab-and-glide assist.
	for i in count:
		var s: int = rng.randi_range(maxi(1, spots.size() / 3), maxi(1, spots.size() - 2))
		var p := PickupScript.new()
		p.kind = "magnet"
		_attach_to_island(hosts, world, spots, s, p,
			Vector3(rng.randf_range(-1.2, 1.2), 1.15, rng.randf_range(-1.2, 1.2)))


static func _scatter_tufts(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## Scatters grass tufts around a platform, evenly spread and inside edges.
	var r_max := maxf(0.4, width / 2.0 - 0.4)
	for i in count:
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * r_max  # sqrt keeps the spread even
		var tuft := NatureScript.grass_tuft(rng)
		tuft.position = center + Vector3(sin(ang) * r, 0.5, cos(ang) * r)
		world.add_child(tuft)


static func _scatter_flowers(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, colors: Array[Color] = []) -> void:
	## One loose patch of wildflowers somewhere on the island.
	var r_max := maxf(0.4, width / 2.0 - 0.6)
	var ang := rng.randf() * TAU
	var r := sqrt(rng.randf()) * r_max
	var patch := NatureScript.flower_patch(rng, rng.randi_range(3, 5), colors)
	patch.position = center + Vector3(sin(ang) * r, 0.5, cos(ang) * r)
	world.add_child(patch)


static func _scatter_rocks(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## A few pebbles clustered near the island's edge, like a tiny beach.
	var r_max := maxf(0.5, width / 2.0 - 0.35)
	var base_ang := rng.randf() * TAU
	for i in count:
		var ang := base_ang + rng.randf_range(-0.5, 0.5)
		var r := r_max * rng.randf_range(0.75, 1.0)
		var rock := NatureScript.rock(rng)
		rock.position = center + Vector3(sin(ang) * r, 0.5, cos(ang) * r)
		world.add_child(rock)


static func _scatter_mushrooms(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## A tiny toadstool cluster tucked toward one side of the island.
	var r_max := maxf(0.4, width / 2.0 - 0.5)
	var base_ang := rng.randf() * TAU
	var base_r := r_max * rng.randf_range(0.3, 0.8)
	var bx := sin(base_ang) * base_r
	var bz := cos(base_ang) * base_r
	for i in count:
		var mush := NatureScript.mushroom(rng)
		mush.position = center + Vector3(
			bx + rng.randf_range(-0.3, 0.3), 0.5, bz + rng.randf_range(-0.3, 0.3))
		world.add_child(mush)


static func _place_bushes(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## Berry bushes in the quieter corners of an island.
	var r_max := maxf(0.5, width / 2.0 - 0.6)
	for i in count:
		var ang := rng.randf() * TAU
		var r := r_max * rng.randf_range(0.4, 0.95)
		var bush := NatureScript.berry_bush(rng)
		bush.position = center + Vector3(sin(ang) * r, 0.5, cos(ang) * r)
		world.add_child(bush)


static func _add_butterflies(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Butterflies flutter above random islands along the path — parented to
	## their island so they ride along when it drifts.
	for i in count:
		var s: int = rng.randi_range(0, spots.size() - 1)
		var b := NatureScript.butterfly(rng)
		b.radius = rng.randf_range(0.9, 1.3)
		_attach_to_island(hosts, world, spots, s, b, Vector3(0, 1.7, 0))


static func _scatter_shores(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## Seashells and starfish scattered along the island's shoreline edge.
	var r_max := maxf(0.5, width / 2.0 - 0.35)
	for i in count:
		var ang := rng.randf() * TAU
		var r := r_max * rng.randf_range(0.7, 1.0)
		var deco: Node3D = NatureScript.shell(rng) if rng.randf() < 0.6 else NatureScript.starfish(rng)
		deco.position = center + Vector3(sin(ang) * r, 0.5, cos(ang) * r)
		world.add_child(deco)


static func _ring_clouds(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## Fluffy puffs hugging the island's rim, so it looks perched on clouds.
	var r := width / 2.0 + 0.35
	for i in count:
		var ang := i * TAU / count + rng.randf() * 0.4
		var puff := NatureScript.cloud_puff(rng)
		puff.position = center + Vector3(sin(ang) * r, rng.randf_range(-0.15, 0.1), cos(ang) * r)
		world.add_child(puff)


static func _add_fireflies(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, hosts: Array = []) -> void:
	## Fireflies drift above random islands on the dim levels — parented to
	## their island so they ride along when it drifts.
	for i in count:
		var s: int = rng.randi_range(0, spots.size() - 1)
		var f := NatureScript.firefly(rng)
		f.radius = rng.randf_range(0.7, 1.4)
		_attach_to_island(hosts, world, spots, s, f,
			Vector3(rng.randf_range(-1.5, 1.5), 1.3, rng.randf_range(-1.5, 1.5)))


static func _place_pond(world: Node3D, center: Vector3, offset: Vector3,
		rng: RandomNumberGenerator) -> void:
	## A lily pond tucked into one corner of an island.
	var pond := NatureScript.pond(rng)
	pond.position = center + offset
	world.add_child(pond)


static func _hang_vines(world: Node3D, center: Vector3, width: float,
		rng: RandomNumberGenerator, count: int) -> void:
	## Vines trailing over the rim of an island, like a floating jungle edge.
	var r := width / 2.0 - 0.05
	for i in count:
		var ang := rng.randf() * TAU
		var v := NatureScript.vine(rng)
		v.position = center + Vector3(sin(ang) * r, 0.45, cos(ang) * r)
		world.add_child(v)


static func _add_float_rocks(world: Node3D, center: Vector3,
		rng: RandomNumberGenerator, count: int) -> void:
	## Little stone shards hovering below an island, like it recently shed
	## pieces — it sells the floating-island fantasy.
	for i in count:
		var rock := NatureScript.float_rock(rng)
		rock.position = center + Vector3(
			rng.randf_range(-1.2, 1.2),
			-1.0 - rng.randf() * 1.2,
			rng.randf_range(-1.2, 1.2))
		rock.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		world.add_child(rock)


static func _add_birds(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int) -> void:
	## A couple of birds soaring in wide circles over the middle of the level.
	var mid := spots.size() / 2
	for i in count:
		var b := NatureScript.bird(rng)
		b.position = spots[mid] + Vector3(rng.randf_range(-3, 3), 6.5 + rng.randf() * 2.0,
			rng.randf_range(-3, 3))
		b.radius = rng.randf_range(5.0, 8.0)
		world.add_child(b)


static func _add_petals(world: Node3D, spots: Array[Vector3],
		rng: RandomNumberGenerator, count: int, colors: Array[Color],
		hosts: Array = []) -> void:
	## Petals or leaves drifting down around the islands — a gentle ambient
	## flurry that makes the air feel alive. Parented to their island so the
	## flurry drifts along with it.
	for i in count:
		var s: int = rng.randi_range(0, spots.size() - 1)
		var p := NatureScript.petal(rng, colors[rng.randi_range(0, colors.size() - 1)])
		_attach_to_island(hosts, world, spots, s, p,
			Vector3(rng.randf_range(-2.5, 2.5), 2.6, rng.randf_range(-2.5, 2.5)))


static func _decorate(world: Node3D, at: Vector3, kind := "") -> void:
	var tree := Node3D.new()
	tree.position = at

	# Mix of tree types so no two islands look quite the same.
	if kind == "":
		kind = "birch" if randf() < 0.4 else "round"
	_build_tree(tree, kind)

	# A few flowers around the base.
	for i in 4:
		var flower := SphereMesh.new()
		flower.radius = 0.09
		flower.height = 0.18
		var fm := MeshInstance3D.new()
		fm.mesh = flower
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = [Color(1, 0.6, 0.7), Color(1, 0.85, 0.3),
			Color(0.7, 0.6, 1), Color(1, 0.5, 0.4)][i]
		fm.material_override = fmat
		var ang := i * TAU / 4.0 + randf()
		fm.position = Vector3(sin(ang) * 0.9, 0.1, cos(ang) * 0.9)
		tree.add_child(fm)

	world.add_child(tree)


static func _build_tree(tree: Node3D, kind: String) -> void:
	if kind == "palm":
		# A leaning trunk of stacked segments with radiating fronds and
		# two coconuts — built for the sandy islands.
		var trunk_mat := NatureScript.mat(Color(0.62, 0.48, 0.32), 0.85)
		var y := 0.0
		var lean := 0.0
		for i in 4:
			lean += 0.07
			var seg := CylinderMesh.new()
			seg.top_radius = 0.085
			seg.bottom_radius = 0.115
			seg.height = 0.42
			var sm := MeshInstance3D.new()
			sm.mesh = seg
			sm.material_override = trunk_mat
			sm.position = Vector3(lean * (i + 1) * 0.3, y + 0.21, 0)
			sm.rotation.z = -0.14
			tree.add_child(sm)
			y += 0.4

		var top := Vector3(lean * 4 * 0.3 + 0.15, y + 0.02, 0)
		var frond_mat := NatureScript.mat(Color(0.24, 0.6, 0.3))
		for i in 6:
			var pivot := Node3D.new()
			pivot.position = top
			pivot.rotation.y = i * TAU / 6.0 + randf() * 0.2
			var frond := BoxMesh.new()
			frond.size = Vector3(0.16, 0.03, 0.85)
			var fm := MeshInstance3D.new()
			fm.mesh = frond
			fm.material_override = frond_mat
			fm.position = Vector3(0, -0.06, 0.4)
			fm.rotation.x = 0.4
			pivot.add_child(fm)
			tree.add_child(pivot)

		var nut_mat := NatureScript.mat(Color(0.42, 0.3, 0.18))
		for side in [-1, 1]:
			var nut := SphereMesh.new()
			nut.radius = 0.07
			nut.height = 0.12
			var nm := MeshInstance3D.new()
			nm.mesh = nut
			nm.material_override = nut_mat
			nm.position = top + Vector3(side * 0.09, -0.1, 0.05)
			tree.add_child(nm)
	elif kind == "pine":
		# A tidy conifer: three evergreen tiers narrowing to a point.
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.09
		trunk.bottom_radius = 0.13
		trunk.height = 0.5
		var tm := MeshInstance3D.new()
		tm.mesh = trunk
		tm.material_override = NatureScript.mat(Color(0.4, 0.28, 0.18))
		tm.position = Vector3(0, 0.25, 0)
		tree.add_child(tm)

		var pine_mat := NatureScript.mat(Color(0.16, 0.42, 0.28))
		for i in 3:
			var tier := CylinderMesh.new()
			tier.top_radius = 0.0
			tier.bottom_radius = 0.55 - i * 0.15
			tier.height = 0.62
			var cm := MeshInstance3D.new()
			cm.mesh = tier
			cm.material_override = pine_mat
			cm.position = Vector3(0, 0.62 + i * 0.38, 0)
			tree.add_child(cm)
	elif kind == "cactus":
		# A chubby desert cactus: rounded column, two upturned arms, and a
		# tiny pink blossom on top.
		var cact_mat := NatureScript.mat(Color(0.35, 0.62, 0.35), 0.7)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.16
		trunk.bottom_radius = 0.18
		trunk.height = 0.9
		var tm := MeshInstance3D.new()
		tm.mesh = trunk
		tm.material_override = cact_mat
		tm.position = Vector3(0, 0.45, 0)
		tree.add_child(tm)

		var cap := SphereMesh.new()
		cap.radius = 0.16
		cap.height = 0.2
		var cm := MeshInstance3D.new()
		cm.mesh = cap
		cm.material_override = cact_mat
		cm.position = Vector3(0, 0.9, 0)
		tree.add_child(cm)

		for side in [-1, 1]:
			var arm_h := CylinderMesh.new()
			arm_h.top_radius = 0.07
			arm_h.bottom_radius = 0.07
			arm_h.height = 0.22
			var ah := MeshInstance3D.new()
			ah.mesh = arm_h
			ah.material_override = cact_mat
			ah.rotation.z = PI / 2.0
			ah.position = Vector3(side * 0.24, 0.42 + side * 0.1, 0)
			tree.add_child(ah)

			var arm_v := CylinderMesh.new()
			arm_v.top_radius = 0.07
			arm_v.bottom_radius = 0.08
			arm_v.height = 0.3
			var av := MeshInstance3D.new()
			av.mesh = arm_v
			av.material_override = cact_mat
			av.position = Vector3(side * 0.35, 0.6 + side * 0.1, 0)
			tree.add_child(av)

		var blossom := SphereMesh.new()
		blossom.radius = 0.07
		blossom.height = 0.1
		var bm := MeshInstance3D.new()
		bm.mesh = blossom
		bm.material_override = NatureScript.mat(Color(1.0, 0.5, 0.65), 0.5)
		bm.position = Vector3(0.05, 1.0, 0.03)
		tree.add_child(bm)
	elif kind == "birch":
		# Pale trunk with dark speckles and a lighter, double-ball crown.
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.1
		trunk.bottom_radius = 0.14
		trunk.height = 1.3
		var tm := MeshInstance3D.new()
		tm.mesh = trunk
		tm.material_override = NatureScript.mat(Color(0.9, 0.88, 0.82), 0.75)
		tm.position = Vector3(0, 0.65, 0)
		tree.add_child(tm)

		var speck_mat := NatureScript.mat(Color(0.35, 0.32, 0.3), 0.8)
		for i in 4:
			var speck := BoxMesh.new()
			speck.size = Vector3(0.07, 0.035, 0.02)
			var sm := MeshInstance3D.new()
			sm.mesh = speck
			sm.material_override = speck_mat
			var ang := randf() * TAU
			sm.position = Vector3(sin(ang) * 0.12, 0.3 + i * 0.25, cos(ang) * 0.12)
			sm.rotation.y = -ang
			tree.add_child(sm)

		var leaf_mat := NatureScript.mat(Color(0.5, 0.78, 0.35))
		for i in 2:
			var crown := SphereMesh.new()
			crown.radius = 0.55 - i * 0.12
			crown.height = crown.radius * 2.0
			var cm := MeshInstance3D.new()
			cm.mesh = crown
			cm.material_override = leaf_mat
			cm.position = Vector3(0.12 * i, 1.45 + i * 0.45, -0.1 * i)
			tree.add_child(cm)
	else:
		# The classic round crown on a sturdy brown trunk.
		var trunk_mat := NatureScript.mat(Color(0.45, 0.3, 0.2))
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.12
		trunk.bottom_radius = 0.16
		trunk.height = 1.2
		var tm := MeshInstance3D.new()
		tm.mesh = trunk
		tm.material_override = trunk_mat
		tm.position = Vector3(0, 0.6, 0)
		tree.add_child(tm)

		var crown := SphereMesh.new()
		crown.radius = 0.7
		crown.height = 1.4
		var cm := MeshInstance3D.new()
		cm.mesh = crown
		cm.material_override = NatureScript.mat(Color(0.3, 0.7 + randf() * 0.15, 0.3))
		cm.position = Vector3(0, 1.5, 0)
		tree.add_child(cm)