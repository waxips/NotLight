shader_type canvas_item;

uniform vec4 color_a : source_color = vec4(0.08, 0.16, 0.12, 1.0);
uniform vec4 color_b : source_color = vec4(0.12, 0.08, 0.16, 1.0);
uniform vec4 color_center : source_color = vec4(0.08, 0.10, 0.09, 1.0);

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float horizontal_mix = smoothstep(0.08, 0.92, uv.x);
	vec3 side_color = mix(color_a.rgb, color_b.rgb, horizontal_mix);
	float center_weight = exp(-dot(centered, centered) * 5.2);
	vec3 scene_color = mix(side_color, color_center.rgb, center_weight * 0.52);
	float edge = smoothstep(0.30, 0.78, length(centered));
	float top_bottom = smoothstep(0.18, 0.58, abs(centered.y));
	vec3 dark = vec3(0.006, 0.008, 0.007);
	vec3 final_color = mix(scene_color * 0.54, dark, clamp(edge * 0.74 + top_bottom * 0.22, 0.0, 0.92));
	COLOR = vec4(final_color, 1.0);
}
