# Sky shader attribution

`scripts/maps/aurora_sky.gdshader` uses the Godot sky shader adaptation supplied by the user in this project conversation. The supplied adaptation credits inspiration from [Shadertoy XtGGRt](https://www.shadertoy.com/view/XtGGRt). That attribution is retained in the shader source.

The aurora triangle noise, 30-step jittered integration, animated time/speed, gradient coloring, and customization uniforms are preserved. Project integration supplies a generated dark equirectangular base sky and a mint/cyan/violet/pink gradient. Integration changes include a guarded asin input and alpha mix, half-resolution background integration, and a base-sky-only radiance pass to limit realtime cubemap work. The Sky uses realtime processing for animation. No external texture download is required.

The other sky presets are authored procedural color palettes for Afterburn.
