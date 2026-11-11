shader_type canvas_item;
render_mode unshaded;

uniform vec2 rect_size;
uniform float chevron_width = 9.0;
uniform float half_height = 8.0;
uniform float thickness = 4.0;
uniform float side = 1.0;
uniform float fill = 1.0;

void fragment() {
    float padding = thickness * 0.5 * length(vec2(chevron_width, half_height)) / max(half_height, 0.001) + 1.0;
    vec2 p = UV * rect_size;
    p.x = (side > 0.0 ? p.x : rect_size.x - p.x) - padding;
    p.y -= rect_size.y * 0.5;
    // A mitered V with a sharp point, sharp inner notch, and flat outer ends.
    float slope = half_height / max(chevron_width, 0.001);
    float normal_length = sqrt(1.0 + slope * slope);
    float band = abs(abs(p.y) - slope * p.x) / normal_length - thickness * 0.5;
    float d = max(band, abs(p.y) - half_height);
    float aa = max(fwidth(d), 0.5);
    float mask = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
    // A rectangular horizontal meter is clipped by the complete chevron mask.
    // Map thirds to visible geometry, excluding the transparent antialiasing margins.
    float tip_x = -thickness * 0.5 * normal_length / max(slope, 0.001);
    float edge = mix(tip_x, chevron_width - tip_x, fill);
    float filled = 1.0 - smoothstep(edge - 0.5, edge + 0.5, p.x);
    if (fill <= 0.001) { filled = 0.0; }
    if (fill >= 0.999) { filled = 1.0; }
    COLOR = vec4(vec3(1.0), mask * mix(0.3, 1.0, filled));
}
