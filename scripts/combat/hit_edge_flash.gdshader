shader_type canvas_item;
// Damage flash that hugs the screen edges and leaves the centre clear. The
// ColorRect's colour supplies the tint and current strength; this only shapes it.

uniform float clear_radius : hint_range(0.0, 1.5) = 0.5;
uniform float softness : hint_range(0.05, 1.5) = 0.75;

void fragment() {
	COLOR.a *= smoothstep(clear_radius, clear_radius + softness, length(UV * 2.0 - 1.0));
}
