shader_type spatial;
render_mode blend_add, depth_draw_never, cull_front, unshaded;

uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 sunset_color : source_color = vec4(1.0, 0.62, 0.34, 1.0);
uniform vec3 sun_direction = vec3(0.55, 0.55, 0.62);
uniform float intensity : hint_range(0.0, 3.0) = 1.25;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Front-culled outer atmosphere shell: use inverted view dot for glowing limb halo.
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(clamp(1.0 - ndotv, 0.0, 1.0), rim_power);

	vec3 sun_dir = normalize(sun_direction);
	float sun_dot = dot(normalize(world_normal), sun_dir);
	float day_mask = smoothstep(-0.35, 0.55, sun_dot);
	float terminator = exp(-pow((sun_dot - 0.08) * 3.2, 2.0));

	vec3 col = mix(atmosphere_color.rgb, sunset_color.rgb, terminator * 0.65);
	float glow = fresnel * (0.28 + 0.72 * day_mask) * intensity;

	ALBEDO = col * glow;
	ALPHA = clamp(glow * 0.92, 0.0, 1.0);
}
