shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

instance uniform float brightness = 1.0;

void fragment() {
    float along = UV.y;
    float taper = mix(0.18, 1.0, smoothstep(0.0, 0.85, along));
    float across = abs(UV.x * 2.0 - 1.0) / taper;
    float feather = exp(-across * across * 5.0) * (1.0 - smoothstep(0.65, 1.0, across));
    float ends = smoothstep(0.0, 0.2, along) * (1.0 - smoothstep(0.88, 1.0, along));
    ALBEDO = vec3(1.0);
    EMISSION = vec3(8.0) * brightness;
    ALPHA = feather * ends * brightness;
}
