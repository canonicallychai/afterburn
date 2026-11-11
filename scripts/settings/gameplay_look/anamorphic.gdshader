// Pixel-aligned horizontal light streaks for bright scene highlights.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_enable;
uniform float threshold = 1.0;
uniform float lower_threshold = 0.75;
uniform float intensity = 0.01;
uniform vec4 flare_color : source_color = vec4(0.627451, 0.627451, 0.627451, 1.0);
uniform float width = 0.006;
uniform float pixel_size = 16.0;

const float weights[20] = {
    .3, .45, .53, .65, .78, .87, .90, .93, .96, 1.0,
    1.0, .96, .93, .90, .87, .78, .65, .53, .45, .3
};

void fragment() {
    vec2 pixel_step = SCREEN_PIXEL_SIZE * pixel_size;
    vec2 uv = floor(SCREEN_UV / pixel_step) * pixel_step;
    vec3 streak = vec3(0.0);
    for (int i = -10; i < 10; i++) {
        vec3 sample_color = texture(screen_texture, uv + vec2(float(i) * width, 0.0)).rgb;
        float luminance = dot(vec3(0.30, 0.59, 0.11), sample_color);
        streak += flare_color.rgb * smoothstep(lower_threshold, threshold, luminance) * weights[i + 10];
    }
    COLOR = vec4(texture(screen_texture, SCREEN_UV).rgb + streak * intensity, 1.0);
}
