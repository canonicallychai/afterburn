shader_type canvas_item;
render_mode unshaded;

uniform float leg_length = 752.0;
uniform vec2 panel_size = vec2(1600.0, 900.0);
uniform bool inverted = false;
varying vec2 local_position;

void vertex() {
    local_position = VERTEX;
}

void fragment() {
    vec2 point = inverted ? panel_size - local_position : local_position;
    float distance_to_edge = point.x + point.y - leg_length;
    float edge_width = max(fwidth(distance_to_edge), 0.0001);
    COLOR.a *= 1.0 - smoothstep(-0.5 * edge_width, 0.5 * edge_width, distance_to_edge);
}
