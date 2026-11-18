shader_type canvas_item;
render_mode unshaded;

uniform float tilt_degrees = 45.0;
uniform float render_scale = 4.0;
uniform float perspective_distance = 360.0;
varying vec2 perspective_uv;
varying float inverse_depth;

void vertex() {
    VERTEX /= render_scale;
    float angle = radians(tilt_degrees);
    float depth = perspective_distance + VERTEX.x * sin(angle);
    inverse_depth = perspective_distance / depth;
    perspective_uv = UV * inverse_depth;
    VERTEX = vec2(VERTEX.x * cos(angle), VERTEX.y) * inverse_depth;
}

void fragment() {
    COLOR = texture(TEXTURE, perspective_uv / inverse_depth);
}
