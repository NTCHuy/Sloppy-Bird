shader_type spatial;
render_mode cull_back, diffuse_toon, specular_toon;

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

	// Crisp flat-vector cel bands & smooth geometric continents (zero grainy noise)
	float wave = 0.5 + 0.5 * sin(p.x * 4.0 + p.z * 3.5 + sin(p.y * 5.0));
	float lat_bands = 0.5 + 0.5 * sin(p.y * 14.0 + cos(p.x * 3.0) * 0.6);
	float surface_mix = mix(wave, lat_bands, banding_strength);
	float cel_step = smoothstep(0.42, 0.48, surface_mix);

	vec3 col = mix(secondary_color.rgb, primary_color.rgb, cel_step);

	// Clean vector cloud ribbons & polar ice caps
	float cloud_band = smoothstep(0.68 - cloud_cover * 0.22, 0.74, 0.5 + 0.5 * sin(p.y * 9.0 + p.x * 2.5 + TIME * 0.15));
	float polar = smoothstep(0.78, 0.84, abs(p.y)) * 0.45;
	col = mix(col, accent_color.rgb, clamp(cloud_band * cloud_cover * 0.7 + polar, 0.0, 0.85));

	float sun_dot = dot(normalize(world_nrm), normalize(sun_direction));
	float fresnel = smoothstep(0.45, 0.65, 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))));

	ALBEDO = col;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	EMISSION = atmosphere_tint.rgb * fresnel * atmo_rim_strength * smoothstep(-0.25, 0.45, sun_dot) * 0.75;
}
