shader_type canvas_item;
render_mode unshaded;


uniform float side = 1.0;

// Reference bracket: outer square ends and a straight two-cell inner stem.
const int starts[4] = {0, 1, 1, 0};

void fragment() {
    // Mirror the bracket for the right-hand reticle.
    vec2 cell = min(floor(UV * vec2(2.0, 4.0)), vec2(1.0, 3.0));
    if (side > 0.0) { cell.x = 1.0 - cell.x; }
    int row = int(cell.y);
    float column = float(starts[row]);
    float mask = step(column, cell.x) * (1.0 - step(column + 1.0, cell.x));
    COLOR.a *= mask;
}
