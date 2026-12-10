shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.40, 0.12, 1.0);
uniform float heat_intensity : hint_range(0.0, 1.5) = 0.0;
uniform float flow_speed : hint_range(0.5, 16.0) = 7.5;
uniform vec3 bow_direction = vec3(1.0, -0.15, 0.0);

varying vec3 local_pos;
varying vec3 local_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
	local_normal = normalize(NORMAL);
	// Subtle hypersonic plasma bow-shock flutter
	float wave = sin(TIME * 22.0 + VERTEX.x * 5.0 + VERTEX.y * 4.0) * 0.035 * heat_intensity;
	VERTEX += NORMAL * (0.04 * heat_intensity + wave);
}

void fragment() {
	vec3 bow_dir = normalize(bow_direction);
	// Leading edge (beak & front wing) compresses atmosphere into incandescent plasma
	float compression = clamp(dot(normalize(local_normal), bow_dir) * 0.65 + 0.45, 0.0, 1.0);
	float rim = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.65);

	vec2 uv_flow = vec2(local_pos.x * 2.2 + TIME * flow_speed, local_pos.y * 3.4 + local_pos.z * 2.4);
	float plasma_turb = fbm(uv_flow);
	float streaks = fbm(vec2(local_pos.x * 1.4 + TIME * (flow_speed * 1.45), local_pos.y * 7.5));

	float shell = (compression * 0.72 + rim * 0.55) * (0.62 + 0.55 * plasma_turb + 0.35 * streaks);
	float energy = shell * heat_intensity;

	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(compression * 0.85 + plasma_turb * 0.35, 0.0, 1.0));
	ALBEDO = col * (1.2 + energy * 1.8);
	ALPHA = clamp(energy * 0.95, 0.0, 1.0);
}
