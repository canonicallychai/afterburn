extends SceneTree

func _initialize() -> void:
    push_error("Fixture error with a successful Godot exit")
    quit(0)
