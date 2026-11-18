shader_type spatial;
render_mode cull_back, depth_draw_never;
#include "res://scripts/maps/piece_grid.gdshaderinc"
uniform vec4 base_color : source_color = vec4(0.72, 0.75, 0.8, 1.0);
uniform vec3 piece_size = vec3(2.0);
uniform bool ramp = false;
varying vec3 local_position;
void vertex() {
	local_position = VERTEX;
	grid_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	grid_world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	float closest = 100000.0;
	float second = 100000.0;
	for (int i = 0; i < 6; i++) {
		float distance_to_plane;
		if (ramp) {
			float slope = piece_size.y / piece_size.x;
			if (i == 0) distance_to_plane = abs(local_position.y);
			else if (i == 1) distance_to_plane = abs(local_position.x - piece_size.x * 0.5);
			else if (i == 2) distance_to_plane = abs(local_position.y - slope * (local_position.x + piece_size.x * 0.5)) / sqrt(1.0 + slope * slope);
			else if (i == 3) distance_to_plane = abs(local_position.z);
			else if (i == 4) distance_to_plane = abs(local_position.z + piece_size.z);
			else distance_to_plane = 100000.0;
		} else {
			int axis = i / 2;
			float side = (i % 2 == 0) ? -1.0 : 1.0;
			distance_to_plane = abs(local_position[axis] - side * piece_size[axis] * 0.5);
		}
		second = min(second, max(closest, distance_to_plane));
		closest = min(closest, distance_to_plane);
	}
	float edge = grid_stroke(second,fwidth(second));
	float grid = world_grid();
	float marking = max(edge, grid * 0.65);
	ALBEDO = mix(base_color.rgb, vec3(1.0), marking);
	EMISSION = vec3(edge * 0.3 + grid * 0.06);
	ROUGHNESS = 0.85;
	ALPHA = mix(base_color.a, 0.85, max(edge, grid * 0.55));
}
