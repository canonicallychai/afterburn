shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never;

uniform vec4 fill_color : source_color = vec4(0.76862745, 0.16862745, 0.27843137, 1.0);
uniform float health_fraction : hint_range(0.0, 1.0) = 1.0;
uniform float unfilled_opacity : hint_range(0.0, 1.0) = 0.2;
uniform float screen_top = 0.0;
uniform float screen_bottom = 1.0;

void fragment() {
    if (health_fraction <= 0.0) {
        discard;
    }
    ALBEDO = fill_color.rgb;
    // Screen UVs run downward: keep the remaining health at the bottom.
    float body_height = (screen_bottom - SCREEN_UV.y) / max(screen_bottom - screen_top, 0.00001);
    bool filled = health_fraction >= 1.0 || body_height <= health_fraction;
    ALPHA = fill_color.a * (filled ? 1.0 : unfilled_opacity);
}
