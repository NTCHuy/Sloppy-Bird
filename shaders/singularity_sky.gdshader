shader_type sky;
// Lightweight analytical gravitational lensing & Doppler-shifted accretion disk sky shader
// for Act V (Accretion Spiral & Photon Sphere). Zero texture lookups, mobile-safe.

uniform vec3 bh_direction = vec3(0.36, 0.08, -0.93);
uniform float bh_radius : hint_range(0.08, 0.30) = 0.155;
uniform float disk_tilt : hint_range(-0.6, 0.6) = 0.22;
uniform float pulse_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 gold_shift_color : source_color = vec4(1.0, 0.66, 0.20, 1.0);
uniform vec4 violet_shift_color : source_color = vec4(0.56, 0.28, 1.0, 1.0);
uniform vec4 deep_space_color : source_color = vec4(0.02, 0.015, 0.06, 1.0);

float star_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.27, 0.41));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 bh_dir = normalize(bh_direction);

	// Local orthonormal frame around the black hole axis
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), bh_dir));
	vec3 up = normalize(cross(bh_dir, right));

	float px = dot(dir, right);
	float py = dot(dir, up);
	float front = dot(dir, bh_dir);

	vec3 col = deep_space_color.rgb;
	col += vec3(0.08, 0.03, 0.14) * clamp(1.0 - abs(dir.y) * 1.8, 0.0, 1.0);

	// Subtly warped starfield around the lensing well
	float r = sqrt(px * px + py * py);
	float warp = 1.0 + 0.055 / max(r, 0.08);
	vec3 warped_dir = normalize(dir - (right * px + up * py) * (warp - 1.0) * 0.35);
	if (front > -0.25 && r > bh_radius * 1.02) {
		vec3 cell = floor(warped_dir * 165.0);
		float h = star_hash(cell);
		if (h > 0.991) {
			float bright = 0.72 + 0.28 * fract(h * 113.0);
			col += vec3(0.94, 0.96, 1.0) * bright;
		}
	}

	if (front > 0.0) {
		// Rotated elliptical coordinates for the tilted relativistic accretion disk
		float cs = cos(disk_tilt);
		float sn = sin(disk_tilt);
		float rx = px * cs - py * sn;
		float ry = px * sn + py * cs;

		float disk_dist = sqrt(rx * rx + (ry * 4.4) * (ry * 4.4));
		float swirl = 0.72 + 0.28 * sin(disk_dist * 28.0 - TIME * 2.1 + atan(ry * 4.4, rx) * 2.0);
		float disk_band = smoothstep(bh_radius * 0.95, bh_radius * 1.25, disk_dist)
			* (1.0 - smoothstep(bh_radius * 2.3, bh_radius * 4.2, disk_dist));

		// Doppler beaming: approaching left side glows bright gold, receding right side shifts violet
		float doppler = smoothstep(-bh_radius * 2.4, bh_radius * 2.4, rx);
		vec3 disk_col = mix(gold_shift_color.rgb * 1.22, violet_shift_color.rgb * 1.05, doppler);
		col = mix(col, disk_col, clamp(disk_band * swirl * (0.86 + pulse_intensity * 0.25), 0.0, 0.95));

		// Lensed upper/lower Einstein arc halo & crisp photon ring
		float einstein_ring = exp(-pow((r - bh_radius * 1.08) / 0.022, 2.0));
		float outer_glow = exp(-pow((r - bh_radius * 1.18) / 0.095, 2.0));
		vec3 ring_col = mix(vec3(1.0, 0.88, 0.56), vec3(0.76, 0.52, 1.0), smoothstep(-bh_radius, bh_radius, rx));
		col += ring_col * outer_glow * (0.48 + pulse_intensity * 0.35);
		col += vec3(1.0, 0.94, 0.78) * einstein_ring * (1.15 + pulse_intensity * 0.45);

		// Pitch-black Event Horizon shadow sphere
		float shadow = 1.0 - smoothstep(bh_radius * 0.92, bh_radius, r);
		col = mix(col, vec3(0.008, 0.006, 0.018), shadow);
	}

	COLOR = col;
}
