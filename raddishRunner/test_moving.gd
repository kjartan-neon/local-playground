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

	# Verify motion really happens, per axis, on a horizontal and a vertical level.
	# Level 3 (index 2) sways side-to-side; level 4 (index 3) bobs up and down.
	for pair in [[2, "x"], [3, "y"]]:
		var world := Node3D.new()
		add_child(world)
		Levels.build(pair[0], world, null)
		var mover: Node3D = null
		for child in world.get_children():
			if child.is_in_group("platform") and child is AnimatableBody3D:
				mover = child
				break
		if mover == null:
			print("  FAIL: no moving platform in level %d" % (pair[0] + 1))
			errors += 1
			world.free()
			continue
		var start: Vector3 = mover.global_position
		for i in 90:
			await get_tree().physics_frame
		var end: Vector3 = mover.global_position
		var dx := absf(end.x - start.x)
		var dy := absf(end.y - start.y)
		var axis := String(pair[1])
		var amt := dx if axis == "x" else dy
		print("level %d drift over 90 ticks: dx=%.3f dy=%.3f (expect %s motion)" % [
			pair[0] + 1, dx, dy, axis])
		if amt < 0.05:
			print("  FAIL: level %d did not drift in %s" % [pair[0] + 1, axis])
			errors += 1
		world.free()

	if errors == 0:
		print("MOVING TEST OK")
	else:
		print("MOVING TEST FAILED (%d errors)" % errors)
	get_tree().quit(errors)