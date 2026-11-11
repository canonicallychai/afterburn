shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float opacity = 0.16;
uniform float energy = 3.0;

void fragment() {
    float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
    float ends = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
    ALBEDO = tint.rgb;
    EMISSION = tint.rgb * energy;
    ALPHA = tint.a * opacity * rim * ends;
}
