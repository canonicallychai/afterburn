# Universal gun-threat warning

`scripts/ui/gun_sequence_indicator.gd` consumes registered `scripts/combat/gun_threat_source.gd` components. The HUD does not inspect player groups, dummy types, weapon names, or enemy scene layouts. It draws one short white arc for each active source and excludes the observing actor itself.

Player revolver sequences register a source automatically. Gunslinger/parry dummies register one while their firing mode is enabled and they are alive; dormant or dead dummies do not warn. Passive and melee-only dummies have no gun threat.

To support another gun-using enemy:

```gdscript
const GUN_THREAT := preload("res://scripts/combat/gun_threat_source.gd")

func _ready() -> void:
    add_child(GUN_THREAT.new(self, Callable(self, "gun_warning_active"), Callable(self, "gun_warning_timing")))

func gun_warning_active() -> bool:
    return health > 0.0 and preparing_or_firing_gun

func gun_warning_timing() -> Dictionary:
    return {"elapsed": gun_elapsed, "duration": gun_duration, "cycle": shot_number}
```

The first argument identifies the world actor to track; the callable reports whether its gun threat is active. Parent the component under the actor or weapon so freeing it unregisters the warning automatically. Activity is queried live. Each warning starts at 5% fill, eases to full two 60-Hz frames (about 33 ms) before its reported shot time, then begins its quick close when the shot fires, and contracts without fading over 0.18 seconds when the shot fires or the sequence is cancelled. The optional timing callable reports elapsed/duration, an optional shot_time, and a cycle identifier for repeated attacks; sources without it use a 1.5-second fallback. A new dummy shot closes the previous cycle while starting the next. The white ring is 9 units thick with a 8-cell randomized fringe.

`tests/ui/gun_sequence_indicator_test.gd` covers players, a custom non-player source, shooting-dummy activation/deactivation/death, self-exclusion, camera-relative direction, and ring spacing.




The initial 5% fill produces a brief white glow pulse lasting 0.50 seconds. The glow ends there; reaching full fill and closing after the shot do not trigger glow. Multiple halo arcs share a bounded shader pass, hidden when no initial pulse remains.



