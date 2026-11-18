shader_type spatial;
render_mode cull_back;
#include "res://scripts/maps/piece_grid.gdshaderinc"
uniform vec4 base_color : source_color = vec4(0.72,0.75,0.8,1.0);
uniform vec4 planes[18];
uniform int plane_count = 6;
varying vec3 local_position;
void vertex() {
	local_position = VERTEX;
	grid_world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	grid_world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	float closest = 100000.0;
	float second = 100000.0;
	for (int i = 0; i < 18; i++) {
		if (i >= plane_count) break;
		float distance_to_plane = abs(dot(planes[i].xyz,local_position)-planes[i].w);
		second = min(second,max(closest,distance_to_plane));
		closest = min(closest,distance_to_plane);
	}
	float edge = grid_stroke(second,fwidth(second));
	float grid = world_grid();
	ALBEDO = mix(base_color.rgb,vec3(1.0),max(edge,grid*0.65));
	ROUGHNESS = 0.85;
	EMISSION = vec3(edge*0.3+grid*0.06);
}
