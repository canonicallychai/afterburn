shader_type canvas_item;
render_mode unshaded;
uniform vec4 fill_color : source_color = vec4(0.76862745, 0.16862745, 0.27843137, 1.0);
uniform float health_fraction : hint_range(0.0, 1.0) = 1.0;
uniform float background_opacity : hint_range(0.0, 1.0) = 0.5;
uniform vec2 fill_bounds = vec2(0.0, 1.0);
void fragment() {
    // TEXTURE is one opaque white silhouette on black. Overlapping geometry
    // has already been united, so transparency is applied exactly once.
    float mask = texture(TEXTURE, UV).r;
    float body_height = (fill_bounds.y - UV.y) / max(fill_bounds.y - fill_bounds.x, 0.00001);
    bool filled = health_fraction >= 1.0 || body_height <= health_fraction;
    float opacity = filled ? 1.0 : background_opacity;
    COLOR = vec4(fill_color.rgb, mask * fill_color.a * opacity);
}
