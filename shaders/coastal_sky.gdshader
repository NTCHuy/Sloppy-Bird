shader_type sky;

uniform vec4 zenith_color : source_color = vec4(0.14, 0.42, 0.80, 1.0);
uniform vec4 mid_sky_color : source_color = vec4(0.42, 0.77, 0.90, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.75, 0.48, 1.0);
uniform vec4 ground_color : source_color = vec4(0.11, 0.53, 0.74, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform vec3 sun_direction = vec3(0.42, 0.34, -0.84);
uniform float sun_disc_radius : hint_range(0.01, 0.20) = 0.055;
uniform float starfield_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cloud_band_color : source_color = vec4(1.0, 0.90, 0.78, 1.0);
uniform float cloud_band_strength : hint_range(0.0, 1.0) = 0.24;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mist_color : source_color = vec4(0.84, 0.90, 0.94, 1.0);

float star_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.27, 0.41));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	// Smooth 4-stop flat-vector atmospheric gradient with warm/storm horizon glow band
	vec3 sky_col;
	if (y >= 0.0) {
		float band_t = smoothstep(0.0, 0.11, y);
		float mid_t = smoothstep(0.09, 0.34, y);
		float top_t = smoothstep(0.30, 0.90, y);
		vec3 warm_lower = mix(horizon_color.rgb, mid_sky_color.rgb, 0.35);
		sky_col = mix(horizon_color.rgb, warm_lower, band_t);
		sky_col = mix(sky_col, mid_sky_color.rgb, mid_t);
		sky_col = mix(sky_col, zenith_color.rgb, top_t);

		// Soft stylized volumetric cloud-band strata integrated into the sky dome
		float strata = 0.5 + 0.5 * sin(y * 34.0 + dir.x * 3.2 + TIME * 0.06);
		float strata_mask = smoothstep(0.03, 0.14, y) * (1.0 - smoothstep(0.24, 0.52, y));
		sky_col = mix(sky_col, cloud_band_color.rgb, smoothstep(0.58, 0.74, strata) * strata_mask * cloud_band_strength);
	} else {
		float sea_t = smoothstep(0.0, -0.35, y);
		sky_col = mix(horizon_color.rgb * 0.88, ground_color.rgb, sea_t);
	}

	// Crisp flat-vector sun/moon disc & two concentric soft halo rings
	vec3 sdir = normalize(sun_direction);
	float ang = acos(clamp(dot(dir, sdir), -1.0, 1.0));
	float halo_outer = 1.0 - smoothstep(sun_disc_radius * 2.2, sun_disc_radius * 5.2, ang);
	float halo_inner = 1.0 - smoothstep(sun_disc_radius * 1.15, sun_disc_radius * 2.2, ang);
	float sun_disc = 1.0 - smoothstep(sun_disc_radius * 0.92, sun_disc_radius, ang);

	sky_col = mix(sky_col, sun_color.rgb, halo_outer * 0.22);
	sky_col = mix(sky_col, sun_color.rgb, halo_inner * 0.38);
	sky_col = mix(sky_col, sun_color.rgb, sun_disc);

	// Optional crisp geometric stars for airless/deep-space worlds (0.0 on Earth)
	if (starfield_strength > 0.01 && y > -0.1) {
		vec3 cell = floor(dir * 160.0);
		float h = star_hash(cell);
		if (h > 0.992) {
			sky_col += vec3(0.95, 0.97, 1.0) * starfield_strength * 0.85;
		}
	}

	if (mist_strength > 0.001) {
		float mist_band = 1.0 - smoothstep(-0.08, 0.28, y);
		sky_col = mix(sky_col, mist_color.rgb, clamp(mist_band * mist_strength * 0.88, 0.0, 0.92));
	}

	COLOR = sky_col;
}
