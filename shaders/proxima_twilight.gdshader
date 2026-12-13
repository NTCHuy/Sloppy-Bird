shader_type sky;
// Lightweight mobile-safe sky shader for Proxima Centauri b (Act IV, Ch. 10).
// Split-horizon tidally locked twilight zone: frozen indigo sky above,
// blazing crimson red-dwarf glow near the horizon, stationary red dwarf disc,
// and pulsing solar flare radiation uniform.

uniform vec4 zenith_color : source_color = vec4(0.06, 0.08, 0.24, 1.0);
uniform vec4 twilight_color : source_color = vec4(0.42, 0.16, 0.34, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.98, 0.34, 0.16, 1.0);
uniform vec4 desert_glow_color : source_color = vec4(0.68, 0.18, 0.10, 1.0);
uniform vec4 star_color : source_color = vec4(1.0, 0.44, 0.24, 1.0);
uniform vec3 sun_direction = vec3(0.48, 0.08, -0.87);
uniform float sun_disc_radius : hint_range(0.04, 0.28) = 0.13;
uniform float flare_intensity : hint_range(0.0, 1.0) = 0.0;

float star_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.27, 0.41));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	vec3 col;
	if (y >= 0.0) {
		float low_t = smoothstep(0.0, 0.18, y);
		float top_t = smoothstep(0.16, 0.72, y);
		col = mix(horizon_color.rgb, twilight_color.rgb, low_t);
		col = mix(col, zenith_color.rgb, top_t);
	} else {
		float g_t = smoothstep(0.0, -0.34, y);
		col = mix(horizon_color.rgb * 0.92, desert_glow_color.rgb * 0.52, g_t);
	}

	// Stationary massive red dwarf star & layered corona halo
	vec3 sdir = normalize(sun_direction);
	float ang = acos(clamp(dot(dir, sdir), -1.0, 1.0));
	float corona_wide = 1.0 - smoothstep(sun_disc_radius * 1.4, sun_disc_radius * 3.8, ang);
	float corona_mid = 1.0 - smoothstep(sun_disc_radius * 1.02, sun_disc_radius * 1.85, ang);
	float disc = 1.0 - smoothstep(sun_disc_radius * 0.93, sun_disc_radius, ang);

	col = mix(col, star_color.rgb, corona_wide * (0.28 + flare_intensity * 0.38));
	col = mix(col, vec3(1.0, 0.66, 0.34), corona_mid * (0.48 + flare_intensity * 0.34));
	col = mix(col, vec3(1.0, 0.86, 0.58), disc);

	// Pulsing flare radiation wash across the twilight zone
	if (flare_intensity > 0.01) {
		float flare_band = exp(-abs(y - 0.05) * 4.2);
		col += vec3(1.0, 0.32, 0.14) * flare_band * flare_intensity * 0.55;
	}

	// Crisp upper-hemisphere twilight stars
	if (y > 0.16) {
		float star_fade = smoothstep(0.16, 0.45, y) * (1.0 - flare_intensity * 0.5);
		vec3 cell = floor(dir * 150.0);
		if (star_hash(cell) > 0.992) {
			col += vec3(0.95, 0.97, 1.0) * star_fade * 0.85;
		}
	}

	COLOR = col;
}
