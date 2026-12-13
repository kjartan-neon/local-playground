extends Node

func _ready() -> void:
    var world := Node3D.new()
    add_child(world)
    Levels.build(2, world, null)
    var prev := Vector3.ZERO
    for child in world.get_children():
        if child.is_in_group("platform"):
            var body := child as Node3D
            var gap: Vector3 = body.position - prev
            print("platform ", body.position, "  gap=", gap)
            prev = body.position
    print("SMOKE OK")
    get_tree().quit()
