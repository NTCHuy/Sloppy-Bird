shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 primary_color : source_color = vec4(0.20, 0.48, 0.76, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.32, 0.64, 0.44, 1.0);
uniform vec4 accent_color : source_color = vec4(0.98, 0.92, 0.80, 1.0);
uniform vec4 atmosphere_tint : source_color = vec4(0.50, 0.78, 1.0, 1.0);
uniform vec3 sun_direction = vec3(0.55, 0.55, 0.62);
uniform float banding_strength : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;
uniform float spin_speed : hint_range(-0.3, 0.3) = 0.015;
uniform float atmo_rim_strength : hint_range(0.0, 2.0) = 0.85;

varying vec3 obj_pos;
varying vec3 world_nrm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0,0,0)), hash3(i + vec3(1,0,0)), f.x),
			mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x),
			mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x), f.y),
		f.z
	);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	obj_pos = normalize(VERTEX);
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float angle = TIME * spin_speed;
	float ca = cos(angle);
	float sa = sin(angle);
	vec3 p = vec3(
		obj_pos.x * ca - obj_pos.z * sa,
		obj_pos.y,
		obj_pos.x * sa + obj_pos.z * ca
	);

	// Painterly continents/craters + atmospheric jet banding
	float base_noise = fbm3(p * 3.8);
	float swirl = fbm3(p * 6.5 + vec3(base_noise * 1.4, p.y * 2.0, 0.0));
	float lat_bands = 0.5 + 0.5 * sin(p.y * 18.0 + swirl * 3.6);
	float surface_mix = mix(base_noise, lat_bands, banding_strength);

	vec3 col = mix(secondary_color.rgb, primary_color.rgb, smoothstep(0.28, 0.72, surface_mix));

	// High cloud ribbons & polar frost accents
	float clouds = smoothstep(0.56 - cloud_cover * 0.25, 0.80, fbm3(p * 5.2 + vec3(TIME * 0.025, 0.0, 0.0)));
	float polar = smoothstep(0.74, 0.94, abs(p.y)) * 0.35;
	col = mix(col, accent_color.rgb, clamp(clouds * cloud_cover + polar, 0.0, 0.85));

	// Sky-inspired warm golden-hour terminator & Fresnel limb scattering
	float sun_dot = dot(normalize(world_nrm), normalize(sun_direction));
	float terminator = exp(-pow((sun_dot - 0.05) * 4.2, 2.0));
	float fresnel = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.8);

	ALBEDO = col;
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
	EMISSION = (atmosphere_tint.rgb * fresnel * atmo_rim_strength * smoothstep(-0.35, 0.65, sun_dot))
		+ (accent_color.rgb * terminator * 0.16);
}
