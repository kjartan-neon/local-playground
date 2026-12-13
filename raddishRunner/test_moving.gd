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

	# Verify a mover really drifts: build level 3, step physics, watch it move.
	var world := Node3D.new()
	add_child(world)
	Levels.build(2, world, null)
	var mover: Node3D = null
	for child in world.get_children():
		if child.is_in_group("platform") and child is AnimatableBody3D:
			mover = child
			break
	if mover != null:
		var start: Vector3 = mover.global_position
		for i in 60:
			await get_tree().physics_frame
		var end: Vector3 = mover.global_position
		var drift := (end - start).length()
		print("mover drift over 60 physics ticks: %.3f m  (%s -> %s)" % [
			drift, start, end])
		if drift < 0.05:
			print("  FAIL: mover did not drift")
			errors += 1
	else:
		print("  FAIL: no moving platform found in level 3")
		errors += 1
	world.free()

	if errors == 0:
		print("MOVING TEST OK")
	else:
		print("MOVING TEST FAILED (%d errors)" % errors)
	get_tree().quit(errors)