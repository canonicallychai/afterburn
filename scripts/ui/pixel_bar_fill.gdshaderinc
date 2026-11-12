float bar_random(vec2 cell, float seed) {
    return fract(sin(dot(cell + seed, vec2(12.9898, 78.233))) * 438.5453);
}

float pixel_bar_mask(vec2 uv, vec2 grid, float fill, float seed) {
    if (fill <= 0.0) { return 0.0; }
    if (fill >= 1.0 || uv.x <= fill) { return 1.0; }
    vec2 cell = floor(uv * grid);
    float distance = max(0.0, cell.x - fill * grid.x);
    if (distance >= 3.0) { return 0.0; }
    return bar_random(cell, seed) < 0.85 * (1.0 - distance / 3.0) ? 1.0 : 0.0;
}
