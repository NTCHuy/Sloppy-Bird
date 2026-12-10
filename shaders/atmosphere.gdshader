shader_type spatial;
render_mode blend_add, depth_draw_never, cull_front, unshaded;

uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 sunset_color : source_color = vec4(1.0, 0.62, 0.34, 1.0);
uniform vec3 sun_direction = vec3(0.55, 0.55, 0.62);
uniform float intensity : hint_range(0.0, 3.0) = 1.25;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float haze_band_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Clean 2-tone cel-stepped Fresnel rim halo + optional soft atmospheric haze band
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(clamp(1.0 - ndotv, 0.0, 1.0), rim_power);
	float cel_rim = mix(fresnel, smoothstep(0.32, 0.42, fresnel) * 0.85 + smoothstep(0.68, 0.78, fresnel) * 0.45, 0.55);

	vec3 sun_dir = normalize(sun_direction);
	float sun_dot = dot(normalize(world_normal), sun_dir);
	float day_mask = smoothstep(-0.30, 0.50, sun_dot);
	float terminator = smoothstep(0.0, 0.25, 0.25 - abs(sun_dot - 0.08));

	vec3 col = mix(atmosphere_color.rgb, sunset_color.rgb, terminator * 0.65);
	float haze = haze_band_strength * (0.45 + 0.55 * (1.0 - ndotv));
	float glow = max(cel_rim * (0.28 + 0.72 * day_mask) * intensity, haze);

	ALBEDO = col * glow;
	ALPHA = clamp(glow * 0.90, 0.0, 1.0);
}
