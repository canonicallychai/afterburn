shader_type canvas_item;
render_mode unshaded;

uniform vec2 rect_size = vec2(288.0);
uniform float radius = 108.0;
uniform float bar_width = 28.0;
uniform float start_angle = 1.570796;
uniform float arc_angle = 4.188790;
uniform float pixel_size = 4.0;
uniform float solid_fill = 1.0;
uniform float damage_fill = 1.0;
uniform float healing_fill = 1.0;
uniform bool healing_active = false;
uniform float seed = 0.0;
uniform vec4 health_red : source_color = vec4(0.768627, 0.168627, 0.278431, 1.0);
uniform vec4 heal_green : source_color = vec4(0.321569, 1.0, 0.513725, 1.0);

bool filled(float progress, float fill, float noise) {
    if (fill <= 0.0) { return false; }
    // Full layers extend beyond the smooth mask, hiding the pixel frontier.
    if (fill >= 0.99999) { return true; }
    float outside = (progress - fill) * arc_angle * radius / pixel_size;
    return outside <= 0.0 || (outside < 3.0 && noise < 0.85 * (1.0 - outside / 3.0));
}

void fragment() {
    vec2 point = (UV - vec2(0.5)) * rect_size;
    float distance_from_center = length(point);
    float angle = mod(atan(point.y, point.x) - start_angle + TAU, TAU);
    float radial_sdf = abs(distance_from_center - radius) - bar_width * 0.5;
    float angular_sdf = angle <= arc_angle ? -min(angle, arc_angle - angle) * radius : min(TAU - angle, angle - arc_angle) * radius;
    float sdf = max(radial_sdf, angular_sdf);
    float aa = max(fwidth(sdf), 0.5);
    float mask = 1.0 - smoothstep(-aa, aa, sdf);

    // Quantize only the moving fill boundary; the ring mask stays smooth.
    vec2 cell = floor(point / pixel_size);
    vec2 sample_point = (cell + vec2(0.5)) * pixel_size;
    float sample_angle = mod(atan(sample_point.y, sample_point.x) - start_angle + TAU, TAU);
    // Avoid wrapping a cell straddling the fixed start cap to the far end.
    sample_angle = angle < arc_angle * 0.5 && sample_angle > arc_angle ? 0.0 : sample_angle;
    float noise = fract(sin(dot(cell + vec2(seed), vec2(12.9898, 78.233))) * 438.5453);
    float progress = sample_angle / arc_angle;
    vec4 tint = vec4(1.0, 1.0, 1.0, 0.3);
    if (filled(progress, damage_fill, noise)) {
        float alpha = 0.3 + tint.a * 0.7;
        tint = vec4((health_red.rgb * 0.3 + tint.rgb * tint.a * 0.7) / alpha, alpha);
    }
    if (healing_active && filled(progress, healing_fill, noise)) { tint = heal_green; }
    if (filled(progress, solid_fill, noise)) { tint = health_red; }
    COLOR = vec4(tint.rgb, tint.a * mask);
}
