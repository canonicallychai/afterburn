extends CanvasLayer

signal popup_started(message: String)
signal popup_finished(message: String)
signal phase_changed(phase: String)

const BAR = preload("res://scripts/ui/popup_bar.gd")
const FONT = preload("res://assets/fonts/bitpop.otf")
const DISPLAY_SECONDS := 2.5
const ANIMATION_SECONDS := 0.3
var bar: Control
var label: Label
var phase := "idle"
var current_message := ""
var _queue: Array[Dictionary] = []
var _context := ""
var _dismissed := false
var _busy := false
var _generation := 0
var _animation: Tween

func _ready() -> void:
    layer = 10000
    process_mode = Node.PROCESS_MODE_ALWAYS
    bar = Control.new()
    bar.set_script(BAR)
    bar.name = "PopupBar"
    bar.anchor_left = 0.5
    bar.anchor_right = 0.5
    bar.offset_top = 36
    bar.offset_bottom = 108
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bar)
    label = Label.new()
    label.name = "Message"
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_override("font", FONT)
    label.add_theme_font_size_override("font_size", 36)
    label.add_theme_color_override("font_color", Color.BLACK)
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.add_child(label)
    bar.hide()

func notify(message: String, display_seconds: float = DISPLAY_SECONDS, context: String = "") -> void:
    if message.strip_edges().is_empty():
        return
    _queue.append({"message": message, "duration": maxf(display_seconds, 0.0), "context": context})
    if not _busy:
        _play_queue()

# Remove obsolete messages from one gameplay flow without touching other popups.
func dismiss(context: String) -> void:
    if context.is_empty():
        return
    _queue = _queue.filter(func(item: Dictionary): return item.context != context)
    if _busy and _context == context:
        _dismissed = true

func clear() -> void:
    _generation += 1
    _queue.clear()
    if is_instance_valid(_animation):
        _animation.kill()
    _busy = false
    current_message = ""
    _context = ""
    _dismissed = false
    bar.hide()
    bar.fill = 0.0
    label.text = ""
    _set_phase("idle")

func _set_phase(value: String) -> void:
    phase = value
    phase_changed.emit(value)

func _play_queue() -> void:
    _busy = true
    var generation := _generation
    while not _queue.is_empty():
        var item: Dictionary = _queue.pop_front()
        current_message = item.message
        _context = item.context
        _dismissed = false
        var message := current_message
        var width := ceilf(clampf(FONT.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x + 144.0, 240.0, 1296.0) / BAR.PIXEL_SIZE) * BAR.PIXEL_SIZE
        bar.offset_left = -width * 0.5
        bar.offset_right = width * 0.5
        bar.fill = 0.0
        label.text = ""
        bar.show()
        _set_phase("opening")
        popup_started.emit(message)
        _animation = create_tween().set_parallel(true).set_ignore_time_scale(true)
        _animation.tween_property(bar, "fill", 1.0, ANIMATION_SECONDS).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
        _animation.tween_method(func(count: float): label.text = message.left(roundi(count)), 0.0, float(message.length()), 0.14).set_delay(0.08)
        await _animation.finished
        if generation != _generation:
            return
        _set_phase("holding")
        var hold := get_tree().create_timer(float(item.duration), true, false, true)
        while hold.time_left > 0.0 and not _dismissed:
            await get_tree().process_frame
            if generation != _generation:
                return
        if generation != _generation:
            return
        _set_phase("closing")
        _animation = create_tween().set_parallel(true).set_ignore_time_scale(true)
        _animation.tween_property(bar, "fill", 0.0, ANIMATION_SECONDS).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
        _animation.tween_method(func(count: float): label.text = message.left(roundi(count)), float(message.length()), 0.0, 0.14).set_delay(0.08)
        await _animation.finished
        if generation != _generation:
            return
        bar.hide()
        popup_finished.emit(message)
        if generation != _generation:
            return
    _context = ""
    current_message = ""
    _busy = false
    _set_phase("idle")
