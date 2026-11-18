shader_type spatial;
render_mode cull_back;
#include "res://scripts/maps/piece_grid.gdshaderinc"
uniform vec4 base_color : source_color = vec4(1.0);
void vertex() {
	grid_world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	grid_world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	float grid = world_grid();
	ALBEDO = mix(base_color.rgb,vec3(1.0),grid*0.65);
	ROUGHNESS = 0.85;
	EMISSION = vec3(grid*0.06);
}
