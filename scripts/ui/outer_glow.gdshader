shader_type canvas_item;
render_mode unshaded;

uniform int line_count = 0;
uniform vec4 lines[12];
uniform vec2 line_info[12];
uniform int arc_count = 0;
uniform vec4 arcs[2];
uniform float arc_strength[2];
uniform vec2 arc_center;
uniform vec4 glow_color : source_color = vec4(1.0);
uniform vec2 rect_size = vec2(192.0);

float line_distance(vec2 p, vec2 a, vec2 b) {
    vec2 segment = b - a;
    return length(p - a - segment * clamp(dot(p-a, segment) / max(dot(segment, segment), 0.0001), 0.0, 1.0));
}

void fragment() {
    vec2 p = UV * rect_size - rect_size * 0.5;
    float halo = 0.0;
    for (int i = 0; i < line_count; i++) {
        float d = line_distance(p, lines[i].xy, lines[i].zw) - line_info[i].x * 0.5;
        halo = max(halo, exp(-0.5 * pow(max(d, 0.0) / 6.0, 2.0)) * line_info[i].y);
    }
    for (int i = 0; i < arc_count; i++) {
        vec2 q = p - arc_center;
        float angle = atan(q.y, q.x);
        angle += angle < 0.0 ? 6.28318530718 : 0.0;
        float a = clamp(angle, arcs[i].y, arcs[i].z);
        float d = length(q - vec2(cos(a), sin(a)) * arcs[i].x) - arcs[i].w * 0.5;
        halo = max(halo, exp(-0.5 * pow(max(d, 0.0) / 6.0, 2.0)) * arc_strength[i]);
    }
    // Union shapes before compositing so nearby halos never stack their opacity.
    // Extend beneath the solid foreground strokes instead of cutting a rounded hole.
    COLOR = vec4(glow_color.rgb, halo * 0.65);
}
