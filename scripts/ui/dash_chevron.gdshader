shader_type canvas_item;
render_mode unshaded;

uniform float side = 1.0;
uniform float fill = 1.0;
uniform bool shadow_only = false;

// Reference bracket: outer square ends and a straight two-cell inner stem.
const int starts[4] = {0, 1, 1, 0};

void fragment() {
    // Mirror the bracket for the right-hand reticle.
    vec2 cell = min(floor(UV * vec2(2.0, 4.0)), vec2(1.0, 3.0));
    if (side > 0.0) { cell.x = 1.0 - cell.x; }
    int row = int(cell.y);
    float column = float(starts[row]);
    float mask = step(column, cell.x) * (1.0 - step(column + 1.0, cell.x));
    // Smooth meter motion inside the fixed pixel-art silhouette.
    float meter_x = side < 0.0 ? 1.0 - UV.x : UV.x;
    float edge = max(fwidth(meter_x), 0.0001);
    float filled = 1.0 - smoothstep(fill - edge * 0.5, fill + edge * 0.5, meter_x);
    if (fill <= 0.001) { filled = 0.0; }
    if (fill >= 0.999) { filled = 1.0; }
    COLOR = vec4(shadow_only ? vec3(0.0) : vec3(1.0), mask * (shadow_only ? 1.0 : mix(0.3, 1.0, filled)));
}
