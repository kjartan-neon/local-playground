extends Node

func _ready() -> void:
    var platform_count := 9 + (2 - 2) / 2
    for i in platform_count - 1:
        print("looped: ", i)
    print("PROBE2 DONE")
    get_tree().quit()
