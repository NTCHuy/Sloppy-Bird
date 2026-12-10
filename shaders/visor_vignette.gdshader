shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(0.298, 0.910, 1.0, 1.0);
uniform float heat_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float cryo_mode : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.12, 1.38);
	float dist = length(centered);
	float edge = smoothstep(0.56, 0.96, dist);
	float rim = smoothstep(0.66, 0.98, dist) * 0.14;
	vec3 warm = vec3(1.0, 0.62, 0.17);
	vec3 frost = vec3(0.54, 0.94, 1.0);
	vec3 extreme_col = mix(warm, frost, cryo_mode);
	vec3 col = mix(tint_color.rgb, extreme_col, clamp((heat_ratio - 0.22) / 0.55, 0.0, 1.0));
	vec3 final_rgb = mix(vec3(0.02, 0.05, 0.10), col, clamp(rim * 4.5, 0.0, 0.85));
	float alpha = clamp((edge * 0.20 + rim) * opacity, 0.0, 0.28);
	COLOR = vec4(final_rgb, alpha);
}
