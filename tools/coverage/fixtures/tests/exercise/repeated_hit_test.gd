extends SceneTree

const FEATURE = preload("res://scripts/declarations.gd")

func _initialize() -> void:
    quit(0 if FEATURE.new().inline_body() == 2 else 1)
