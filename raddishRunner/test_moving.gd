extends Node
## Throwaway harness: builds every level, checks that levels 1-2 have no moving
## platforms and levels 3-10 do, and that a mover actually drifts over physics
## ticks. Run with: godot --headless --path . res://test_moving.tscn

func _ready() -> void:
	var errors := 0
	for level in range(10):
		var world := Node3D.new()
		add_child(world)
		Levels.build(level, world, null)
		var moving := 0
		var still := 0
		for child in world.get_children():
			if child.is_in_group("platform"):
				if child is AnimatableBody3D:
					moving += 1
				else:
					still += 1
		print("level %d: %d platforms (%d moving, %d still)" % [
			level + 1, moving + still, moving, still])
		if level < 2 and moving != 0:
			print("  FAIL: level %d should have NO moving platforms" % (level + 1))
			errors += 1
		if level >= 2 and moving == 0:
			print("  FAIL: level %d should have moving platforms" % (level + 1))
			errors += 1
		world.free()

	# Verify motion really happens in BOTH left/right (x) and up/down (y) for the
	# moving levels — every drifting island now travels in both axes. Measured
	# over 240 ticks (4 s) so a full oscillation cycle is captured.
	for level in [2, 3, 6]:
		var world := Node3D.new()
		add_child(world)
		Levels.build(level, world, null)
		var mover: Node3D = null
		for child in world.get_children():
			if child.is_in_group("platform") and child is AnimatableBody3D:
				mover = child
				break
		if mover == null:
			print("  FAIL: no moving platform in level %d" % (level + 1))
			errors += 1
			world.free()
			continue
		# Track peak-to-peak travel per axis (robust: displacement can be ~0 if the
		# window happens to span whole oscillation periods).
		var p0: Vector3 = mover.global_position
		var min_x := p0.x
		var max_x := p0.x
		var min_y := p0.y
		var max_y := p0.y
		for i in 240:
			await get_tree().physics_frame
			var p: Vector3 = mover.global_position
			min_x = minf(min_x, p.x)
			max_x = maxf(max_x, p.x)
			min_y = minf(min_y, p.y)
			max_y = maxf(max_y, p.y)
		var dx := max_x - min_x
		var dy := max_y - min_y
		print("level %d travel over 240 ticks: x span=%.3f y span=%.3f" % [
			level + 1, dx, dy])
		if dx < 0.05:
			print("  FAIL: level %d did not drift left/right" % (level + 1))
			errors += 1
		if dy < 0.05:
			print("  FAIL: level %d did not drift up/down" % (level + 1))
			errors += 1
		world.free()

	if errors == 0:
		print("MOVING TEST OK")
	else:
		print("MOVING TEST FAILED (%d errors)" % errors)
	get_tree().quit(errors)