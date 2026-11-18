shader_type canvas_item;
render_mode unshaded;
// Flame algorithm supplied by the user; geometry uniforms provide the HUD mask.
uniform vec2 rect_size = vec2(308.0, 468.0);
uniform vec2 center_in_rect = vec2(154.0, 314.0);
uniform float radius = 120.0;
uniform float start_angle = 1.570796;
uniform float arc_angle = 4.188790;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float maximum_height = 90.0;
uniform vec4 colour_1 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 colour_2 : source_color = vec4(1.0, 0.35, 0.15, 1.0);
uniform float id = 0.0;
uniform float colour_exposure : hint_range(0.1, 2.0) = 0.7;
uniform float density_colour_strength : hint_range(0.0, 1.0) = 0.85;
uniform float white_tip_threshold : hint_range(0.5, 0.99) = 0.78;
const float PIXEL_SIZE_FAC = 60.0;

void fragment() {
    float amount = min(7.0, intensity * 7.0);
    vec4 ret_col = vec4(0.0);
    vec2 point = UV * rect_size - center_in_rect;
    if (amount >= 0.1) {
        // One flat fire plane. The mask below is independent of its UVs.
        float plane_height = radius + maximum_height * intensity;
        vec2 uv = vec2(point.x / (radius * 2.0 + 24.0), point.y / plane_height + 0.5);
        vec2 floored_uv = floor(uv * PIXEL_SIZE_FAC) / PIXEL_SIZE_FAC;
        vec2 uv_scaled_centered = floored_uv;
        uv_scaled_centered += uv_scaled_centered * 0.01 * (
            sin(-1.123 * floored_uv.x + 0.2 * TIME) *
            cos(5.3332 * floored_uv.y + TIME * 0.931));
        vec2 flame_up_vec = vec2(0.0, mod(4.0 * TIME, 10000.0) - 5000.0 + mod(1.781 * id, 1000.0));
        float scale_fac = 7.5 + 3.0 / (2.0 + 2.0 * amount);
        vec2 sv = uv_scaled_centered * scale_fac + flame_up_vec;
        float speed = mod(20.781 * id, 100.0) + sin(TIME + id) * cos(TIME * 0.151 + id);
        vec2 sv2 = vec2(0.0);
        for (int i = 0; i < 5; i++) {
            float iteration_mod = mod(float(i), 2.0) > 1.0 ? -1.0 : 1.0;
            sv2 += sv + 0.05 * sv2.yx * iteration_mod + 0.3 * (
                cos(length(sv) * 0.411) + 0.3344 * sin(length(sv)) - 0.23 * cos(length(sv)));
            sv += 0.5 * vec2(
                cos(cos(sv2.y) + speed * 0.0812) * sin(3.22 + sv2.x - speed * 0.1531),
                sin(-sv2.x * 1.21222 + 0.113785 * speed) * cos(sv2.y * 0.91213 - 0.13582 * speed));
        }
        float smoke_res = max(0.0, (
            (length((sv - flame_up_vec) / scale_fac * 5.0) + 0.1 * (length(uv_scaled_centered) - 0.5)) *
            (2.0 / (2.0 + amount * 0.2))));
        smoke_res += max(0.0, 2.0 - 0.3 * amount) * max(0.0, 2.0 * (uv_scaled_centered.y - 0.5) * (uv_scaled_centered.y - 0.5));
        if (abs(uv.x) > 0.4) {
            smoke_res += 10.0 * (abs(uv.x) - 0.4);
        }
        float central_distance = length((uv - vec2(0.0, 0.1)) * vec2(0.19, 1.0));
        if (central_distance < min(0.1, amount * 0.5) && smoke_res > 1.0) {
            smoke_res += min(8.5, amount * 10.0) * (central_distance - 0.1);
        }
        ret_col = colour_1;
        if (smoke_res > 1.0) {
            ret_col.a = 0.0;
        } else {
            if (uv.y < 0.12) {
                float y_factor = 0.12 - uv.y;
                ret_col.rgb = ret_col.rgb * (1.0 - 0.5 * y_factor) + 2.5 * y_factor * colour_2.rgb;
                ret_col.rgb += ret_col.rgb * (-2.0 + 0.5 * amount * smoke_res) * y_factor;
            }
            // Retain the supplied shader's animated density/color calculation,
            // then compress its highlights instead of letting RGB clip to white.
            vec3 original_energy = max(ret_col.rgb * colour_exposure, vec3(0.0));
            vec3 compressed = original_energy / (vec3(1.0) + original_energy);
            float energy = dot(compressed, vec3(0.2126, 0.7152, 0.0722));
            float heat = clamp(mix(energy, smoke_res, density_colour_strength), 0.0, 1.0);
            // Height only limits white to the upper region; moving density
            // determines where the yellow and white patches actually appear.
            float tip_region = smoothstep(0.01, 0.16, -uv.y);
            float yellow_mix = smoothstep(0.25, 0.82, heat) * mix(0.35, 1.0, tip_region);
            vec3 yellow = vec3(1.0, 0.94, 0.32);
            vec3 fire_colour = mix(colour_2.rgb, yellow, yellow_mix);
            float white_mix = smoothstep(white_tip_threshold, 0.95, heat) * tip_region;
            ret_col.rgb = mix(fire_colour, colour_1.rgb, white_mix);
            ret_col.a = 1.0;
        }
    }
    // Smooth geometry cuts the fire out of the circle and restricts it to the top.
    float radial_distance = length(point) - radius;
    float aa = max(fwidth(radial_distance), 0.5);
    float x = clamp(point.x, -radius + 0.01, radius - 0.01);
    float base_y = -sqrt(max(0.0, radius * radius - x * x));
    float base_angle = mod(atan(base_y, x) - start_angle + TAU, TAU);
    float edge_distance = base_angle <= arc_angle ? min(base_angle, arc_angle - base_angle) * radius : -min(TAU - base_angle, base_angle - arc_angle) * radius;
    float mask = smoothstep(-aa, aa, radial_distance);
    mask *= 1.0 - smoothstep(-1.0, 1.0, point.y);
    mask *= 1.0 - smoothstep(radius - 2.0, radius, abs(point.x));
    mask *= smoothstep(0.0, 4.0, edge_distance);
    ret_col.a *= mask * smoothstep(0.0, 0.06, intensity);
    COLOR = ret_col;
}
