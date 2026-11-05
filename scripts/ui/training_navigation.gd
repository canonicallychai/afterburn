extends CanvasLayer

@onready var graphics: Node = get_node("/root/GraphicsSettings")

const SELECT_SCENE := "res://scenes/ui/training_select.tscn"
@onready var overlay: Control = $Overlay
@onready var resume_button: Button = %ResumeButton

func _ready() -> void:
    overlay.hide()
    resume_button.pressed.connect(_resume)
    %SelectButton.pressed.connect(_select_training)
    %GraphicsButton.pressed.connect(graphics.open_menu)

func _input(event: InputEvent) -> void:
    if is_instance_valid(graphics.menu):
        return
    if event.is_action_pressed("ui_cancel"):
        if overlay.visible:
            _resume()
        else:
            overlay.show()
            get_tree().paused = true
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
            resume_button.grab_focus()
        get_viewport().set_input_as_handled()

func _resume() -> void:
    overlay.hide()
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _select_training() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file(SELECT_SCENE)
