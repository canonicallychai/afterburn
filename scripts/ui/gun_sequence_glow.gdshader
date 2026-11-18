shader_type canvas_item;
render_mode unshaded;
uniform vec2 rect_size = vec2(512.0);
uniform float radius = 210.0;
uniform float bar_width = 9.0;
uniform int arc_count = 0;
// x: center angle; y: half span; z: intensity.
uniform vec4 arcs[32];
void fragment() {
    vec2 p = (UV - vec2(0.5)) * rect_size;
    float angle = atan(p.y,p.x);
    float radial = length(p)-radius;
    float halo = 0.0;
    for (int i=0; i<arc_count; i++) {
        float separation = abs(mod(angle-arcs[i].x+3.14159265359,6.28318530718)-3.14159265359);
        float tangent = max(separation-arcs[i].y,0.0)*radius;
        float distance_to_arc = max(length(vec2(radial,tangent))-bar_width*0.5,0.0);
        halo = max(halo,exp(-0.5*pow(distance_to_arc/7.0,2.0))*arcs[i].z);
    }
    COLOR = vec4(vec3(1.0),halo*0.75);
}
