extends SceneTree

const FEATURE = preload("res://scripts/declarations.gd")
const TABS = preload("res://scripts/tabbed.gd")

func _initialize() -> void:
    var feature := FEATURE.new()
    for i in range(2):
        if FEATURE.signature() != [":) #"] or feature.inline_body() != 2 or feature.multiline_inline() != 4:
            push_error("Instrumented function changed behavior")
            quit(1)
            return
    var correct: bool = (
        feature.named.call() == 5 and feature.anonymous.call() == 6 and feature.continued.call() == 7
        and FEATURE.Concrete.new().count() == 8 and FEATURE.Concrete.new().also_abstract(4) == 4
        and TABS.top_inline() == 11 and TABS.Outer.Inner.nested() == 12 and TABS.new().property == 13
    )
    quit(0 if correct else 1)
