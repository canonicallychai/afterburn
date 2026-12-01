extends "res://scripts/ui/title_screen.gd"

# Campaign pause/completion routes enter the shared menu directly in level-select mode.
func _ready() -> void:
    super._ready()
    show_level_select(false)