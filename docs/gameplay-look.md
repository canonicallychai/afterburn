# Gameplay rendering

Both training scenes share a gameplay rendering profile:

- The existing sky with a directional sun, subtly pink light color,
  energy 1 and specular .684. A restrained cool ambient fill of .12 keeps
  shadowed targets readable. Sky reflections remain enabled.
  ACES tonemapping uses exposure 1, glow intensity .3, strength .5, bloom 0
  and HDR threshold 1.5. Distance fog is .0015; volumetric density is .001,
  with no fog emission and ambient injection .05 to avoid a luminous white veil.
- A 2048 directional shadow map, orthogonal shadow mode and
  directional filter quality 1. Positional shadow atlas size is also 2048.
  Sun shadow bias, normal bias and distance use engine defaults.
- Camera far depth of field at .06, with distance/transition set to 40/30 units.
- Screen-space horizontal light streaks. CRT reconstruction and vignette
  passes have been removed.
- Slow sky rotation.

`scripts/settings/gameplay_look/gameplay_look.gd` owns the screen passes.
`world_environment.gd` owns exposure/glow/fog and duplicates each scene's
Environment before editing it. Exposure, ambient fill, bloom and fog are tuned
to avoid washing out the arena materials.
The light-streak pass runs as a canvas shader and
uses the actual viewport pixel size. A BackBufferCopy captures the world and
weapon image before the streak pass.

Draw order:

| Layer | Contents |
|---|---|
| 0 | World and transparent weapon viewport image |
| 1 | Light streaks |
| 2 | Floating enemy labels, health bars, damage numbers |
| 10+ | HUD, training navigation, targeting markers, graphics menu, FPS counter |

The player camera owns the filters, so returning to the training selector
frees them. All filter controls ignore mouse input. Weapon rendering excludes
world fog and camera depth blur. Floating world UI is rendered with a separate
transparent viewport, without postprocessing, fog, exposure boost or DOF;
physics ray checks at each element's origin hide it behind colliders. This
retains center-point occlusion, rather than per-pixel world-depth occlusion.
Screen HUD and menu nodes render after all effect passes. The separate weapon
viewport inherits the world ambient settings and shares its lights, so the
hands respond to scene lighting without an additional ambient fill.
Weapon glow inherits the same tuned profile as the world (.3 intensity,
.5 strength, normalized glow and bloom 0), instead of a separate 1.2 intensity
boost. The blade trim uses white emission at energy 2 rather than 12 to avoid
an overexposed neon strip. Its formerly cyan accents are white, and the steel
albedo is neutral gray.
Scene Light3D instances are included on the weapon camera's visibility layer
and light receiver mask. Sharing World3D alone does not make lights visible
to a camera that excludes their instance layer. Newly added lights are routed
through the same setup.

Tuning starts at the exported properties on GameplayLook and each training
scene's WorldEnvironment. No VHS, movement blur, speed lines, damage flicker
or temporary pixelation is added by this baseline setup.

Validation:

```
godot --headless --path . --script tests/integration/training_flow_test.gd
godot --path . --script tests/settings/gameplay_look_test.gd
```

The rendered test checks that UI marker pixels are identical with filters on
and off, while world pixels change, and verifies scene cleanup and rendering
layers. Headless execution skips the GPU pixel comparison.
The rendered test also switches the scene sun off/on and verifies that the
weapon viewport's lit pixels brighten, catching light-layer regressions.
