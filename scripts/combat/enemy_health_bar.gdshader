shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://scripts/ui/pixel_bar_fill.gdshaderinc"

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float seed = 0.0;

void fragment() {
    ALBEDO = tint.rgb;
    ALPHA = tint.a * pixel_bar_mask(UV, vec2(60.0, 4.0), fill, seed);
}
