class_name Planets
extends RefCounted
## True planetary physics constants (scaled consistently to Godot world units while preserving
## authentic relative ratios) + flat-vector-in-3D coastal & planetary palettes.

const PLAYABLE_ORDER: Array[String] = [
	"earth",
	"earth_gale",
	"moon",
	"mars",
	"venus",
	"jupiter",
	"saturn",
	"uranus",
	"neptune",
]

# Consistent world scaling: 1.0 m/s^2 real gravity -> WORLD_GRAVITY_SCALE Godot units/s^2
# Earth (9.81 m/s^2) = 12.95 u/s^2 for buoyant, responsive coastal flight while keeping
# Moon (1.62 m/s^2) floaty and Jupiter (24.79 m/s^2) authentically heavy.
const WORLD_GRAVITY_SCALE := 1.32
const BIRD_REF_AREA_M2 := 0.28
const BIRD_BASE_CD := 0.42
const FLIGHT_CEILING_Y := 6.6
const FLIGHT_FLOOR_Y := -5.1

const DATA: Dictionary = {
	"earth": {
		"id": "earth",
		"chapter": 1,
		"act": 1,
		"name": "Earth",
		"subtitle": "Coastal Cliffs",
		"gravity_m_s2": 9.81,
		"pressure_atm": 1.0,
		"base_density_kg_m3": 1.225,
		"scale_height_km": 8.5,
		"airless": false,
		"ambient_heat": 0.0,
		"drag_scale": 0.85,
		"flap_impulse": 7.6,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 7.8,
		"max_fall_speed": 11.2,
		"obstacle_spacing": 12.2,
		"gap_height": 4.5,
		"stage_distance": 165.0,
		"has_boss": false,
		"finale_type": "thermal_ascent",
		"finale_name": "Coastal Thermal Ascent",
		"has_rings": false,
		"axial_tilt_deg": 23.4,
		"wind_shear_layers": [
			{"y_min": -1.2, "y_max": 2.8, "force_x": 0.45, "force_y": 0.85, "label": "Sea Breeze"},
		],
		# Flat-vector warm golden coast palette
		"sky_top": Color(0.14, 0.42, 0.80),
		"sky_mid": Color(0.42, 0.77, 0.90),
		"sky_horizon": Color(1.0, 0.75, 0.48),
		"sun_color": Color(1.0, 0.94, 0.78),
		"sun_energy": 1.9,
		"ambient_color": Color(0.62, 0.76, 0.92),
		"planet_primary": Color(0.18, 0.56, 0.78),
		"planet_secondary": Color(0.24, 0.64, 0.48),
		"planet_accent": Color(1.0, 0.94, 0.84),
		"atmo_color": Color(0.45, 0.82, 0.98),
		"atmo_intensity": 1.0,
		"cloud_color": Color(1.0, 0.97, 0.92, 0.96),
		"cloud_density": 0.65,
		"plasma_core": Color(1.0, 0.92, 0.68),
		"plasma_edge": Color(1.0, 0.42, 0.12),
		"entry_caption": "",
		"escape_caption": "",
		"logbook": {
			"headline": "1.0 g Baseline · 1.0 atm Nitrogen-Oxygen",
			"weight_note": "A 10 kg bird weighs exactly 10.0 kg here.",
			"physics_fact": "Air density drops exponentially with altitude (scale height 8.5 km). Coastal updrafts and thick sea-level air cushion every wingbeat.",
		},
	},
	"earth_gale": {
		"id": "earth_gale",
		"chapter": 2,
		"act": 1,
		"name": "Earth",
		"subtitle": "Stratospheric Gale",
		"gravity_m_s2": 9.81,
		"pressure_atm": 1.0,
		"base_density_kg_m3": 1.225,
		"scale_height_km": 8.5,
		"airless": false,
		"ambient_heat": 0.0,
		"drag_scale": 0.90,
		"flap_impulse": 7.75,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 8.4,
		"max_fall_speed": 11.8,
		"obstacle_spacing": 11.8,
		"gap_height": 4.3,
		"stage_distance": 150.0,
		"has_boss": false,
		"finale_type": "iasa_window_slam",
		"finale_name": "IASA Wind Tunnel",
		"has_rings": false,
		"axial_tilt_deg": 23.4,
		"wind_shear_layers": [
			{"y_min": 1.6, "y_max": 6.4, "force_x": -3.2, "force_y": -1.1, "label": "Stratospheric Squall"},
			{"y_min": -4.6, "y_max": -1.0, "force_x": 2.4, "force_y": 1.9, "label": "Coastal Updraft"},
		],
		"sky_top": Color(0.06, 0.09, 0.24),
		"sky_mid": Color(0.11, 0.26, 0.39),
		"sky_horizon": Color(0.24, 0.50, 0.56),
		"sun_color": Color(0.76, 0.90, 0.96),
		"sun_energy": 1.35,
		"ambient_color": Color(0.28, 0.44, 0.56),
		"planet_primary": Color(0.10, 0.28, 0.44),
		"planet_secondary": Color(0.07, 0.16, 0.28),
		"planet_accent": Color(0.55, 0.86, 0.92),
		"atmo_color": Color(0.32, 0.70, 0.82),
		"atmo_intensity": 0.95,
		"cloud_color": Color(0.14, 0.28, 0.44, 0.94),
		"cloud_density": 0.90,
		"plasma_core": Color(1.0, 0.92, 0.68),
		"plasma_edge": Color(1.0, 0.42, 0.12),
		"entry_caption": "",
		"escape_caption": "",
		"logbook": {
			"headline": "1.0 g Storm Shear · 1.0 atm",
			"weight_note": "A 10 kg bird weighs 10.0 kg here.",
			"physics_fact": "Stratospheric squalls and coastal updrafts create opposing horizontal wind-shear layers above the IASA peninsula.",
		},
	},
	"moon": {
		"id": "moon",
		"chapter": 3,
		"act": 2,
		"name": "Moon",
		"subtitle": "Sea of Tranquility",
		"gravity_m_s2": 1.62,
		"pressure_atm": 0.0,
		"base_density_kg_m3": 0.0,
		"scale_height_km": 0.0,
		"airless": true,
		"ambient_heat": 0.0,
		"thermal_mode": "none",
		"drag_scale": 0.0,
		"flap_impulse": 4.1,
		"rcs_horizontal_impulse": 4.8,
		"cruise_speed": 5.3,
		"max_fall_speed": 6.2,
		"obstacle_spacing": 33.0,
		"gap_height": 5.4,
		"stage_distance": 440.0,
		"has_boss": false,
		"finale_type": "lunar_launch_ring",
		"finale_name": "Orbital Launch Ring",
		"has_rings": false,
		"axial_tilt_deg": 1.5,
		"wind_shear_layers": [],
		"sky_top": Color(0.01, 0.015, 0.035),
		"sky_mid": Color(0.02, 0.03, 0.06),
		"sky_horizon": Color(0.05, 0.07, 0.13),
		"sun_color": Color(1.0, 0.97, 0.90),
		"sun_energy": 2.2,
		"ambient_color": Color(0.24, 0.28, 0.42),
		"planet_primary": Color(0.62, 0.64, 0.70),
		"planet_secondary": Color(0.38, 0.40, 0.46),
		"planet_accent": Color(0.86, 0.88, 0.92),
		"atmo_color": Color(0.45, 0.62, 0.95),
		"atmo_intensity": 0.12,
		"cloud_color": Color(0.75, 0.8, 0.9, 0.0),
		"cloud_density": 0.0,
		"plasma_core": Color(0.75, 0.90, 1.0),
		"plasma_edge": Color(0.28, 0.55, 1.0),
		"entry_caption": "No air to hold a wing. Only quiet inertia and cold-gas whispers.",
		"escape_caption": "Beyond the quiet craters, Mars glows like an ember.",
		"logbook": {
			"headline": "1/6th Earth Gravity · Vacuum",
			"weight_note": "A 10 kg bird weighs only 1.6 kg here.",
			"physics_fact": "With 0 atm of air, wings create zero lift and zero drag. Once you thrust forward, Newton's First Law keeps you gliding until you counter-thrust.",
		},
	},
	"mars": {
		"id": "mars",
		"chapter": 4,
		"act": 2,
		"name": "Mars",
		"subtitle": "Crimson Dust Canyons",
		"gravity_m_s2": 3.72,
		"pressure_atm": 0.006,
		"base_density_kg_m3": 0.02,
		"scale_height_km": 11.1,
		"airless": false,
		"ambient_heat": 0.0,
		"thermal_mode": "none",
		"drag_scale": 0.16,
		"flap_impulse": 5.2,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 6.7,
		"max_fall_speed": 8.8,
		"obstacle_spacing": 11.2,
		"gap_height": 4.1,
		"stage_distance": 202.0,
		"has_boss": true,
		"boss_id": "dust_devil_colossus",
		"boss_name": "Dust Devil Colossus",
		"finale_type": "boss",
		"finale_name": "Dust Devil Colossus",
		"has_rings": false,
		"axial_tilt_deg": 25.2,
		"wind_shear_layers": [
			{"y_min": -3.5, "y_max": -0.5, "force_x": -1.4, "force_y": 0.8, "label": "Dust Gust"},
		],
		"sky_top": Color(0.24, 0.14, 0.18),
		"sky_mid": Color(0.56, 0.30, 0.24),
		"sky_horizon": Color(0.92, 0.52, 0.32),
		"sun_color": Color(1.0, 0.82, 0.66),
		"sun_energy": 2.0,
		"ambient_color": Color(0.60, 0.36, 0.28),
		"planet_primary": Color(0.80, 0.36, 0.24),
		"planet_secondary": Color(0.50, 0.22, 0.16),
		"planet_accent": Color(0.96, 0.70, 0.50),
		"atmo_color": Color(0.96, 0.56, 0.36),
		"atmo_intensity": 0.68,
		"cloud_color": Color(0.92, 0.54, 0.38, 0.45),
		"cloud_density": 0.35,
		"plasma_core": Color(1.0, 0.84, 0.48),
		"plasma_edge": Color(1.0, 0.32, 0.08),
		"entry_caption": "Feather-light gravity, razor-thin air. Every wingbeat must count.",
		"escape_caption": "The red dust settles. Ahead glows the veiled furnace of Venus.",
		"logbook": {
			"headline": "0.38 g Gravity · Ultra-Thin 0.006 atm CO2",
			"weight_note": "A 10 kg bird weighs just 3.8 kg here.",
			"physics_fact": "Mars has less than 1% of Earth's air pressure. Low gravity lets you glide gently, but tiny aerodynamic drag means you keep drifting longer after every gust.",
		},
	},
	"venus": {
		"id": "venus",
		"chapter": 5,
		"act": 2,
		"name": "Venus",
		"subtitle": "Amber Sulfuric Cloud Sea",
		"gravity_m_s2": 8.87,
		"pressure_atm": 92.0,
		"base_density_kg_m3": 4.8,
		"scale_height_km": 15.9,
		"airless": false,
		"ambient_heat": 1.0,
		"thermal_mode": "heat",
		"thermal_fill_seconds": 20.0,
		"drag_scale": 2.85,
		"flap_impulse": 8.5,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 5.9,
		"max_fall_speed": 6.2,
		"obstacle_spacing": 10.8,
		"gap_height": 4.0,
		"stage_distance": 196.0,
		"has_boss": true,
		"boss_id": "sulfuric_super_cell",
		"boss_name": "Sulfuric Super-Cell",
		"finale_type": "boss",
		"finale_name": "Sulfuric Super-Cell",
		"has_rings": false,
		"axial_tilt_deg": 177.4,
		"wind_shear_layers": [
			{"y_min": -4.5, "y_max": -1.5, "force_x": -0.8, "force_y": 2.6, "label": "Convective Thermal"},
			{"y_min": 2.5, "y_max": 5.5, "force_x": -2.2, "force_y": -0.5, "label": "Super-Rotation Wind"},
		],
		"sky_top": Color(0.54, 0.30, 0.08),
		"sky_mid": Color(0.84, 0.56, 0.16),
		"sky_horizon": Color(0.98, 0.78, 0.34),
		"sun_color": Color(1.0, 0.90, 0.62),
		"sun_energy": 2.4,
		"ambient_color": Color(0.76, 0.52, 0.24),
		"planet_primary": Color(0.92, 0.64, 0.24),
		"planet_secondary": Color(0.68, 0.36, 0.12),
		"planet_accent": Color(1.0, 0.88, 0.56),
		"atmo_color": Color(1.0, 0.78, 0.34),
		"atmo_intensity": 1.45,
		"cloud_color": Color(1.0, 0.78, 0.36, 0.92),
		"cloud_density": 1.0,
		"plasma_core": Color(1.0, 0.99, 0.92),
		"plasma_edge": Color(1.0, 0.60, 0.14),
		"entry_caption": "A golden ocean of cloud so thick the air itself pushes back like honey.",
		"escape_caption": "Breaking above the amber haze—the giant king of worlds awaits.",
		"logbook": {
			"headline": "0.90 g Gravity · 92 atm Surface Pressure",
			"weight_note": "A 10 kg bird weighs 9.0 kg here.",
			"physics_fact": "Venus's dense atmosphere creates massive aerodynamic drag and convective heat. Flying near the upper cloud deck slows your fall—grab Aerogel Shields to stay cool!",
		},
	},
	"jupiter": {
		"id": "jupiter",
		"chapter": 6,
		"act": 3,
		"name": "Jupiter",
		"subtitle": "Banded Jet Streams",
		"gravity_m_s2": 24.79,
		"pressure_atm": 2.4,
		"base_density_kg_m3": 1.32,
		"scale_height_km": 27.0,
		"airless": false,
		"ambient_heat": 0.0,
		"thermal_mode": "none",
		"drag_scale": 1.15,
		"flap_impulse": 13.6,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 7.7,
		"max_fall_speed": 20.5,
		"obstacle_spacing": 11.4,
		"gap_height": 4.4,
		"stage_distance": 205.0,
		"has_boss": true,
		"boss_id": "great_red_spot",
		"boss_name": "Great Red Spot Leviathan",
		"finale_type": "boss",
		"finale_name": "Great Red Spot Leviathan",
		"has_rings": false,
		"axial_tilt_deg": 3.1,
		"wind_shear_layers": [
			{"y_min": 1.8, "y_max": 5.5, "force_x": 3.4, "force_y": 0.0, "label": "Eastward Jet"},
			{"y_min": -3.8, "y_max": -0.6, "force_x": -3.0, "force_y": -1.2, "label": "Westward Belt"},
		],
		"sky_top": Color(0.18, 0.11, 0.09),
		"sky_mid": Color(0.56, 0.32, 0.20),
		"sky_horizon": Color(0.94, 0.58, 0.36),
		"sun_color": Color(1.0, 0.88, 0.74),
		"sun_energy": 2.2,
		"ambient_color": Color(0.58, 0.40, 0.30),
		"planet_primary": Color(0.84, 0.56, 0.36),
		"planet_secondary": Color(0.54, 0.24, 0.16),
		"planet_accent": Color(0.96, 0.86, 0.70),
		"atmo_color": Color(0.96, 0.68, 0.44),
		"atmo_intensity": 1.35,
		"cloud_color": Color(0.94, 0.72, 0.52, 0.86),
		"cloud_density": 0.92,
		"plasma_core": Color(1.0, 0.96, 0.82),
		"plasma_edge": Color(1.0, 0.58, 0.16),
		"entry_caption": "2.5 times Earth's pull. Heavy wings, thunderous bands, endless horizon.",
		"escape_caption": "You outflew the Great Red Spot. Beyond lie halos of ice and gold.",
		"logbook": {
			"headline": "2.53 g Crushing Gravity · Banded Jets",
			"weight_note": "A 10 kg bird feels like 25.3 kg here!",
			"physics_fact": "Jupiter's 24.79 m/s² gravity pulls you downward more than twice as fast as Earth, while counter-flowing jet streams shear across different altitudes.",
		},
	},
	"saturn": {
		"id": "saturn",
		"chapter": 7,
		"act": 3,
		"name": "Saturn",
		"subtitle": "Shimmering Ring Plane",
		"gravity_m_s2": 10.44,
		"pressure_atm": 1.4,
		"base_density_kg_m3": 0.55,
		"scale_height_km": 59.5,
		"airless": false,
		"ambient_heat": 1.0,
		"thermal_mode": "cryo",
		"thermal_fill_seconds": 24.0,
		"drag_scale": 0.72,
		"flap_impulse": 8.6,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 7.1,
		"max_fall_speed": 14.0,
		"obstacle_spacing": 11.0,
		"gap_height": 4.1,
		"stage_distance": 199.0,
		"has_boss": true,
		"boss_id": "cryovolcano_geyser",
		"boss_name": "Cryovolcano Geyser",
		"finale_type": "boss",
		"finale_name": "Cryovolcano Geyser",
		"has_rings": true,
		"ring_color_inner": Color(0.96, 0.88, 0.70, 0.75),
		"ring_color_outer": Color(0.76, 0.84, 0.95, 0.45),
		"axial_tilt_deg": 26.7,
		"wind_shear_layers": [
			{"y_min": -4.0, "y_max": -1.0, "force_x": 0.8, "force_y": 2.4, "label": "Cryo Plume Updraft"},
		],
		"sky_top": Color(0.14, 0.15, 0.24),
		"sky_mid": Color(0.48, 0.46, 0.42),
		"sky_horizon": Color(0.92, 0.82, 0.58),
		"sun_color": Color(1.0, 0.94, 0.78),
		"sun_energy": 2.0,
		"ambient_color": Color(0.56, 0.54, 0.48),
		"planet_primary": Color(0.90, 0.80, 0.56),
		"planet_secondary": Color(0.68, 0.58, 0.38),
		"planet_accent": Color(0.98, 0.94, 0.82),
		"atmo_color": Color(0.95, 0.86, 0.62),
		"atmo_intensity": 1.1,
		"cloud_color": Color(0.96, 0.90, 0.74, 0.78),
		"cloud_density": 0.68,
		"plasma_core": Color(1.0, 0.96, 0.84),
		"plasma_edge": Color(0.92, 0.72, 0.32),
		"entry_caption": "Cathedrals of ice span the sky, catching sunlight like glass chimes.",
		"escape_caption": "Past the golden rings, the sun shrinks to a cold silver star.",
		"logbook": {
			"headline": "1.06 g Gravity · 59.5 km Tall Scale Height",
			"weight_note": "A 10 kg bird weighs 10.6 kg here.",
			"physics_fact": "Despite being huge, Saturn's low density gives it almost Earth-like gravity! Its huge scale height means air density changes very gradually with altitude.",
		},
	},
	"uranus": {
		"id": "uranus",
		"chapter": 8,
		"act": 3,
		"name": "Uranus",
		"subtitle": "The Ice Giants · Uranus & Neptune",
		"gravity_m_s2": 8.69,
		"pressure_atm": 1.3,
		"base_density_kg_m3": 0.92,
		"scale_height_km": 27.7,
		"airless": false,
		"ambient_heat": 1.0,
		"thermal_mode": "cryo",
		"thermal_fill_seconds": 21.0,
		"drag_scale": 0.92,
		"flap_impulse": 8.0,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 7.4,
		"max_fall_speed": 13.0,
		"obstacle_spacing": 10.8,
		"gap_height": 3.9,
		"stage_distance": 108.0,
		"has_boss": false,
		"finale_type": "ice_giant_orbital_skim",
		"finale_name": "Orbital Skim to Neptune",
		"has_rings": true,
		"ring_color_inner": Color(0.65, 0.92, 0.98, 0.35),
		"ring_color_outer": Color(0.42, 0.76, 0.90, 0.22),
		"axial_tilt_deg": 97.8,
		"wind_shear_layers": [
			{"y_min": 2.0, "y_max": 5.8, "force_x": -2.8, "force_y": -1.4, "label": "Polar Shear"},
			{"y_min": -4.2, "y_max": -0.8, "force_x": 2.6, "force_y": 1.5, "label": "Cyan Crosswind"},
		],
		"sky_top": Color(0.05, 0.20, 0.30),
		"sky_mid": Color(0.22, 0.56, 0.66),
		"sky_horizon": Color(0.48, 0.88, 0.92),
		"sun_color": Color(0.84, 0.96, 1.0),
		"sun_energy": 1.8,
		"ambient_color": Color(0.36, 0.66, 0.74),
		"planet_primary": Color(0.46, 0.84, 0.88),
		"planet_secondary": Color(0.24, 0.56, 0.66),
		"planet_accent": Color(0.82, 0.98, 1.0),
		"atmo_color": Color(0.42, 0.92, 0.98),
		"atmo_intensity": 1.25,
		"cloud_color": Color(0.72, 0.96, 0.98, 0.68),
		"cloud_density": 0.55,
		"plasma_core": Color(0.86, 0.98, 1.0),
		"plasma_edge": Color(0.22, 0.78, 0.98),
		"entry_caption": "A sideways world rolling through pale cyan hush and crystal crosswinds.",
		"escape_caption": "One last sapphire giant stands at the edge of the known sun.",
		"logbook": {
			"headline": "0.89 g Gravity · 97.8° Sideways Tilt",
			"weight_note": "A 10 kg bird weighs 8.9 kg here.",
			"physics_fact": "Uranus spins on its side! Methane gas absorbs red sunlight and paints the sky pale cyan while creating sharp opposing crosswind layers.",
		},
	},
	"neptune": {
		"id": "neptune",
		"chapter": 8,
		"act": 3,
		"name": "Neptune",
		"subtitle": "Supersonic Sapphire Twilight",
		"gravity_m_s2": 11.15,
		"pressure_atm": 1.5,
		"base_density_kg_m3": 1.05,
		"scale_height_km": 19.7,
		"airless": false,
		"ambient_heat": 1.0,
		"thermal_mode": "cryo",
		"thermal_fill_seconds": 20.0,
		"drag_scale": 1.08,
		"flap_impulse": 9.0,
		"rcs_horizontal_impulse": 0.0,
		"cruise_speed": 8.0,
		"max_fall_speed": 15.2,
		"obstacle_spacing": 10.6,
		"gap_height": 3.9,
		"stage_distance": 106.0,
		"has_boss": true,
		"boss_id": "great_dark_spot",
		"boss_name": "Great Dark Spot Vortex",
		"finale_type": "boss",
		"finale_name": "Great Dark Spot Vortex",
		"has_rings": false,
		"axial_tilt_deg": 28.3,
		"wind_shear_layers": [
			{"y_min": 1.5, "y_max": 5.8, "force_x": -4.2, "force_y": -1.2, "label": "Supersonic Jet"},
			{"y_min": -4.2, "y_max": -1.0, "force_x": 3.6, "force_y": 1.8, "label": "Abyssal Updraft"},
		],
		"sky_top": Color(0.02, 0.05, 0.18),
		"sky_mid": Color(0.08, 0.20, 0.54),
		"sky_horizon": Color(0.18, 0.42, 0.92),
		"sun_color": Color(0.76, 0.88, 1.0),
		"sun_energy": 1.7,
		"ambient_color": Color(0.20, 0.34, 0.70),
		"planet_primary": Color(0.14, 0.32, 0.82),
		"planet_secondary": Color(0.06, 0.14, 0.46),
		"planet_accent": Color(0.56, 0.78, 1.0),
		"atmo_color": Color(0.32, 0.56, 1.0),
		"atmo_intensity": 1.45,
		"cloud_color": Color(0.64, 0.80, 1.0, 0.72),
		"cloud_density": 0.78,
		"plasma_core": Color(0.78, 0.94, 1.0),
		"plasma_edge": Color(0.54, 0.24, 1.0),
		"entry_caption": "At the edge of twilight, supersonic cobalt winds howl faster than sound.",
		"escape_caption": "You crossed the Solar System. Ahead glimmers the silent Kuiper Void...",
		"logbook": {
			"headline": "1.14 g Gravity · 2,100 km/h Supersonic Winds",
			"weight_note": "A 10 kg bird weighs 11.4 kg here.",
			"physics_fact": "Neptune generates the fastest winds in the Solar System! Hypersonic entry compresses hydrogen and methane into vivid cyan-violet plasma.",
		},
	},
}


static func get_planet(planet_id: String) -> Dictionary:
	return DATA.get(planet_id, DATA["earth"])


static func get_next_planet_id(planet_id: String) -> String:
	var idx := PLAYABLE_ORDER.find(planet_id)
	if idx >= 0 and idx + 1 < PLAYABLE_ORDER.size():
		return PLAYABLE_ORDER[idx + 1]
	return ""


static func compute_air_density(planet: Dictionary, altitude_y: float) -> float:
	## Exponential scale-height atmosphere density curve: rho(h) = rho_0 * exp(-h / H)
	if bool(planet.get("airless", false)):
		return 0.0
	var rho0: float = float(planet.get("base_density_kg_m3", 1.0))
	var scale_h_km: float = maxf(float(planet.get("scale_height_km", 10.0)), 1.0)
	var h_km := clampf((altitude_y - FLIGHT_FLOOR_Y) * 1.9, 0.0, 32.0)
	return rho0 * exp(-h_km / scale_h_km)


static func compute_pressure_atm(planet: Dictionary, altitude_y: float) -> float:
	if bool(planet.get("airless", false)):
		return 0.0
	var p0: float = float(planet.get("pressure_atm", 1.0))
	var scale_h_km: float = maxf(float(planet.get("scale_height_km", 10.0)), 1.0)
	var h_km := clampf((altitude_y - FLIGHT_FLOOR_Y) * 1.9, 0.0, 32.0)
	return p0 * exp(-h_km / scale_h_km)


static func compute_quadratic_drag(planet: Dictionary, velocity: Vector2, altitude_y: float, cd_multiplier: float = 1.0) -> Vector2:
	## F_d = 0.5 * rho(h) * v^2 * C_d * A opposing velocity vector.
	if bool(planet.get("airless", false)):
		return Vector2.ZERO
	var speed := velocity.length()
	if speed < 0.001:
		return Vector2.ZERO
	var rho := compute_air_density(planet, altitude_y)
	var cd := BIRD_BASE_CD * cd_multiplier
	var drag_scale: float = float(planet.get("drag_scale", 1.0))
	var force_mag := 0.5 * rho * speed * speed * cd * BIRD_REF_AREA_M2 * drag_scale
	var accel_mag := minf(force_mag / 10.0, 14.0)
	return -velocity.normalized() * accel_mag


static func sample_wind_shear(planet: Dictionary, altitude_y: float) -> Vector2:
	var layers: Array = planet.get("wind_shear_layers", [])
	var wind := Vector2.ZERO
	for layer in layers:
		var y_min: float = float(layer.get("y_min", -99.0))
		var y_max: float = float(layer.get("y_max", 99.0))
		if altitude_y >= y_min and altitude_y <= y_max:
			var center := 0.5 * (y_min + y_max)
			var half := maxf(0.5 * (y_max - y_min), 0.1)
			var factor := clampf(1.0 - absf(altitude_y - center) / half * 0.45, 0.35, 1.0)
			wind += Vector2(float(layer.get("force_x", 0.0)), float(layer.get("force_y", 0.0))) * factor
	return wind


static func compute_display_airspeed_kmh(planet: Dictionary, vel: Vector2, wind: Vector2, ion_boost: bool, in_gust: bool, supersonic_ratio: float = 0.0) -> Dictionary:
	if supersonic_ratio > 0.001:
		var sr := clampf(supersonic_ratio, 0.0, 1.0)
		var dive_bonus := clampf(-vel.y / 12.0, -0.3, 1.0) * 140.0 * sr
		var super_kmh := lerpf(58.0, 1520.0, sr * sr * (3.0 - 2.0 * sr)) + dive_bonus
		return {"kmh": maxf(super_kmh, 58.0), "max_scale": 1800.0}

	if bool(planet.get("airless", false)):
		var vac_kmh := clampf(140.0 + (vel.length() / 11.5) * 140.0, 130.0, 290.0)
		return {"kmh": vac_kmh, "max_scale": 320.0}

	var cruise_ref := maxf(float(planet.get("cruise_speed", 7.8)), 1.0)
	var horiz_ratio := clampf(vel.x / cruise_ref, 0.45, 1.40)
	var base_kmh := 52.0 * horiz_ratio
	if vel.y < 0.0:
		base_kmh += clampf(-vel.y / 10.5, 0.0, 1.0) * 54.0
	else:
		base_kmh -= clampf(vel.y / 9.0, 0.0, 1.0) * 16.0

	if in_gust:
		base_kmh = clampf(base_kmh - 16.0, 26.0, 62.0)

	var max_scale := 120.0
	var pid := str(planet.get("id", ""))
	if ion_boost:
		base_kmh = clampf(base_kmh * 2.6 + 55.0, 145.0, 240.0)
		max_scale = 300.0
	elif pid in ["jupiter", "neptune"] and wind.length() > 1.6:
		base_kmh = clampf(base_kmh + wind.length() * 34.0, 135.0, 265.0)
		max_scale = 320.0

	return {"kmh": maxf(base_kmh, 24.0), "max_scale": max_scale}
