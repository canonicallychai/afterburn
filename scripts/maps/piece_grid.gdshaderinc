// Position is measured in world units: adjacent objects share one grid origin.
uniform float grid_spacing = 0.5;
uniform float grid_line_width = 0.008;
varying vec3 grid_world_position;
varying vec3 grid_world_normal;
// Shared stroke profile for internal divisions and physical object edges.
float grid_stroke(float distance_to_line, float footprint) {
	float aa = max(footprint,0.0001)*0.5;
	return 1.0-smoothstep(grid_line_width-aa,grid_line_width+aa,distance_to_line);
}
float grid_axis(float coordinate) {
	float spacing = max(grid_spacing, 0.001);
	float distance_to_line = abs(fract(coordinate / spacing + 0.5) - 0.5) * spacing;
	float footprint = max(fwidth(coordinate), 0.0001);
	float line = grid_stroke(distance_to_line,footprint);
	// Fade lines below pixel resolution instead of producing distant moire.
	return line * (1.0 - smoothstep(spacing * 0.25, spacing * 0.75, footprint));
}
float world_grid() {
	vec3 normal = abs(normalize(grid_world_normal));
	vec3 lines = vec3(grid_axis(grid_world_position.x), grid_axis(grid_world_position.y), grid_axis(grid_world_position.z));
	// Ignore the axis perpendicular to the face: an entire horizontal floor
	// sitting on y=0 must not become one solid white grid line.
	if (normal.y >= normal.x && normal.y >= normal.z) return max(lines.x, lines.z);
	if (normal.x >= normal.z) return max(lines.y, lines.z);
	return max(lines.x, lines.y);
}
