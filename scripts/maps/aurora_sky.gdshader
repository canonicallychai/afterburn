shader_type sky;
render_mode use_half_res_pass;

// User-supplied Godot adaptation inspired by Shadertoy:
// https://www.shadertoy.com/view/XtGGRt
// Preserved triangle-noise/aurora integration; supplied textures by Afterburn.
// Heavy integration runs at half resolution; radiance uses the base night sky.
uniform sampler2D equirectangular_sky_texture : source_color, filter_linear;
uniform sampler2D color_gradient : source_color;
uniform float brightness = 1.7;
uniform float speed = 0.12;
uniform float height = 42.0;
uniform float scale = 0.8;
const float resolution_loop_count = 30.0;
mat2 mm2(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
float tri(float x) { return clamp(abs(fract(x)-0.5),0.01,0.49); }
vec2 tri2(vec2 p) { return vec2(tri(p.x)+tri(p.y),tri(p.y+tri(p.x))); }
float trinoise2d(vec2 p, float t) {
	float z = 1.8;
	float z2 = 2.5;
	float rz = 0.0;
	p *= mm2(p.x*0.06);
	vec2 bp = p;
	mat2 rot = mm2(t);
	for (int i = 0; i < 4; i++) {
		vec2 dg = tri2(bp*1.85)*0.75;
		dg = dg*rot;
		p -= dg/z2;
		bp *= 1.3;
		z2 *= 0.45;
		z *= 0.42;
		p *= 1.21+(rz-1.0)*0.02;
		rz += tri(p.x+tri(p.y))*z;
		p *= mat2(vec2(-0.95534,-0.29552),vec2(0.29552,-0.95534));
	}
	return clamp(1.0/pow(rz*29.0,1.3),0.0,0.55);
}
vec4 get_aurora_color(vec3 direction) {
	vec4 color = vec4(0.0);
	vec4 average_color = vec4(0.0);
	float jitter = fract(sin(dot(direction.xz,vec2(13.0,78.0))));
	float jitter_step_scale = height/resolution_loop_count;
	for (int i = 0; i < int(resolution_loop_count); i++) {
		float depth_step = (float(i)+jitter)*jitter_step_scale;
		float depth = (scale+pow(depth_step,1.4)*0.002)/(direction.y*2.0+0.4);
		vec3 pos = depth*direction;
		float noise = trinoise2d(pos.zx,TIME*speed);
		vec4 col = vec4(0.0);
		col.a = noise;
		float weight = exp2(-depth_step*0.065-2.5)*smoothstep(0.0,5.0,depth_step);
		col.rgb = texture(color_gradient,vec2(depth_step/height,0.0)).rgb*noise;
		average_color = mix(average_color,col,0.5);
		color += average_color*weight*jitter_step_scale;
	}
	color *= clamp(direction.y*15.0+0.4,0.0,1.0);
	color *= brightness;
	return color;
}
vec3 get_base_sky_color_from_sky_texture(vec3 direction) {
	float u = atan(direction.x,direction.z)/(2.0*PI)+0.5;
	float v = asin(clamp(direction.y,-1.0,1.0))/PI+0.5;
	return texture(equirectangular_sky_texture,vec2(u,v)).rgb;
}
void sky() {
	vec3 direction = normalize(EYEDIR);
	if (AT_CUBEMAP_PASS) {
		COLOR = get_base_sky_color_from_sky_texture(direction);
	} else if (AT_HALF_RES_PASS) {
		vec3 base_sky = get_base_sky_color_from_sky_texture(direction);
		if (direction.y > -0.1) {
			vec4 aurora = get_aurora_color(direction);
			base_sky = mix(base_sky,aurora.rgb,clamp(aurora.a,0.0,1.0));
		}
		COLOR = base_sky;
	} else {
		COLOR = HALF_RES_COLOR.rgb;
	}
}
