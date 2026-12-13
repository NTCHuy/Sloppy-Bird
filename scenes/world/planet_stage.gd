class_name PlanetStage
extends Node3D
## Unified Single-3D-Scene World for Sloppy Bird.
## Chapter 1 (Earth — Coastal Cliffs) renders a vibrant flat-vector-in-3D coastline:
## layered parallax hills, turquoise ocean, geometric sea stacks, rotating white wind
## turbines, stylized clouds, and a warm sky gradient shader.
## Act II/III planetary worlds remain wired for F12 debug testing.

signal stage_progress_changed(progress: float, in_boss: bool, boss_name: String, boss_phase: int, boss_progress: float)
signal stage_cleared(planet_id: String, score: int, has_next: bool)
signal stage_failed(planet_id: String, at_boss_checkpoint: bool)
signal freeplay_failed(final_score: int, hi_score: int, is_new_record: bool, distance_m: int, biomes_visited: int)
signal freeplay_biome_changed(biome_idx: int, biome_name: String, distance_m: int)
signal freeplay_weather_changed(weather_label: String)
signal critical_crosswind_changed(active: bool, strength: float)
signal score_changed(score: int)
signal visor_overlay_updated(data: Dictionary)

const PlanetsData = preload("res://data/planets.gd")
const StoryActsData = preload("res://data/story_acts.gd")
const PLANET_SHADER = preload("res://shaders/stylized_planet.gdshader")
const ATMO_SHADER = preload("res://shaders/atmosphere.gdshader")
const PROXIMA_SKY_SHADER = preload("res://shaders/proxima_twilight.gdshader")
const SINGULARITY_SKY_SHADER = preload("res://shaders/singularity_sky.gdshader")
const BIRD_SCENE = preload("res://scenes/bird/sloppy_bird.tscn")

@onready var camera: Camera3D = $Camera3D
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var cinema: CinemaDirector = $CinemaDirector

var bird: SloppyBird
var boss: BossEntity

var current_planet: Dictionary = {}
var current_planet_id: String = "earth"
var is_running_stage: bool = false
var in_boss_phase: bool = false
var score: int = 0
var _stage_start_x: float = 0.0
var _next_obstacle_x: float = 18.0
var _next_powerup_x: float = 28.0
var _next_aerogel_x: float = 48.0
var _boss_aerogel_timer: float = 11.0
var _finale_spawned: bool = false
var _rng := RandomNumberGenerator.new()

# Coastal Cliffs / Stratospheric Gale (Earth Act I) 5-layer flat-vector 3D vista
var _coastal_world: Node3D
var _sea_mat: StandardMaterial3D
var _horizon_mat: StandardMaterial3D
var _coastal_cloud_mat: StandardMaterial3D
var _mist_wisp_mat: StandardMaterial3D
var _archipelago_mat: StandardMaterial3D
var _archipelago_crest_mat: StandardMaterial3D
var _peninsula_mat: StandardMaterial3D
var _peninsula_cliff_mat: StandardMaterial3D
var _wave_layers: Array[Dictionary] = []
var _ocean_shimmer_bars: Array[MeshInstance3D] = []
var _hill_layers: Array[Dictionary] = []
var _coastal_clouds: Array[Node3D] = []
var _breeze_ribbons: Array[MeshInstance3D] = []
var _fg_mist_wisps: Array[MeshInstance3D] = []
var _lighthouse_beams: Array[Node3D] = []
var _turbine_rotors: Array[Node3D] = []
var _blinking_beacons: Array[StandardMaterial3D] = []
var _anim_time: float = 0.0

# Chapter 2 Storm FX
var _storm_fx_root: Node3D
var _rain_particles: GPUParticles3D
var _gust_ribbons: Array[MeshInstance3D] = []
var _distant_iasa_silhouette: Node3D

# Space / Outer-Planet backdrop (Act II/III via F12)
var _space_world: Node3D
var _planet_mesh: MeshInstance3D
var _planet_mat: ShaderMaterial
var _atmo_mesh: MeshInstance3D
var _atmo_mat: ShaderMaterial
var _ring_mesh: MeshInstance3D
var _distant_earth: MeshInstance3D
var _lunar_launchpad: Node3D
var _space_clouds: Array[Node3D] = []
var _wind_ribbons: Array[MeshInstance3D] = []
var _lunar_vista: Node3D
var _lunar_layers: Array[Dictionary] = []
var _mars_vista: Node3D
var _mars_layers: Array[Dictionary] = []
var _mars_dust_ribbons: Array[MeshInstance3D] = []
var _mars_dust_particles: GPUParticles3D
var _venus_vista: Node3D
var _venus_cloud_layers: Array[Dictionary] = []
var _venus_haze_particles: GPUParticles3D
var _galilean_moons: Node3D
var _jupiter_vista: Node3D
var _jupiter_layers: Array[Dictionary] = []
var _jupiter_jet_ribbons: Array[Dictionary] = []
var _jupiter_lightning_mats: Array[StandardMaterial3D] = []
var _jupiter_lightning_timers: Array[float] = []
var _saturn_vista: Node3D
var _saturn_layers: Array[Dictionary] = []
var _saturn_sky_rings: Node3D
var _saturn_ice_particles: GPUParticles3D
var _uranus_vista: Node3D
var _uranus_layers: Array[Dictionary] = []
var _uranus_tilted_rings: Node3D
var _uranus_crosswind_ribbons: Array[Dictionary] = []
var _neptune_vista: Node3D
var _neptune_layers: Array[Dictionary] = []
var _neptune_supersonic_ribbons: Array[MeshInstance3D] = []
var _neptune_cirrus_clouds: Array[Node3D] = []
var _voyager_skiff: Node3D
var _voyager_beacon_mat: StandardMaterial3D
var _coastal_sky_mat: ShaderMaterial
var _proxima_sky_mat: ShaderMaterial
var _singularity_sky_mat: ShaderMaterial
var _heliopause_vista: Node3D
var _proxima_vista: Node3D
var _singularity_vista: Node3D
var _pale_blue_dot: MeshInstance3D
var _bow_shock_timer: float = 8.5
var _flare_timer: float = 9.0
var _flare_active_timer: float = 0.0
var _flare_telegraph_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _next_gyro_x: float = 58.0
var _boss_gyro_toggle: bool = false
var _carried_chapter_score: int = 0

# Active Physical Wind Gust Zones
var _gust_zones: Array[Dictionary] = []
var _next_gust_x: float = 34.0

# Earth Freeplay Mode (6 Endless Procedural Biomes)
const FREEPLAY_BIOMES: Array[Dictionary] = [
	{
		"name": "Rural & Farmland",
		"sky_top": Color(0.18, 0.50, 0.84),
		"sky_mid": Color(0.50, 0.80, 0.92),
		"sky_horizon": Color(0.98, 0.84, 0.56),
		"bg_col": Color(0.46, 0.68, 0.52),
		"mid_col": Color(0.28, 0.62, 0.30),
		"floor_col": Color(0.36, 0.58, 0.24),
		"cloud_col": Color(1.0, 0.98, 0.92, 0.88),
		"gusty": false,
	},
	{
		"name": "Coastal & Archipelago",
		"sky_top": Color(0.14, 0.42, 0.80),
		"sky_mid": Color(0.42, 0.77, 0.90),
		"sky_horizon": Color(1.0, 0.75, 0.48),
		"bg_col": Color(0.42, 0.62, 0.82),
		"mid_col": Color(0.18, 0.58, 0.48),
		"floor_col": Color(0.08, 0.46, 0.70),
		"cloud_col": Color(1.0, 0.97, 0.92, 0.90),
		"gusty": true,
	},
	{
		"name": "Suburban & Industrial",
		"sky_top": Color(0.22, 0.44, 0.74),
		"sky_mid": Color(0.56, 0.72, 0.84),
		"sky_horizon": Color(0.96, 0.74, 0.52),
		"bg_col": Color(0.44, 0.50, 0.62),
		"mid_col": Color(0.32, 0.42, 0.50),
		"floor_col": Color(0.24, 0.30, 0.34),
		"cloud_col": Color(0.94, 0.92, 0.90, 0.84),
		"gusty": false,
	},
	{
		"name": "Skyscraper Metropolitan",
		"sky_top": Color(0.10, 0.20, 0.46),
		"sky_mid": Color(0.34, 0.48, 0.74),
		"sky_horizon": Color(0.98, 0.62, 0.42),
		"bg_col": Color(0.22, 0.30, 0.48),
		"mid_col": Color(0.14, 0.22, 0.38),
		"floor_col": Color(0.10, 0.14, 0.24),
		"cloud_col": Color(0.96, 0.86, 0.78, 0.78),
		"gusty": true,
	},
	{
		"name": "Dense Forests & Mountains",
		"sky_top": Color(0.12, 0.34, 0.58),
		"sky_mid": Color(0.38, 0.68, 0.78),
		"sky_horizon": Color(0.84, 0.94, 0.88),
		"bg_col": Color(0.36, 0.52, 0.66),
		"mid_col": Color(0.14, 0.40, 0.28),
		"floor_col": Color(0.08, 0.28, 0.18),
		"cloud_col": Color(0.92, 0.98, 0.96, 0.85),
		"gusty": true,
	},
	{
		"name": "Desert & Canyons",
		"sky_top": Color(0.18, 0.42, 0.78),
		"sky_mid": Color(0.62, 0.72, 0.86),
		"sky_horizon": Color(1.0, 0.74, 0.40),
		"bg_col": Color(0.74, 0.44, 0.28),
		"mid_col": Color(0.66, 0.30, 0.18),
		"floor_col": Color(0.56, 0.24, 0.14),
		"cloud_col": Color(1.0, 0.94, 0.80, 0.75),
		"gusty": false,
	},
]
var is_freeplay: bool = false
var _freeplay_biome_idx: int = 0
var _freeplay_biomes_visited: Dictionary = {}
var _freeplay_last_dist_score: int = 0
var _fp_obstacles_since_suit: int = 0
var _fp_suit_min_obstacles: int = 30
var _debris_particles: GPUParticles3D
var _freeplay_backdrop: Node3D
var _fp_bg_mat: StandardMaterial3D
var _fp_mid_mat: StandardMaterial3D
var _fp_floor_mat: StandardMaterial3D
var _fp_cloud_mat: StandardMaterial3D
var _fp_layers: Array[Dictionary] = []
var _fp_mid_ridge_tiles: Array[Node3D] = []
var _fp_city_skyline: Node3D
var _fp_city_tiles: Array[Node3D] = []
var _fp_city_blend: float = 0.0
var _fp_clouds: Array[Node3D] = []
var _fp_sky_top: Color = Color(0.18, 0.50, 0.84)
var _fp_sky_mid: Color = Color(0.50, 0.80, 0.92)
var _fp_sky_horizon: Color = Color(0.98, 0.84, 0.56)

enum FreeplayWeather {
	CLEAR_GOLDEN,
	COASTAL_RAIN,
	WINTER_SNOW,
	AUTUMN_BREEZE,
	MORNING_MIST,
}
const FREEPLAY_WEATHERS: Array[Dictionary] = [
	{
		"id": FreeplayWeather.CLEAR_GOLDEN,
		"label": "CLEAR GOLDEN",
		"sky_top": Color(0.18, 0.50, 0.86),
		"sky_mid": Color(0.54, 0.82, 0.94),
		"sky_horizon": Color(1.0, 0.82, 0.52),
		"tint_weight": 0.20,
		"mist": 0.0,
		"mist_color": Color(0.95, 0.92, 0.86),
		"sun_mult": 1.05,
		"rain_audio": 0.0,
		"wind_audio": 0.14,
		"gust_rate": 0.25,
		"gust_scale": 0.72,
	},
	{
		"id": FreeplayWeather.COASTAL_RAIN,
		"label": "RAIN SQUALL",
		"sky_top": Color(0.08, 0.16, 0.26),
		"sky_mid": Color(0.16, 0.30, 0.40),
		"sky_horizon": Color(0.32, 0.46, 0.54),
		"tint_weight": 0.72,
		"mist": 0.22,
		"mist_color": Color(0.46, 0.58, 0.66),
		"sun_mult": 0.62,
		"rain_audio": 0.62,
		"wind_audio": 0.54,
		"gust_rate": 1.0,
		"gust_scale": 0.92,
	},
	{
		"id": FreeplayWeather.WINTER_SNOW,
		"label": "SNOWFALL",
		"sky_top": Color(0.18, 0.28, 0.48),
		"sky_mid": Color(0.52, 0.68, 0.86),
		"sky_horizon": Color(0.84, 0.92, 0.98),
		"tint_weight": 0.66,
		"mist": 0.38,
		"mist_color": Color(0.86, 0.93, 0.98),
		"sun_mult": 0.82,
		"rain_audio": 0.0,
		"wind_audio": 0.12,
		"gust_rate": 0.0,
		"gust_scale": 0.55,
	},
	{
		"id": FreeplayWeather.AUTUMN_BREEZE,
		"label": "AUTUMN BREEZE",
		"sky_top": Color(0.28, 0.26, 0.46),
		"sky_mid": Color(0.74, 0.46, 0.30),
		"sky_horizon": Color(1.0, 0.72, 0.36),
		"tint_weight": 0.68,
		"mist": 0.14,
		"mist_color": Color(0.96, 0.76, 0.52),
		"sun_mult": 0.96,
		"rain_audio": 0.0,
		"wind_audio": 0.32,
		"gust_rate": 0.55,
		"gust_scale": 0.72,
	},
	{
		"id": FreeplayWeather.MORNING_MIST,
		"label": "MORNING MIST",
		"sky_top": Color(0.46, 0.62, 0.78),
		"sky_mid": Color(0.74, 0.84, 0.90),
		"sky_horizon": Color(0.92, 0.94, 0.96),
		"tint_weight": 0.70,
		"mist": 0.78,
		"mist_color": Color(0.88, 0.93, 0.96),
		"sun_mult": 0.78,
		"rain_audio": 0.0,
		"wind_audio": 0.10,
		"gust_rate": 0.0,
		"gust_scale": 0.5,
	},
]
var _fp_weather_idx: int = FreeplayWeather.CLEAR_GOLDEN
var _fp_weather_timer: float = 26.0
var _fp_weather_obs_count: int = 0
var _fp_weather_obs_target: int = 12
var _fp_weather_tween: Tween
var _fp_w_sky_top: Color = Color(0.18, 0.50, 0.86)
var _fp_w_sky_mid: Color = Color(0.54, 0.82, 0.94)
var _fp_w_sky_horizon: Color = Color(1.0, 0.82, 0.52)
var _fp_w_tint_weight: float = 0.20
var _fp_w_mist: float = 0.0
var _fp_w_mist_color: Color = Color(0.92, 0.94, 0.96)
var _fp_w_sun_mult: float = 1.0
var _fp_rain_particles: GPUParticles3D
var _fp_snow_particles: GPUParticles3D
var _fp_leaf_particles: GPUParticles3D
var _fp_mist_band: MeshInstance3D
var _fp_mist_mat: StandardMaterial3D
var _default_sun_transform: Transform3D

# Gameplay entities & pooled caches
const GHOST_DOT_COUNT := 12
var _obstacles: Array[Dictionary] = []
var _powerups: Array[Dictionary] = []
var _finale_rings: Array[Dictionary] = []
var _ghost_mm_inst: MultiMeshInstance3D
var _ghost_mm: MultiMesh
var _act2_mesh_cache: Dictionary = {}
var _act2_mat_cache: Dictionary = {}


func _ready() -> void:
	_rng.randomize()
	bird = BIRD_SCENE.instantiate() as SloppyBird
	bird.name = "SloppyBird"
	add_child(bird)

	boss = BossEntity.new()
	boss.name = "BossEntity"
	boss.visible = false
	add_child(boss)

	_init_act2_obstacle_cache()
	_init_freeplay_biome_cache()
	_build_coastal_cliffs_environment()
	_build_freeplay_environment()
	_build_space_planetary_environment()
	_build_ghost_trajectory_arc()
	_build_debris_particles()
	if world_env and world_env.environment and world_env.environment.sky and world_env.environment.sky.sky_material is ShaderMaterial:
		_coastal_sky_mat = world_env.environment.sky.sky_material as ShaderMaterial
	_proxima_sky_mat = ShaderMaterial.new()
	_proxima_sky_mat.shader = PROXIMA_SKY_SHADER
	_singularity_sky_mat = ShaderMaterial.new()
	_singularity_sky_mat.shader = SINGULARITY_SKY_SHADER

	cinema.setup(camera, bird)
	_default_sun_transform = sun_light.transform
	cinema.cutscene_finished.connect(_on_cutscene_finished)
	cinema.freeplay_intro_env_updated.connect(_on_freeplay_intro_env_updated)
	bird.bird_defeated.connect(_on_bird_defeated)
	bird.sonic_boom_triggered.connect(_on_sonic_boom_triggered)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.ring_resonated.connect(_on_boss_ring_resonated)
	boss.boss_calmed.connect(_on_boss_calmed)
	SettingsManager.settings_changed.connect(_apply_graphics_settings)

	start_title_backdrop()
	_apply_graphics_settings()


func start_title_backdrop() -> void:
	is_freeplay = false
	is_running_stage = false
	in_boss_phase = false
	_reset_freeplay_weather_fx()
	_clear_dynamic_objects()
	boss.visible = false
	cinema.hide_iasa_facility()
	cinema.hide_freeplay_intro(false)
	sun_light.transform = _default_sun_transform
	apply_planet_environment("earth")
	bird.configure_for_planet(PlanetsData.get_planet("earth"), 0)
	AudioDirector.set_rain_intensity(0.0)
	AudioDirector.set_airspeed(0.0, true)
	cinema.set_title_orbit()


func launch_planet(planet_id: String, mode: GameState.LaunchMode) -> void:
	if planet_id == "uranus" and mode == GameState.LaunchMode.BOSS_ENCOUNTER:
		launch_planet("neptune", GameState.LaunchMode.BOSS_ENCOUNTER)
		return
	if planet_id in ["jupiter", "heliopause", "accretion_spiral"] and mode == GameState.LaunchMode.PLAY_CHAPTER:
		launch_inter_act_transition(planet_id)
		return
	is_freeplay = false
	current_planet_id = planet_id
	current_planet = PlanetsData.get_planet(planet_id)
	is_running_stage = false
	in_boss_phase = false
	_finale_spawned = false
	_reset_freeplay_weather_fx()
	GameState.checkpoint_at_boss = (mode == GameState.LaunchMode.BOSS_ENCOUNTER)
	score = _carried_chapter_score if (planet_id == "neptune" and _carried_chapter_score > 0) else 0
	_carried_chapter_score = 0
	score_changed.emit(score)
	_clear_dynamic_objects()
	boss.visible = false
	cinema.hide_iasa_facility()
	cinema.hide_freeplay_intro(false)
	sun_light.transform = _default_sun_transform

	apply_planet_environment(planet_id)
	var suit_tier := GameState.get_suit_tier_for_planet(planet_id)
	bird.configure_for_planet(current_planet, suit_tier)
	bird.global_position = Vector3(0.0, 1.0, 0.0)
	_stage_start_x = 0.0
	_next_obstacle_x = 26.0 if planet_id == "moon" else 18.0
	_next_powerup_x = 29.0
	_next_aerogel_x = 48.0
	_next_gyro_x = 58.0
	_next_gust_x = 34.0
	_boss_aerogel_timer = 11.0
	_boss_gyro_toggle = false

	GameState.unlock_logbook(planet_id)
	AudioDirector.set_planet_soundscape(planet_id)

	match mode:
		GameState.LaunchMode.STORY_PROLOGUE:
			_lunar_launchpad.visible = (planet_id == "moon")
			if planet_id == "earth":
				GameState.set_suit_state(GameState.SuitState.BARE)
				_coastal_world.visible = false
				for init_x in [18.0, 30.2, 42.4]:
					_spawn_obstacle_pair(init_x)
				_next_obstacle_x = 54.6
				cinema.play_story_prologue()
			elif GameState.is_act_one(planet_id):
				GameState.set_suit_state(GameState.SuitState.BARE)
				cinema.play_stage_intro(current_planet)
			else:
				cinema.play_prologue(current_planet)
		GameState.LaunchMode.CINEMA_IASA_SEQUENCE:
			_lunar_launchpad.visible = false
			GameState.set_suit_state(GameState.SuitState.BARE)
			_start_iasa_window_slam_sequence(Vector3(11.5, 0.0, 0.0))
		GameState.LaunchMode.CINEMA_REENTRY:
			_lunar_launchpad.visible = (planet_id == "moon")
			if GameState.is_act_one(planet_id):
				GameState.set_suit_state(GameState.SuitState.BARE)
				cinema.play_stage_intro(current_planet)
			elif planet_id == "moon":
				cinema.play_lunar_retro_descent(current_planet)
			else:
				cinema.play_reentry_burn(current_planet)
		GameState.LaunchMode.BOSS_ENCOUNTER:
			_lunar_launchpad.visible = false
			if bool(current_planet.get("has_boss", false)):
				_begin_boss_encounter()
			else:
				bird.global_position = Vector3(float(current_planet.get("stage_distance", 165.0)) - 22.0, 1.0, 0.0)
				_stage_start_x = 0.0
				_next_obstacle_x = bird.global_position.x + 999.0
				cinema.play_stage_intro(current_planet)
		_:
			_lunar_launchpad.visible = (planet_id == "moon")
			if GameState.is_act_one(planet_id):
				cinema.play_stage_intro(current_planet)
			elif planet_id == "moon":
				cinema.play_lunar_retro_descent(current_planet)
			else:
				cinema.play_reentry_burn(current_planet)


func retry_current_stage(from_boss_checkpoint: bool) -> void:
	if is_freeplay:
		launch_earth_freeplay(false)
	elif from_boss_checkpoint and bool(current_planet.get("has_boss", false)):
		launch_planet(current_planet_id, GameState.LaunchMode.BOSS_ENCOUNTER)
	elif current_planet_id == "jupiter":
		launch_planet("jupiter", GameState.LaunchMode.CINEMA_REENTRY)
	else:
		launch_planet(current_planet_id, GameState.LaunchMode.PLAY_CHAPTER)


func launch_earth_freeplay(_play_intro: bool = false) -> void:
	is_freeplay = true
	current_planet_id = "earth"
	current_planet = PlanetsData.get_planet("earth")
	in_boss_phase = false
	_finale_spawned = false
	score = 0
	_freeplay_last_dist_score = 0
	_freeplay_biome_idx = 0
	_freeplay_biomes_visited.clear()
	_freeplay_biomes_visited[0] = true
	score_changed.emit(score)
	_clear_dynamic_objects()
	boss.visible = false
	cinema.hide_iasa_facility()
	cinema.hide_freeplay_intro(false)
	sun_light.transform = _default_sun_transform

	apply_planet_environment("earth")
	_coastal_world.visible = false
	_space_world.visible = false
	if _freeplay_backdrop:
		_freeplay_backdrop.visible = true
	_apply_freeplay_palette_immediate(0)
	_transition_freeplay_weather(FreeplayWeather.CLEAR_GOLDEN, true, false)
	bird.configure_for_planet(current_planet, 0)
	bird.global_position = Vector3(0.0, 1.0, 0.0)
	_stage_start_x = 0.0
	for init_x in [18.0, 30.0, 42.0]:
		_spawn_freeplay_obstacle(init_x, 0)
	_next_obstacle_x = 54.0
	_next_powerup_x = 34.0
	_fp_obstacles_since_suit = 0
	_fp_suit_min_obstacles = _rng.randi_range(28, 35)
	_next_gust_x = 42.0
	AudioDirector.set_planet_soundscape("earth")
	freeplay_biome_changed.emit(0, str(FREEPLAY_BIOMES[0]["name"]), 0)
	if camera:
		camera.global_position = Vector3(
			CinemaDirector.GAMEPLAY_CAM_OFFSET.x,
			clampf(1.0 * 0.18 + CinemaDirector.GAMEPLAY_CAM_OFFSET.y, -1.0, 1.5),
			CinemaDirector.GAMEPLAY_CAM_OFFSET.z
		)
		camera.fov = CinemaDirector.GAMEPLAY_FOV
		camera.look_at(Vector3(CinemaDirector.GAMEPLAY_LOOK_OFFSET.x, clampf(1.0 * 0.14 + CinemaDirector.GAMEPLAY_LOOK_OFFSET.y, -1.0, 1.4), 0.0), Vector3.UP)
	cinema.enter_gameplay_lock(true)
	is_running_stage = true


func _on_freeplay_intro_env_updated(sky_top: Color, sky_mid: Color, sky_horizon: Color, ground_col: Color, sun_dir: Vector3, sun_energy: float, show_backdrop: bool) -> void:
	if is_freeplay:
		if _freeplay_backdrop:
			_freeplay_backdrop.visible = show_backdrop
	elif current_planet_id == "earth":
		if _coastal_world:
			_coastal_world.visible = show_backdrop
	var env := world_env.environment
	if env and env.sky and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("zenith_color", sky_top)
		sm.set_shader_parameter("mid_sky_color", sky_mid)
		sm.set_shader_parameter("horizon_color", sky_horizon)
		sm.set_shader_parameter("ground_color", ground_col)
		sm.set_shader_parameter("sun_direction", sun_dir)
		sm.set_shader_parameter("starfield_strength", 0.0)
	if sun_light:
		sun_light.light_energy = sun_energy
		var dir := sun_dir.normalized()
		var up_v := Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD
		var origin := Vector3(0.0, 12.0, 10.0)
		sun_light.look_at_from_position(origin, origin - dir * 10.0, up_v)


func launch_inter_act_transition(dest_planet_id: String) -> void:
	current_planet_id = dest_planet_id
	current_planet = PlanetsData.get_planet(dest_planet_id)
	is_running_stage = false
	in_boss_phase = false
	_finale_spawned = false
	_clear_dynamic_objects()
	boss.visible = false
	cinema.hide_iasa_facility()
	cinema.hide_freeplay_intro(false)
	sun_light.transform = _default_sun_transform

	apply_planet_environment(dest_planet_id)
	# Deep space transit: hide surface vistas, enable starfield, illuminate distant destination planet
	if _lunar_vista:
		_lunar_vista.visible = false
	if _mars_vista:
		_mars_vista.visible = false
	if _venus_vista:
		_venus_vista.visible = false
	if _mars_dust_particles:
		_mars_dust_particles.emitting = false
	if _venus_haze_particles:
		_venus_haze_particles.emitting = false
	if _jupiter_vista:
		_jupiter_vista.visible = false
	if _saturn_vista:
		_saturn_vista.visible = false
	if _saturn_ice_particles:
		_saturn_ice_particles.emitting = false
	if _uranus_vista:
		_uranus_vista.visible = false
	if _neptune_vista:
		_neptune_vista.visible = false
	if _heliopause_vista:
		_heliopause_vista.visible = false
	if _proxima_vista:
		_proxima_vista.visible = false
	if _singularity_vista:
		_singularity_vista.visible = false
	if _pale_blue_dot:
		_pale_blue_dot.visible = false
	if _voyager_skiff:
		_voyager_skiff.visible = (dest_planet_id == "heliopause")
		if _voyager_skiff.visible:
			_voyager_skiff.position = Vector3(16.0, 2.2, -10.0)
	if _distant_earth:
		_distant_earth.visible = (dest_planet_id == "moon")
	if _lunar_launchpad:
		_lunar_launchpad.visible = false
	var is_singularity_dest := dest_planet_id in ["accretion_spiral", "photon_sphere"]
	if not is_singularity_dest and world_env and world_env.environment and world_env.environment.sky and world_env.environment.sky.sky_material is ShaderMaterial:
		(world_env.environment.sky.sky_material as ShaderMaterial).set_shader_parameter("starfield_strength", 1.0)
	if _planet_mesh and _atmo_mesh:
		_planet_mesh.visible = not is_singularity_dest
		_planet_mesh.scale = Vector3.ONE * 0.36
		_planet_mesh.position = Vector3(26.0, -3.5, -44.0)
		_atmo_mesh.visible = not is_singularity_dest
		_atmo_mesh.scale = Vector3.ONE * 0.36
		_atmo_mesh.position = _planet_mesh.position
	if _galilean_moons:
		_galilean_moons.visible = (dest_planet_id == "jupiter")
		if _galilean_moons.visible and _planet_mesh:
			_galilean_moons.position = _planet_mesh.position

	bird.configure_for_planet(current_planet, GameState.get_suit_tier_for_planet(dest_planet_id))
	GameState.unlock_logbook(dest_planet_id)
	AudioDirector.set_planet_soundscape(dest_planet_id)
	cinema.play_inter_act_transit(StoryActsData.get_act_for_planet(dest_planet_id), current_planet)


func debug_skip_to_boss() -> void:
	if not OS.has_feature("debug"):
		return
	if not is_running_stage or in_boss_phase:
		return
	_clear_obstacles_only()
	_finale_spawned = true
	if bool(current_planet.get("has_boss", false)):
		_begin_boss_encounter()
	elif str(current_planet.get("finale_type", "")) == "iasa_window_slam":
		_start_iasa_window_slam_sequence(Vector3(bird.global_position.x + 11.5, 0.0, 0.0))
	else:
		_spawn_set_piece_finale(bird.global_position.x + 10.0)


func debug_skip_chapter() -> void:
	if not OS.has_feature("debug"):
		return
	is_running_stage = false
	in_boss_phase = false
	boss.visible = false
	_clear_dynamic_objects()
	if str(current_planet.get("finale_type", "")) == "iasa_window_slam":
		_start_iasa_window_slam_sequence(Vector3(bird.global_position.x + 11.5, 0.0, 0.0))
	else:
		cinema.play_orbital_escape(current_planet)


func apply_planet_environment(planet_id: String) -> void:
	current_planet_id = planet_id
	current_planet = PlanetsData.get_planet(planet_id)
	var is_coastal := planet_id in ["earth", "earth_gale"]
	var is_gale := (planet_id == "earth_gale")

	_coastal_world.visible = is_coastal and not is_freeplay
	_space_world.visible = (not is_coastal) and not is_freeplay
	if _freeplay_backdrop:
		_freeplay_backdrop.visible = is_freeplay

	if is_coastal:
		_apply_coastal_palette(is_gale)

	# Update Sky Gradient ShaderMaterial (cached instances — zero runtime .new() churn)
	var env := world_env.environment
	if env and env.sky:
		if planet_id == "proxima_b" and _proxima_sky_mat:
			env.sky.sky_material = _proxima_sky_mat
			_proxima_sky_mat.set_shader_parameter("flare_intensity", 0.0)
		elif planet_id in ["accretion_spiral", "photon_sphere"] and _singularity_sky_mat:
			env.sky.sky_material = _singularity_sky_mat
			_singularity_sky_mat.set_shader_parameter("bh_radius", 0.175 if planet_id == "photon_sphere" else 0.145)
			_singularity_sky_mat.set_shader_parameter("pulse_intensity", 0.35 if planet_id == "photon_sphere" else 0.0)
		elif _coastal_sky_mat:
			env.sky.sky_material = _coastal_sky_mat
	if env and env.sky and env.sky.sky_material == _coastal_sky_mat and _coastal_sky_mat != null:
		var sm := _coastal_sky_mat
		sm.set_shader_parameter("zenith_color", current_planet.get("sky_top", Color(0.14, 0.42, 0.80)))
		sm.set_shader_parameter("mid_sky_color", current_planet.get("sky_mid", Color(0.42, 0.77, 0.90)))
		sm.set_shader_parameter("horizon_color", current_planet.get("sky_horizon", Color(1.0, 0.75, 0.48)))
		var gnd_col: Color = Color(0.04, 0.20, 0.28) if is_gale else (Color(0.11, 0.53, 0.74) if is_coastal else current_planet.get("planet_secondary", Color(0.08, 0.1, 0.16)))
		sm.set_shader_parameter("ground_color", gnd_col)
		sm.set_shader_parameter("sun_color", current_planet.get("sun_color", Color(1.0, 0.96, 0.82)))
		sm.set_shader_parameter("sun_disc_radius", 0.012 if planet_id == "neptune" else (0.022 if planet_id == "uranus" else 0.055))
		var s_strength := 1.0 if bool(current_planet.get("airless", false)) else (0.58 if planet_id == "neptune" else (0.18 if planet_id == "uranus" else 0.0))
		sm.set_shader_parameter("starfield_strength", s_strength)
		sm.set_shader_parameter("cloud_band_color", Color(0.24, 0.48, 0.58) if is_gale else Color(1.0, 0.90, 0.78))
		sm.set_shader_parameter("cloud_band_strength", 0.34 if is_gale else (0.24 if is_coastal else 0.0))
		sm.set_shader_parameter("mist_strength", 0.0)
	if env:
		env.ambient_light_color = current_planet.get("ambient_color", Color(0.62, 0.76, 0.92))
		env.ambient_light_energy = 0.78 if not bool(current_planet.get("airless", false)) else 0.38

	sun_light.light_color = current_planet.get("sun_color", Color(1.0, 0.94, 0.78))
	sun_light.light_energy = float(current_planet.get("sun_energy", 1.9))

	if not is_coastal:
		var is_gas := planet_id in ["jupiter", "saturn", "uranus", "neptune"]
		if _planet_mat:
			_planet_mat.set_shader_parameter("primary_color", current_planet.get("planet_primary", Color.WHITE))
			_planet_mat.set_shader_parameter("secondary_color", current_planet.get("planet_secondary", Color.GRAY))
			_planet_mat.set_shader_parameter("accent_color", current_planet.get("planet_accent", Color.WHITE))
			_planet_mat.set_shader_parameter("atmosphere_tint", current_planet.get("atmo_color", Color.CYAN))
			_planet_mat.set_shader_parameter("banding_strength", 0.82 if is_gas else 0.16)
			_planet_mat.set_shader_parameter("cloud_cover", float(current_planet.get("cloud_density", 0.4)))
			_planet_mat.set_shader_parameter("atmo_rim_strength", float(current_planet.get("atmo_intensity", 1.0)))
		if _atmo_mat:
			_atmo_mat.set_shader_parameter("atmosphere_color", current_planet.get("atmo_color", Color.CYAN))
			_atmo_mat.set_shader_parameter("sunset_color", current_planet.get("sky_horizon", Color(1.0, 0.65, 0.35)))
			_atmo_mat.set_shader_parameter("intensity", float(current_planet.get("atmo_intensity", 1.0)))
		if _ring_mesh:
			var has_rings := bool(current_planet.get("has_rings", false))
			var is_close_surface_rings := planet_id in ["moon", "mars", "venus", "jupiter", "saturn", "uranus", "neptune", "heliopause", "proxima_b", "accretion_spiral", "photon_sphere"]
			_ring_mesh.visible = has_rings and not is_close_surface_rings
			if _ring_mesh.visible:
				var tilt := deg_to_rad(float(current_planet.get("axial_tilt_deg", 26.7)))
				_ring_mesh.rotation = Vector3(0.32, 0.0, tilt * 0.45)
		if _lunar_vista:
			_lunar_vista.visible = (planet_id == "moon")
		if _mars_vista:
			_mars_vista.visible = (planet_id == "mars")
		if _mars_dust_particles:
			_mars_dust_particles.emitting = (planet_id == "mars")
		if _venus_vista:
			_venus_vista.visible = (planet_id == "venus")
		if _venus_haze_particles:
			_venus_haze_particles.emitting = (planet_id == "venus")
		if _jupiter_vista:
			_jupiter_vista.visible = (planet_id == "jupiter")
		if _saturn_vista:
			_saturn_vista.visible = (planet_id == "saturn")
		if _saturn_ice_particles:
			_saturn_ice_particles.emitting = (planet_id == "saturn")
		if _uranus_vista:
			_uranus_vista.visible = (planet_id == "uranus")
		if _neptune_vista:
			_neptune_vista.visible = (planet_id == "neptune")
		if _heliopause_vista:
			_heliopause_vista.visible = (planet_id == "heliopause")
		if _proxima_vista:
			_proxima_vista.visible = (planet_id == "proxima_b")
		if _singularity_vista:
			_singularity_vista.visible = (planet_id in ["accretion_spiral", "photon_sphere"])
		if _pale_blue_dot:
			_pale_blue_dot.visible = false
		if _voyager_skiff:
			_voyager_skiff.visible = (planet_id == "heliopause")
			if planet_id == "heliopause":
				_voyager_skiff.position = Vector3(10.0, 2.8, -11.5)
		if _galilean_moons:
			_galilean_moons.visible = false
		if _planet_mesh and _atmo_mesh:
			var is_close_surface := planet_id in ["moon", "mars", "venus", "jupiter", "saturn", "uranus", "neptune", "heliopause", "proxima_b", "accretion_spiral", "photon_sphere"]
			var p_pos := Vector3(4.0, -71.5, -36.0) if is_close_surface else Vector3(4.0, -68.5, -24.0)
			_planet_mesh.position = p_pos
			_atmo_mesh.position = p_pos
			# Eliminate heavy full-screen alpha atmosphere overdraw during close surface flight
			_atmo_mesh.visible = not is_close_surface
		if _distant_earth:
			_distant_earth.visible = (planet_id == "moon")
		if _lunar_launchpad:
			_lunar_launchpad.visible = (planet_id == "moon")

		var c_density := float(current_planet.get("cloud_density", 0.0))
		var c_col: Color = current_planet.get("cloud_color", Color(1.0, 0.94, 0.86, 0.8))
		var show_space_clouds := (c_density > 0.05) and not (planet_id in ["moon", "mars", "venus", "jupiter", "saturn", "uranus", "neptune", "heliopause", "proxima_b", "accretion_spiral", "photon_sphere"])
		for cn in _space_clouds:
			cn.visible = show_space_clouds
			if show_space_clouds:
				for child in cn.get_children():
					if child is MeshInstance3D and child.material_override is StandardMaterial3D:
						var cm := child.material_override as StandardMaterial3D
						cm.albedo_color = Color(c_col.r, c_col.g, c_col.b, clampf(c_col.a * c_density, 0.0, 0.92))
		var has_wind := not (current_planet.get("wind_shear_layers", []) as Array).is_empty() and not (planet_id in ["jupiter", "uranus", "neptune"])
		for wr in _wind_ribbons:
			wr.visible = has_wind

	_apply_graphics_settings()


func _apply_graphics_settings() -> void:
	if world_env and world_env.environment:
		SettingsManager.apply_to_environment(world_env.environment)
	SettingsManager.apply_to_sun_light(sun_light)
	var mult := SettingsManager.particle_density
	if _rain_particles:
		_rain_particles.amount_ratio = mult
	if _fp_rain_particles:
		_fp_rain_particles.amount_ratio = mult
	if _fp_snow_particles:
		_fp_snow_particles.amount_ratio = mult
	if _fp_leaf_particles:
		_fp_leaf_particles.amount_ratio = mult
	_apply_ribbon_density(_gust_ribbons, mult)
	_apply_ribbon_density(_breeze_ribbons, mult)
	_apply_ribbon_density(_fg_mist_wisps, mult)
	if not _space_world.visible:
		return
	if _mars_dust_particles:
		_mars_dust_particles.amount_ratio = mult
	if _venus_haze_particles:
		_venus_haze_particles.amount_ratio = mult
		_venus_haze_particles.visible = (SettingsManager.current_preset != SettingsManager.Preset.LOW)
	if _saturn_ice_particles:
		_saturn_ice_particles.amount_ratio = mult
		_saturn_ice_particles.visible = (SettingsManager.current_preset != SettingsManager.Preset.LOW)
	if not _jupiter_jet_ribbons.is_empty():
		var keep_jup := maxi(2, int(round(float(_jupiter_jet_ribbons.size()) * mult)))
		for i in range(_jupiter_jet_ribbons.size()):
			var jnode: MeshInstance3D = _jupiter_jet_ribbons[i].get("node")
			if is_instance_valid(jnode):
				jnode.visible = (i < keep_jup)
	_apply_ribbon_density(_mars_dust_ribbons, mult)
	_apply_ribbon_density(_neptune_supersonic_ribbons, mult)
	if not _uranus_crosswind_ribbons.is_empty():
		var keep_ura := maxi(2, int(round(float(_uranus_crosswind_ribbons.size()) * mult)))
		for i in range(_uranus_crosswind_ribbons.size()):
			var unode: MeshInstance3D = _uranus_crosswind_ribbons[i].get("node")
			if is_instance_valid(unode):
				unode.visible = (i < keep_ura)
	var has_wind := not (current_planet.get("wind_shear_layers", []) as Array).is_empty() and not (current_planet_id in ["jupiter", "uranus", "neptune"])
	if has_wind:
		_apply_ribbon_density(_wind_ribbons, mult)
	if bird:
		for child in bird.find_children("*", "GPUParticles3D", true, false):
			if child is GPUParticles3D:
				(child as GPUParticles3D).amount_ratio = mult


func _apply_ribbon_density(ribbons: Array[MeshInstance3D], mult: float) -> void:
	if ribbons.is_empty():
		return
	var keep := maxi(1, int(round(float(ribbons.size()) * mult)))
	for i in range(ribbons.size()):
		if is_instance_valid(ribbons[i]):
			ribbons[i].visible = (i < keep)


func _unhandled_input(event: InputEvent) -> void:
	if cinema.mode != CinemaDirector.Mode.GAMEPLAY and cinema.mode != CinemaDirector.Mode.TITLE_ORBIT:
		if event is InputEventScreenTouch:
			cinema.set_skip_held(event.pressed)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			cinema.set_skip_held(event.pressed)
		elif event.is_action("skip_cutscene"):
			cinema.set_skip_held(event.is_pressed())
		return

	if not is_running_stage or not bird.is_gameplay_active:
		return

	if event is InputEventScreenTouch and event.pressed:
		_handle_pointer_tap(event.position.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_pointer_tap(event.position.x)
	elif event.is_action_pressed("flap") or event.is_action_pressed("rcs_forward"):
		bird.trigger_flap_or_rcs_up()
	elif event.is_action_pressed("rcs_brake"):
		bird.trigger_rcs_counter_thrust()


func _handle_pointer_tap(screen_x: float) -> void:
	var vp_w := get_viewport().get_visible_rect().size.x
	if bool(current_planet.get("airless", false)) and screen_x < vp_w * 0.42:
		bird.trigger_rcs_counter_thrust()
	else:
		bird.trigger_flap_or_rcs_up()


func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(_hitstop_timer - delta, 0.0)
		return
	_anim_time += delta
	# Rotate all minimalist white wind turbine blades cleanly
	var spin_spd := 4.2 if current_planet_id == "earth_gale" else 2.1
	for rotor in _turbine_rotors:
		if is_instance_valid(rotor):
			rotor.rotation.z -= delta * spin_spd

	# Rotate lighthouse volumetric light beams
	for beam in _lighthouse_beams:
		if is_instance_valid(beam):
			beam.rotation.y += delta * 1.15

	# Pulse blinking red aviation beacons on Ch. 2 aerospace towers
	if not _blinking_beacons.is_empty():
		var blink := 0.5 + 0.5 * sin(_anim_time * 7.5)
		var b_col := Color(1.0, 0.22, 0.22) if blink > 0.45 else Color(0.35, 0.08, 0.10)
		for bmat in _blinking_beacons:
			if is_instance_valid(bmat):
				bmat.albedo_color = b_col

	var vis_x := bird.get_visual_position().x
	if _coastal_world.visible:
		_coastal_world.global_position.x = vis_x
		_update_coastal_parallax(delta)
	if _freeplay_backdrop and _freeplay_backdrop.visible:
		_freeplay_backdrop.global_position.x = vis_x
		_update_freeplay_parallax(delta)
	if _space_world.visible:
		_space_world.global_position.x = vis_x
		if _planet_mesh:
			var hide_sphere := (is_running_stage and current_planet_id in ["moon", "mars", "venus", "jupiter", "saturn", "uranus", "neptune", "heliopause", "proxima_b", "accretion_spiral", "photon_sphere"]) or (_pale_blue_dot != null and _pale_blue_dot.visible)
			_planet_mesh.visible = not hide_sphere
		_update_space_parallax(delta)

	if not is_running_stage:
		_set_ghost_arc_visible(false)
		AudioDirector.set_airspeed(0.0, true)
		if cinema.is_suiting_up_beat():
			if _rain_particles:
				_rain_particles.emitting = false
			var env := world_env.environment
			if env and env.sky and env.sky.sky_material is ShaderMaterial:
				var sm := env.sky.sky_material as ShaderMaterial
				var cur_h: Color = sm.get_shader_parameter("horizon_color")
				sm.set_shader_parameter("horizon_color", cur_h.lerp(Color(0.28, 0.56, 0.68), clampf(delta * 0.85, 0.0, 1.0)))
				if cinema.is_starry_visor_beat():
					var cur_z: Color = sm.get_shader_parameter("zenith_color")
					var cur_s: float = float(sm.get_shader_parameter("starfield_strength"))
					sm.set_shader_parameter("zenith_color", cur_z.lerp(Color(0.03, 0.06, 0.18), clampf(delta * 1.4, 0.0, 1.0)))
					sm.set_shader_parameter("starfield_strength", lerpf(cur_s, 0.88, clampf(delta * 1.4, 0.0, 1.0)))
		return

	AudioDirector.set_airspeed(bird.velocity.length(), bool(current_planet.get("airless", false)))
	_update_ghost_trajectory_arc()
	bird.in_vortex_zone = in_boss_phase and (str(current_planet.get("boss_id", "")) in ["dust_devil_colossus", "great_red_spot", "great_dark_spot", "rogue_magnetar_probe", "singularity_core"])

	# Act IV Ch. 9: Heliopause cosmic-ray bow-shock pulses & gliding IASA-Voyager escort
	if current_planet_id == "heliopause" and not in_boss_phase:
		if _voyager_skiff and _voyager_skiff.visible:
			_voyager_skiff.position = Vector3(10.0 + sin(_anim_time * 0.45) * 1.4, 2.7 + sin(_anim_time * 0.9) * 0.42, -11.5)
		_bow_shock_timer -= delta
		if _bow_shock_timer <= 0.0:
			_bow_shock_timer = _rng.randf_range(9.5, 12.5)
			critical_crosswind_changed.emit(true, 0.85)
			if bird.gyro_timer <= 0.0:
				bird.velocity.x = maxf(bird.velocity.x - 1.8, 3.2)
				bird.velocity.y += _rng.randf_range(-1.4, 1.4)
			cinema.trigger_shake(0.18)
			AudioDirector.play_wind_gust_roar(0.72)
		elif _bow_shock_timer > 1.8:
			critical_crosswind_changed.emit(false, 0.0)

	# Act IV Ch. 10: Proxima Centauri b Stellar Flare Radiation Surges
	if current_planet_id == "proxima_b":
		if _flare_active_timer > 0.0:
			_flare_active_timer -= delta
			if _proxima_sky_mat:
				_proxima_sky_mat.set_shader_parameter("flare_intensity", clampf(0.72 + 0.28 * sin(_anim_time * 12.0), 0.0, 1.0))
			if bird.shield_timer <= 0.0 and not _is_bird_sheltered_in_arch():
				bird.heat_level = minf(bird.heat_level + delta * 0.16, 1.0)
			if _flare_active_timer <= 0.0:
				critical_crosswind_changed.emit(false, 0.0)
				if _proxima_sky_mat:
					_proxima_sky_mat.set_shader_parameter("flare_intensity", 0.0)
		elif _flare_telegraph_timer > 0.0:
			_flare_telegraph_timer -= delta
			if _proxima_sky_mat:
				_proxima_sky_mat.set_shader_parameter("flare_intensity", clampf((1.6 - _flare_telegraph_timer) / 1.6, 0.0, 1.0) * 0.45)
			critical_crosswind_changed.emit(true, 0.55)
			if _flare_telegraph_timer <= 0.0:
				_flare_active_timer = 2.8
				cinema.trigger_shake(0.14)
				AudioDirector.play_wind_gust_roar(0.65)
		else:
			_flare_timer -= delta
			if _flare_timer <= 0.0:
				_flare_timer = _rng.randf_range(10.5, 14.0)
				_flare_telegraph_timer = 1.6

	var t_mode := str(current_planet.get("thermal_mode", "none"))
	if in_boss_phase:
		boss.step_boss(delta, bird, camera)
		if t_mode != "none":
			_boss_aerogel_timer -= delta
			if _boss_aerogel_timer <= 0.0:
				_boss_aerogel_timer = 10.5 if current_planet_id == "neptune" else 12.5
				var p_kind := "aerogel_shield"
				if current_planet_id == "neptune":
					if bird.heat_level > 0.55 or not _boss_gyro_toggle:
						p_kind = "aerogel_shield"
					else:
						p_kind = "gyro_stabilizer"
					_boss_gyro_toggle = not _boss_gyro_toggle
				_spawn_powerup(bird.global_position.x + 13.5, p_kind)
			_update_powerups(delta)
		if not GameState.is_act_one(current_planet_id):
			_emit_visor_overlay()
		return

	if not GameState.is_act_one(current_planet_id):
		_emit_visor_overlay()

	var dist := maxf(bird.global_position.x - _stage_start_x, 0.0)
	if is_freeplay:
		if bird.is_supersonic():
			cinema.trigger_shake(0.055)
		_fp_weather_timer -= delta
		if _fp_weather_timer <= 0.0 or _fp_weather_obs_count >= _fp_weather_obs_target:
			var next_w := (_fp_weather_idx + _rng.randi_range(1, FREEPLAY_WEATHERS.size() - 1)) % FREEPLAY_WEATHERS.size()
			_transition_freeplay_weather(next_w, false, true)
		var dist_m := int(round(dist * 4.5))
		var new_biome := int(floor(dist / 115.0)) % FREEPLAY_BIOMES.size()
		if new_biome != _freeplay_biome_idx:
			_freeplay_biome_idx = new_biome
			_freeplay_biomes_visited[new_biome] = true
		freeplay_biome_changed.emit(_freeplay_biome_idx, str(FREEPLAY_BIOMES[_freeplay_biome_idx]["name"]), dist_m)
		_blend_freeplay_sky(delta)
		var dist_pts := int(floor(dist / 8.0))
		if dist_pts > _freeplay_last_dist_score:
			score += (dist_pts - _freeplay_last_dist_score)
			_freeplay_last_dist_score = dist_pts
			score_changed.emit(score)
		var fp_spawn_ahead := 44.0 if bird.is_supersonic() else 32.0
		while _next_obstacle_x < bird.global_position.x + fp_spawn_ahead:
			_spawn_freeplay_obstacle(_next_obstacle_x, _freeplay_biome_idx)
			_fp_obstacles_since_suit += 1
			_fp_weather_obs_count += 1
			_next_obstacle_x += 12.0
		if _next_powerup_x < bird.global_position.x + 26.0:
			var spawn_suit := false
			if not bird.is_supersonic() and _fp_obstacles_since_suit >= _fp_suit_min_obstacles:
				if _rng.randf() < 0.18:
					spawn_suit = true
				else:
					_fp_suit_min_obstacles += _rng.randi_range(4, 7)
			if spawn_suit:
				_spawn_powerup(_next_powerup_x, "iasa_full_suit")
				_fp_obstacles_since_suit = 0
				_fp_suit_min_obstacles = _rng.randi_range(28, 35)
				_next_powerup_x += _rng.randf_range(38.0, 52.0)
			else:
				var fp_kinds := ["gyro_stabilizer", "ion_boost", "nanobot_patch"]
				var pick_kind: String = fp_kinds[_rng.randi_range(0, fp_kinds.size() - 1)]
				_spawn_powerup(_next_powerup_x, pick_kind)
				_next_powerup_x += _rng.randf_range(30.0, 44.0)
		var cur_w: Dictionary = FREEPLAY_WEATHERS[_fp_weather_idx % FREEPLAY_WEATHERS.size()]
		var w_gust_rate := float(cur_w.get("gust_rate", 0.0))
		var w_gust_scale := float(cur_w.get("gust_scale", 0.72))
		var allow_gust := (w_gust_rate >= 0.9) or (w_gust_rate > 0.1 and bool(FREEPLAY_BIOMES[_freeplay_biome_idx].get("gusty", false)))
		if allow_gust and _next_gust_x < bird.global_position.x + 30.0:
			_spawn_gust_zone(_next_gust_x, _rng.randf_range(0.75, 1.05) * w_gust_scale)
			_next_gust_x += _rng.randf_range(30.0, 48.0)
		elif _next_gust_x < bird.global_position.x + 12.0:
			_next_gust_x = bird.global_position.x + 24.0
		_update_obstacles(delta)
		_update_powerups(delta)
		_update_gust_zones(delta)
		return

	var target_dist := float(current_planet.get("stage_distance", 165.0))
	var progress := clampf(dist / target_dist, 0.0, 1.0)
	stage_progress_changed.emit(progress, false, "", 0, 0.0)

	var spawn_ahead := 44.0 if current_planet_id == "moon" else 30.0
	if dist < target_dist - 16.0:
		while _next_obstacle_x < bird.global_position.x + spawn_ahead:
			_spawn_obstacle_pair(_next_obstacle_x)
			_next_obstacle_x += float(current_planet.get("obstacle_spacing", 12.2))
		# Spawn physical gust corridors on windy worlds
		if current_planet_id in ["earth_gale", "mars", "venus", "jupiter", "uranus", "neptune"]:
			if _next_gust_x < bird.global_position.x + 28.0:
				var gs := 1.15 if current_planet_id in ["earth_gale", "jupiter", "neptune"] else 0.85
				_spawn_gust_zone(_next_gust_x, gs)
				_next_gust_x += _rng.randf_range(32.0, 48.0)
		# Act I has zero equipment / power-ups; Act II+ spawns physics power-ups
		if not GameState.is_act_one(current_planet_id):
			if _next_powerup_x < bird.global_position.x + 26.0:
				_spawn_powerup(_next_powerup_x)
				_next_powerup_x += _rng.randf_range(26.0, 38.0)
			if t_mode != "none" and _next_aerogel_x < bird.global_position.x + 26.0:
				_spawn_powerup(_next_aerogel_x, "aerogel_shield")
				_next_aerogel_x += 62.0 if current_planet_id in ["uranus", "neptune"] else 72.0
			if current_planet_id in ["uranus", "neptune"] and _next_gyro_x < bird.global_position.x + 26.0:
				_spawn_powerup(_next_gyro_x, "gyro_stabilizer")
				_next_gyro_x += 64.0

	_update_obstacles(delta)
	_update_powerups(delta)
	_update_gust_zones(delta)

	if dist >= target_dist - 14.0 and not _finale_spawned:
		_finale_spawned = true
		if bool(current_planet.get("has_boss", false)):
			_begin_boss_encounter()
		elif str(current_planet.get("finale_type", "")) == "iasa_window_slam":
			_start_iasa_window_slam_sequence(Vector3(bird.global_position.x + 11.5, 0.0, 0.0))
		elif str(current_planet.get("finale_type", "")) == "ice_giant_orbital_skim":
			_start_ice_giant_orbital_skim()
		else:
			_spawn_set_piece_finale(bird.global_position.x + 15.0)

	if not _finale_rings.is_empty():
		_update_finale_rings(delta)


func _begin_boss_encounter() -> void:
	in_boss_phase = true
	is_running_stage = false
	GameState.checkpoint_at_boss = true
	_clear_obstacles_only()
	boss.visible = true
	boss.scale = Vector3.ONE
	boss.global_position = Vector3(bird.global_position.x + 14.8, 0.4, 0.0)
	boss.configure(
		str(current_planet.get("boss_id", "dust_devil_colossus")),
		str(current_planet.get("boss_name", "Storm Boss"))
	)
	cinema.play_boss_intro(boss.boss_name, boss.global_position)


func _on_cutscene_finished(kind: String) -> void:
	match kind:
		"story_prologue", "freeplay_intro":
			sun_light.transform = _default_sun_transform
			sun_light.light_energy = float(current_planet.get("sun_energy", 1.9))
			var env := world_env.environment
			if env and env.sky and env.sky.sky_material is ShaderMaterial:
				(env.sky.sky_material as ShaderMaterial).set_shader_parameter("sun_direction", Vector3(0.42, 0.34, -0.84))
			if is_freeplay:
				_apply_freeplay_palette_immediate(0)
				if _freeplay_backdrop:
					_freeplay_backdrop.visible = true
			else:
				apply_planet_environment("earth")
				if _coastal_world:
					_coastal_world.visible = true
			cinema.enter_gameplay_lock(true)
			is_running_stage = true
		"prologue", "stage_intro", "lunar_retro_descent", "reentry_burn":
			cinema.enter_gameplay_lock()
			is_running_stage = true
		"boss_intro":
			cinema.enter_gameplay_lock()
			is_running_stage = true
			boss.start_encounter()
		"boss_defeat":
			boss.visible = false
			cinema.play_orbital_escape(current_planet)
		"iasa_climax", "iasa_window_slam", "iasa_suiting_up":
			GameState.mark_planet_completed("earth_gale", score)
			GameState.unlock_act_two()
			stage_cleared.emit("earth_gale", score, false)
		"orbital_escape":
			GameState.mark_planet_completed(current_planet_id, score)
			if current_planet_id == "neptune":
				GameState.unlock_act_four_preview()
				launch_inter_act_transition("heliopause")
				return
			if current_planet_id == "photon_sphere":
				GameState.mark_campaign_completed()
				launch_grand_finale_epilogue()
				return
			var cur_act := int(current_planet.get("act", 1))
			var next_id := PlanetsData.get_next_planet_id(current_planet_id)
			if next_id != "" and GameState.is_planet_unlocked(next_id):
				var next_p := PlanetsData.get_planet(next_id)
				var next_act := int(next_p.get("act", 1))
				if GameState.is_act_one(next_id):
					launch_planet(next_id, GameState.LaunchMode.PLAY_CHAPTER)
				elif next_act > cur_act:
					launch_inter_act_transition(next_id)
				else:
					apply_planet_environment(next_id)
					bird.configure_for_planet(next_p, GameState.get_suit_tier_for_planet(next_id))
					AudioDirector.set_planet_soundscape(next_id)
					cinema.play_interplanetary_transit(next_p)
			else:
				stage_cleared.emit(current_planet_id, score, false)
		"ice_giant_skim":
			if _planet_mesh:
				_planet_mesh.scale = Vector3.ONE
			if _atmo_mesh:
				_atmo_mesh.scale = Vector3.ONE
			launch_planet("neptune", GameState.LaunchMode.CINEMA_REENTRY)
		"act_three_finale":
			if _voyager_skiff:
				_voyager_skiff.visible = false
			if _planet_mesh:
				_planet_mesh.scale = Vector3.ONE
			if _atmo_mesh:
				_atmo_mesh.scale = Vector3.ONE
			stage_cleared.emit("neptune", score, false)
		"grand_finale":
			if _pale_blue_dot:
				_pale_blue_dot.visible = false
			if _planet_mesh:
				_planet_mesh.scale = Vector3.ONE
			if _atmo_mesh:
				_atmo_mesh.scale = Vector3.ONE
			stage_cleared.emit("photon_sphere", score, false)
		"inter_act_transit":
			if _planet_mesh:
				_planet_mesh.scale = Vector3.ONE
			if _atmo_mesh:
				_atmo_mesh.scale = Vector3.ONE
			if _galilean_moons:
				_galilean_moons.visible = false
			launch_planet(current_planet_id, GameState.LaunchMode.CINEMA_REENTRY)
		"interplanetary_transit":
			launch_planet(current_planet_id, GameState.LaunchMode.CINEMA_REENTRY)


func _on_boss_phase_changed(phase: int, progress: float) -> void:
	if phase > 1:
		_trigger_hitstop(0.04)
		cinema.add_trauma(0.45)
	stage_progress_changed.emit(1.0, true, boss.boss_name, phase, progress)


func _trigger_hitstop(dur: float) -> void:
	_hitstop_timer = maxf(_hitstop_timer, dur)


func _on_boss_ring_resonated(phase: int, done: int, total: int) -> void:
	score += 50
	score_changed.emit(score)
	cinema.trigger_shake(0.12)
	stage_progress_changed.emit(1.0, true, boss.boss_name, phase, float(done) / float(total))


func _on_boss_calmed() -> void:
	in_boss_phase = false
	is_running_stage = false
	score += 250
	score_changed.emit(score)
	cinema.play_boss_defeat(boss.boss_name, boss.global_position)


func _on_bird_defeated() -> void:
	is_running_stage = false
	bird.set_external_gust(Vector2.ZERO, 0.0)
	critical_crosswind_changed.emit(false, 0.0)
	cinema.trigger_shake(0.24)
	if is_freeplay:
		var is_new := GameState.record_high_score("freeplay_earth", score)
		var hi := GameState.get_high_score("freeplay_earth")
		var dist_m := int(round(maxf(bird.global_position.x - _stage_start_x, 0.0) * 4.5))
		freeplay_failed.emit(score, hi, is_new, dist_m, _freeplay_biomes_visited.size())
	else:
		GameState.record_high_score(current_planet_id, score)
		stage_failed.emit(current_planet_id, GameState.checkpoint_at_boss)


func _spawn_obstacle_pair(x_pos: float) -> void:
	var gap_h := float(current_planet.get("gap_height", 4.5))
	var gap_y := _rng.randf_range(-1.8, 2.4)
	var half_gap := gap_h * 0.5

	if current_planet_id in ["earth", "earth_gale"]:
		_spawn_earth_coastal_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "moon":
		_spawn_lunar_spire_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "mars":
		_spawn_mars_canyon_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "venus":
		_spawn_venus_sulfuric_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "jupiter":
		_spawn_jupiter_storm_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "saturn":
		_spawn_saturn_ice_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "uranus":
		_spawn_uranus_ice_obstacle(x_pos, gap_y, half_gap)
		return
	if current_planet_id == "neptune":
		_spawn_neptune_ice_obstacle(x_pos, gap_y, half_gap)
		return

	var pillar_h := 11.0
	var top_y := gap_y + half_gap + pillar_h * 0.5
	var bot_y := gap_y - half_gap - pillar_h * 0.5
	var col_primary: Color = current_planet.get("planet_primary", Color(0.5, 0.5, 0.6))
	var col_accent: Color = current_planet.get("planet_accent", Color(0.95, 0.85, 0.7))

	var top_mesh := _make_space_pillar(pillar_h, col_primary, col_accent)
	top_mesh.position = Vector3(x_pos, top_y, 0.0)
	add_child(top_mesh)

	var bot_mesh := _make_space_pillar(pillar_h, col_primary, col_accent)
	bot_mesh.position = Vector3(x_pos, bot_y, 0.0)
	add_child(bot_mesh)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_mesh,
		"bot": bot_mesh,
		"guide": null,
		"scored": false,
	})


func _spawn_earth_coastal_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	## Architectural Act I obstacles:
	## - Ch. 1: Rugged layered basalt sea-stacks with grass/foam ledges & hanging sea-arch cliffs.
	## - Ch. 2: Sleek aerospace weather towers & radar pylons with blinking red aviation beacons.
	var sea_y := -6.2
	var bot_top_y := gap_y - half_gap
	var bot_h := maxf(bot_top_y - sea_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var is_gale := (current_planet_id == "earth_gale")
	var bot_root := _make_aerospace_weather_tower(bot_h) if is_gale else _make_basalt_sea_stack(bot_h)
	bot_root.position = Vector3(x_pos, sea_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_aerospace_radar_pylon(top_h) if is_gale else _make_basalt_overhang(top_h)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_basalt_sea_stack(height: float) -> Node3D:
	## Ch. 1: Rugged layered basalt sea-stack topped with emerald grass turf & ocean foam collar.
	var root := Node3D.new()
	var mat_dark := _make_flat_toon_mat(Color(0.32, 0.34, 0.42), 0.30)
	var mat_warm := _make_flat_toon_mat(Color(0.76, 0.54, 0.38), 0.35)
	var mat_sand := _make_flat_toon_mat(Color(0.88, 0.70, 0.50), 0.40)
	var mat_grass := _make_flat_toon_mat(Color(0.24, 0.74, 0.46), 0.48)

	# 3 stepped hexagonal/heptagonal basalt strata
	var strata_mats := [mat_dark, mat_warm, mat_sand]
	var strata_fracs := [0.42, 0.34, 0.24]
	var strata_r := [[1.28, 1.48], [1.04, 1.24], [0.84, 1.02]]
	var cur_y := -height * 0.5
	for i in range(3):
		var sh := height * float(strata_fracs[i])
		var seg := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(strata_r[i][0])
		cyl.bottom_radius = float(strata_r[i][1])
		cyl.height = sh + 0.06
		cyl.radial_segments = 6 + (i % 2)
		seg.mesh = cyl
		seg.position = Vector3(0.0, cur_y + sh * 0.5, 0.0)
		seg.rotation.y = float(i) * 0.42
		seg.material_override = strata_mats[i]
		root.add_child(seg)
		cur_y += sh

	# Overhanging emerald grass ledge + tiny geometric boulder/grass tufts
	var turf := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.94
	tcyl.bottom_radius = 0.88
	tcyl.height = 0.32
	tcyl.radial_segments = 7
	turf.mesh = tcyl
	turf.position = Vector3(0.0, height * 0.5 - 0.14, 0.0)
	turf.material_override = mat_grass
	root.add_child(turf)

	for tx in [-0.36, 0.28]:
		var tuft := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.26, 0.22, 0.24)
		tuft.mesh = tbox
		tuft.position = Vector3(tx, height * 0.5 + 0.06, 0.12)
		tuft.rotation = Vector3(0.0, 0.3, 0.25 if tx < 0.0 else -0.22)
		tuft.material_override = mat_grass
		root.add_child(tuft)

	# Layered white ocean-foam collar & outer ripple ring at waterline
	var foam := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 1.54
	fc.bottom_radius = 1.62
	fc.height = 0.14
	fc.radial_segments = 12
	foam.mesh = fc
	foam.position = Vector3(0.0, -height * 0.5 + 0.07, 0.0)
	foam.material_override = _make_unshaded_mat(Color(0.96, 0.99, 1.0, 0.92))
	root.add_child(foam)
	return root


func _make_basalt_overhang(height: float) -> Node3D:
	## Ch. 1: Sculpted upper basalt sea-arch overhang descending from skyward cliff ledge.
	var root := Node3D.new()
	var mat_dark := _make_flat_toon_mat(Color(0.30, 0.32, 0.40), 0.30)
	var mat_warm := _make_flat_toon_mat(Color(0.74, 0.52, 0.36), 0.35)
	var mat_moss := _make_flat_toon_mat(Color(0.24, 0.70, 0.44), 0.45)

	var upper := MeshInstance3D.new()
	var uc := CylinderMesh.new()
	uc.top_radius = 1.38
	uc.bottom_radius = 1.02
	uc.height = height * 0.65
	uc.radial_segments = 6
	upper.mesh = uc
	upper.position = Vector3(0.0, height * 0.175, 0.0)
	upper.material_override = mat_warm
	root.add_child(upper)

	var lower := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = 1.02
	lc.bottom_radius = 0.78
	lc.height = height * 0.38
	lc.radial_segments = 7
	lower.mesh = lc
	lower.position = Vector3(0.0, -height * 0.31, 0.0)
	lower.rotation.y = 0.45
	lower.material_override = mat_dark
	root.add_child(lower)

	var lip := MeshInstance3D.new()
	var lip_c := CylinderMesh.new()
	lip_c.top_radius = 0.84
	lip_c.bottom_radius = 0.74
	lip_c.height = 0.22
	lip_c.radial_segments = 7
	lip.mesh = lip_c
	lip.position = Vector3(0.0, -height * 0.5 + 0.12, 0.0)
	lip.material_override = mat_moss
	root.add_child(lip)
	return root


func _make_aerospace_weather_tower(height: float) -> Node3D:
	## Ch. 2: Sleek grounded aerospace weather tower with radar dish & blinking red beacon.
	var root := Node3D.new()
	var mat_white := _make_flat_toon_mat(Color(0.94, 0.97, 1.0), 0.45)
	var mat_navy := _make_flat_toon_mat(Color(0.14, 0.24, 0.44), 0.40)
	var mat_cyan := _make_unshaded_mat(Color(0.32, 0.90, 1.0))

	# Offshore concrete caisson base + sea-foam collar
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 1.08
	bc.bottom_radius = 1.24
	bc.height = 0.75
	bc.radial_segments = 8
	base.mesh = bc
	base.position = Vector3(0.0, -height * 0.5 + 0.37, 0.0)
	base.material_override = mat_navy
	root.add_child(base)

	var foam := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 1.32
	fc.bottom_radius = 1.38
	fc.height = 0.14
	fc.radial_segments = 12
	foam.mesh = fc
	foam.position = Vector3(0.0, -height * 0.5 + 0.07, 0.0)
	foam.material_override = _make_unshaded_mat(Color(0.55, 0.88, 0.94, 0.88))
	root.add_child(foam)

	# Tapered matte-white aerospace tower shaft
	var shaft_h := maxf(height - 0.85, 0.8)
	var shaft := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.42
	sc.bottom_radius = 0.72
	sc.height = shaft_h
	sc.radial_segments = 8
	shaft.mesh = sc
	shaft.position = Vector3(0.0, -height * 0.5 + 0.7 + shaft_h * 0.5, 0.0)
	shaft.material_override = mat_white
	root.add_child(shaft)

	# Cyan sensor telemetry collar near top
	var collar := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.56
	cc.bottom_radius = 0.56
	cc.height = 0.22
	cc.radial_segments = 8
	collar.mesh = cc
	collar.position = Vector3(0.0, height * 0.5 - 0.55, 0.0)
	collar.material_override = mat_navy
	root.add_child(collar)

	var strip := MeshInstance3D.new()
	var stc := CylinderMesh.new()
	stc.top_radius = 0.58
	stc.bottom_radius = 0.58
	stc.height = 0.08
	stc.radial_segments = 8
	strip.mesh = stc
	strip.position = Vector3(0.0, height * 0.5 - 0.55, 0.0)
	strip.material_override = mat_cyan
	root.add_child(strip)

	# Angled flat-vector radar dish + blinking red aviation beacon
	var dish := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = 0.48
	dc.bottom_radius = 0.08
	dc.height = 0.24
	dc.radial_segments = 10
	dish.mesh = dc
	dish.position = Vector3(-0.32, height * 0.5 - 0.24, 0.16)
	dish.rotation = Vector3(0.3, 0.0, 0.85)
	dish.material_override = mat_white
	root.add_child(dish)

	var beacon := MeshInstance3D.new()
	var bsph := SphereMesh.new()
	bsph.radius = 0.18
	bsph.height = 0.36
	beacon.mesh = bsph
	beacon.position = Vector3(0.0, height * 0.5 - 0.08, 0.0)
	var bmat := _make_unshaded_mat(Color(1.0, 0.24, 0.24))
	beacon.material_override = bmat
	_blinking_beacons.append(bmat)
	root.add_child(beacon)
	return root


func _make_aerospace_radar_pylon(height: float) -> Node3D:
	## Ch. 2: Sleek upper aerospace radar pylon with cyan sensor ring & blinking red beacon.
	var root := Node3D.new()
	var mat_white := _make_flat_toon_mat(Color(0.92, 0.96, 1.0), 0.45)
	var mat_navy := _make_flat_toon_mat(Color(0.14, 0.24, 0.44), 0.40)
	var mat_cyan := _make_unshaded_mat(Color(0.32, 0.90, 1.0))

	var body := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.78
	bc.bottom_radius = 0.36
	bc.height = height
	bc.radial_segments = 8
	body.mesh = bc
	body.material_override = mat_navy
	root.add_child(body)

	var sleeve := MeshInstance3D.new()
	var slc := CylinderMesh.new()
	slc.top_radius = 0.64
	slc.bottom_radius = 0.46
	slc.height = height * 0.48
	slc.radial_segments = 8
	sleeve.mesh = slc
	sleeve.position = Vector3(0.0, -height * 0.12, 0.0)
	sleeve.material_override = mat_white
	root.add_child(sleeve)

	var ring := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.52
	rc.bottom_radius = 0.52
	rc.height = 0.10
	rc.radial_segments = 8
	ring.mesh = rc
	ring.position = Vector3(0.0, -height * 0.5 + 0.42, 0.0)
	ring.material_override = mat_cyan
	root.add_child(ring)

	var beacon := MeshInstance3D.new()
	var bsph := SphereMesh.new()
	bsph.radius = 0.18
	bsph.height = 0.36
	beacon.mesh = bsph
	beacon.position = Vector3(0.0, -height * 0.5 + 0.10, 0.0)
	var bmat := _make_unshaded_mat(Color(1.0, 0.24, 0.24))
	beacon.material_override = bmat
	_blinking_beacons.append(bmat)
	root.add_child(beacon)
	return root


func _make_wind_turbine_rotor(blade_len: float, mat: Material) -> Node3D:
	var hub := Node3D.new()
	var nose := MeshInstance3D.new()
	var ns := SphereMesh.new()
	ns.radius = 0.14 * (blade_len / 1.45)
	ns.height = ns.radius * 2.0
	nose.mesh = ns
	nose.material_override = mat
	hub.add_child(nose)

	for i in range(3):
		var blade_pivot := Node3D.new()
		blade_pivot.rotation.z = float(i) * (TAU / 3.0)
		hub.add_child(blade_pivot)

		var blade := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.14 * (blade_len / 1.45), blade_len, 0.04)
		blade.mesh = box
		blade.position = Vector3(0.0, blade_len * 0.5, 0.0)
		blade.material_override = mat
		blade_pivot.add_child(blade)

	_turbine_rotors.append(hub)
	return hub


func _make_space_pillar(height: float, primary: Color, accent: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.78
	cyl.bottom_radius = 0.92
	cyl.height = height
	cyl.radial_segments = 10
	mi.mesh = cyl
	var mat := _make_flat_toon_mat(primary.darkened(0.15), 0.4)
	mat.emission = accent * 0.18
	mi.material_override = mat
	return mi


func _spawn_lunar_spire_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root := _make_lunar_basalt_spire(bot_h, false)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_lunar_basalt_spire(top_h, true)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _init_act2_obstacle_cache() -> void:
	# Shared materials for Act II obstacles (zero per-obstacle material allocations)
	_act2_mat_cache["moon_basalt"] = _make_flat_toon_mat(Color(0.24, 0.26, 0.34), 0.55)
	_act2_mat_cache["moon_silver"] = _make_flat_toon_mat(Color(0.72, 0.76, 0.84), 0.65)
	_act2_mat_cache["moon_rim"] = _make_unshaded_mat(Color(0.92, 0.95, 1.0))

	_act2_mat_cache["mars_rust"] = _make_flat_toon_mat(Color(0.68, 0.27, 0.18), 0.35)
	_act2_mat_cache["mars_sienna"] = _make_flat_toon_mat(Color(0.84, 0.42, 0.25), 0.42)
	_act2_mat_cache["mars_ochre"] = _make_flat_toon_mat(Color(0.95, 0.68, 0.42), 0.48)

	_act2_mat_cache["venus_obsidian"] = _make_flat_toon_mat(Color(0.32, 0.16, 0.10), 0.35)
	_act2_mat_cache["venus_amber"] = _make_flat_toon_mat(Color(0.94, 0.62, 0.18), 0.55)
	_act2_mat_cache["venus_glow"] = _make_unshaded_mat(Color(1.0, 0.86, 0.42))

	# Shared Act III materials (Jupiter banded storm anvils & Saturn ice-ring fragments)
	_act2_mat_cache["jup_ochre"] = _make_flat_toon_mat(Color(0.74, 0.44, 0.24), 0.35)
	_act2_mat_cache["jup_cream"] = _make_flat_toon_mat(Color(0.96, 0.86, 0.70), 0.45)
	_act2_mat_cache["jup_rust"] = _make_flat_toon_mat(Color(0.56, 0.24, 0.16), 0.30)
	_act2_mat_cache["jup_amber_glow"] = _make_unshaded_mat(Color(1.0, 0.82, 0.46))

	_act2_mat_cache["sat_ice_light"] = _make_flat_toon_mat(Color(0.86, 0.94, 1.0), 0.60)
	_act2_mat_cache["sat_ice_cyan"] = _make_flat_toon_mat(Color(0.62, 0.84, 0.96), 0.52)
	_act2_mat_cache["sat_ice_champagne"] = _make_flat_toon_mat(Color(0.92, 0.85, 0.68), 0.45)
	_act2_mat_cache["sat_ice_rim"] = _make_unshaded_mat(Color(0.88, 0.98, 1.0))

	# Shared Act III Ch. 8 Uranus & Neptune Ice Giant materials
	_act2_mat_cache["ura_cyan"] = _make_flat_toon_mat(Color(0.38, 0.82, 0.90), 0.55)
	_act2_mat_cache["ura_pale"] = _make_flat_toon_mat(Color(0.76, 0.96, 1.0), 0.60)
	_act2_mat_cache["ura_deep"] = _make_flat_toon_mat(Color(0.18, 0.48, 0.62), 0.40)
	_act2_mat_cache["ura_ring_glow"] = _make_unshaded_mat(Color(0.78, 0.98, 1.0))

	_act2_mat_cache["nep_cobalt"] = _make_flat_toon_mat(Color(0.14, 0.34, 0.84), 0.55)
	_act2_mat_cache["nep_indigo"] = _make_flat_toon_mat(Color(0.08, 0.16, 0.48), 0.42)
	_act2_mat_cache["nep_diamond"] = _make_unshaded_mat(Color(0.76, 0.92, 1.0))
	_act2_mat_cache["nep_cirrus"] = _make_flat_toon_mat(Color(0.62, 0.82, 1.0), 0.55)

	# Shared unit-height CylinderMeshes (scaled in Y per obstacle)
	_act2_mesh_cache["moon_spire_up"] = _make_unit_cyl(0.52, 1.24, 6)
	_act2_mesh_cache["moon_spire_dn"] = _make_unit_cyl(1.24, 0.52, 6)
	_act2_mesh_cache["moon_facet_up"] = _make_unit_cyl(0.44, 0.96, 5)
	_act2_mesh_cache["moon_facet_dn"] = _make_unit_cyl(0.96, 0.44, 5)
	_act2_mesh_cache["moon_cap_up"] = _make_unit_cyl(0.48, 0.58, 6, 0.16)
	_act2_mesh_cache["moon_cap_dn"] = _make_unit_cyl(0.58, 0.48, 6, 0.16)
	_act2_mesh_cache["moon_collar"] = _make_unit_cyl(1.38, 1.56, 10, 0.26)

	for i in range(3):
		var r_wide := 1.44 - float(i) * 0.24
		var r_narrow := 1.24 - float(i) * 0.22
		_act2_mesh_cache["mars_seg_up_%d" % i] = _make_unit_cyl(r_narrow, r_wide, 7)
		_act2_mesh_cache["mars_seg_dn_%d" % i] = _make_unit_cyl(r_wide, r_narrow, 7)

	_act2_mesh_cache["venus_core_up"] = _make_unit_cyl(0.58, 1.15, 8)
	_act2_mesh_cache["venus_core_dn"] = _make_unit_cyl(1.15, 0.58, 8)
	_act2_mesh_cache["venus_band_0"] = _make_unit_cyl(0.82, 0.88, 10, 0.34)
	_act2_mesh_cache["venus_band_1"] = _make_unit_cyl(1.06, 1.14, 10, 0.34)
	_act2_mesh_cache["venus_tip"] = _make_unit_cyl(0.66, 0.66, 10, 0.14)

	# Shared Act III Jupiter & Saturn meshes
	_act2_mesh_cache["jup_col_up"] = _make_unit_cyl(0.88, 1.18, 8)
	_act2_mesh_cache["jup_col_dn"] = _make_unit_cyl(1.18, 0.88, 8)
	_act2_mesh_cache["jup_band_mid"] = _make_unit_cyl(1.06, 1.06, 8, 0.42)
	_act2_mesh_cache["jup_anvil_cap"] = _make_unit_cyl(1.24, 0.92, 8, 0.24)

	var sat_box := BoxMesh.new()
	sat_box.size = Vector3(1.28, 1.28, 1.12)
	_act2_mesh_cache["sat_shard_core"] = sat_box
	_act2_mesh_cache["sat_shard_prism"] = _make_unit_cyl(0.62, 0.88, 5, 1.35)

	# Shared Act III Ch. 8 Uranus & Neptune meshes
	_act2_mesh_cache["ura_spire_up"] = _make_unit_cyl(0.46, 1.08, 6)
	_act2_mesh_cache["ura_spire_dn"] = _make_unit_cyl(1.08, 0.46, 6)
	_act2_mesh_cache["ura_band"] = _make_unit_cyl(0.92, 0.92, 8, 0.28)

	_act2_mesh_cache["nep_spire_up"] = _make_unit_cyl(0.32, 1.12, 5)
	_act2_mesh_cache["nep_spire_dn"] = _make_unit_cyl(1.12, 0.32, 5)
	_act2_mesh_cache["nep_shard"] = _make_unit_cyl(0.68, 0.98, 6, 0.34)

	# Shared Holographic Power-Up Ring assets
	var pu_ring := TorusMesh.new()
	pu_ring.inner_radius = 0.56
	pu_ring.outer_radius = 0.66
	pu_ring.rings = 20
	pu_ring.ring_segments = 8
	_act2_mesh_cache["pu_ring"] = pu_ring
	_act2_mesh_cache["pu_disc"] = _make_unit_cyl(0.54, 0.54, 16, 0.03)

	var pu_colors := {
		"gyro_stabilizer": Color(0.298, 0.910, 1.0),
		"aerogel_shield": Color(1.0, 0.722, 0.302),
		"cryo_shield": Color(0.431, 0.922, 1.0),
		"ion_boost": Color(0.361, 1.0, 0.694),
		"nanobot_patch": Color(0.420, 1.0, 0.584),
		"iasa_full_suit": Color(1.0, 0.80, 0.24),
	}
	for pkey in pu_colors.keys():
		var pcol: Color = pu_colors[pkey]
		_act2_mat_cache["pu_ring_%s" % pkey] = _make_unshaded_mat(pcol)
		var dmat := _make_unshaded_mat(Color(pcol.r, pcol.g, pcol.b, 0.18))
		dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_act2_mat_cache["pu_disc_%s" % pkey] = dmat


func _make_unit_cyl(top_r: float, bot_r: float, segs: int, h: float = 1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


func _make_lunar_basalt_spire(height: float, inverted: bool) -> Node3D:
	## Ch. 3 Moon: Faceted dark lunar basalt spires using cached shared meshes & materials.
	var root := Node3D.new()

	var spire := MeshInstance3D.new()
	spire.mesh = _act2_mesh_cache["moon_spire_dn" if inverted else "moon_spire_up"]
	spire.scale = Vector3(1.0, height, 1.0)
	spire.material_override = _act2_mat_cache["moon_basalt"]
	root.add_child(spire)

	var facet := MeshInstance3D.new()
	facet.mesh = _act2_mesh_cache["moon_facet_dn" if inverted else "moon_facet_up"]
	facet.scale = Vector3(1.0, height * 0.55, 1.0)
	facet.position = Vector3(0.0, (-height * 0.20) if inverted else (height * 0.20), 0.08)
	facet.rotation.y = 0.55
	facet.material_override = _act2_mat_cache["moon_silver"]
	root.add_child(facet)

	var cap := MeshInstance3D.new()
	cap.mesh = _act2_mesh_cache["moon_cap_dn" if inverted else "moon_cap_up"]
	cap.position = Vector3(0.0, (-height * 0.5 + 0.08) if inverted else (height * 0.5 - 0.08), 0.0)
	cap.material_override = _act2_mat_cache["moon_rim"]
	root.add_child(cap)

	if not inverted:
		var collar := MeshInstance3D.new()
		collar.mesh = _act2_mesh_cache["moon_collar"]
		collar.position = Vector3(0.0, -height * 0.5 + 0.13, 0.0)
		collar.material_override = _act2_mat_cache["moon_silver"]
		root.add_child(collar)
	return root


func _spawn_mars_canyon_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root := _make_mars_sandstone_pillar(bot_h, false)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_mars_sandstone_pillar(top_h, true)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_mars_sandstone_pillar(height: float, inverted: bool) -> Node3D:
	## Ch. 4 Mars: Stepped rust-red sandstone canyon mesas using cached shared meshes & materials.
	var root := Node3D.new()
	var mat_keys := ["mars_rust", "mars_sienna", "mars_ochre"]
	var fracs := [0.46, 0.32, 0.22]
	var cur_y := (-height * 0.5) if not inverted else (height * 0.5)
	var dir_y := -1.0 if inverted else 1.0
	for i in range(3):
		var sh := height * float(fracs[i])
		var seg := MeshInstance3D.new()
		var prefix := "mars_seg_dn_%d" if inverted else "mars_seg_up_%d"
		seg.mesh = _act2_mesh_cache[prefix % i]
		seg.scale = Vector3(1.0, sh + 0.06, 1.0)
		seg.position = Vector3(0.0, cur_y + dir_y * sh * 0.5, 0.0)
		seg.rotation.y = float(i) * 0.35
		seg.material_override = _act2_mat_cache[mat_keys[i]]
		root.add_child(seg)
		cur_y += dir_y * sh
	return root


func _spawn_venus_sulfuric_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root := _make_venus_sulfuric_column(bot_h, false)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_venus_sulfuric_column(top_h, true)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_venus_sulfuric_column(height: float, inverted: bool) -> Node3D:
	## Ch. 5 Venus: Volcanic obsidian needles ringed by golden sulfuric collars (cached meshes/mats).
	var root := Node3D.new()

	var core := MeshInstance3D.new()
	core.mesh = _act2_mesh_cache["venus_core_dn" if inverted else "venus_core_up"]
	core.scale = Vector3(1.0, height, 1.0)
	core.material_override = _act2_mat_cache["venus_obsidian"]
	root.add_child(core)

	for band_i in range(2):
		var collar := MeshInstance3D.new()
		collar.mesh = _act2_mesh_cache["venus_band_%d" % band_i]
		var y_off := (height * 0.26 - float(band_i) * 0.55) if not inverted else (-height * 0.26 + float(band_i) * 0.55)
		collar.position = Vector3(0.0, y_off, 0.0)
		collar.material_override = _act2_mat_cache["venus_amber" if band_i == 0 else "venus_glow"]
		root.add_child(collar)

	var tip := MeshInstance3D.new()
	tip.mesh = _act2_mesh_cache["venus_tip"]
	tip.position = Vector3(0.0, (-height * 0.5 + 0.08) if inverted else (height * 0.5 - 0.08), 0.0)
	tip.material_override = _act2_mat_cache["venus_glow"]
	root.add_child(tip)
	return root


func _spawn_jupiter_storm_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root := _make_jupiter_storm_column(bot_h, false)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_jupiter_storm_column(top_h, true)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_jupiter_storm_column(height: float, inverted: bool) -> Node3D:
	## Ch. 6 Jupiter: Banded ochre, cream, and rust convective storm-anvil columns (cached assets).
	var root := Node3D.new()
	var col := MeshInstance3D.new()
	col.mesh = _act2_mesh_cache["jup_col_dn" if inverted else "jup_col_up"]
	col.scale = Vector3(1.0, height, 1.0)
	col.material_override = _act2_mat_cache["jup_ochre"]
	root.add_child(col)

	var band := MeshInstance3D.new()
	band.mesh = _act2_mesh_cache["jup_band_mid"]
	band.position = Vector3(0.0, (-height * 0.16) if inverted else (height * 0.16), 0.0)
	band.material_override = _act2_mat_cache["jup_cream"]
	root.add_child(band)

	var rust_band := MeshInstance3D.new()
	rust_band.mesh = _act2_mesh_cache["jup_band_mid"]
	rust_band.scale = Vector3(0.92, 0.65, 0.92)
	rust_band.position = Vector3(0.0, (height * 0.18) if inverted else (-height * 0.18), 0.0)
	rust_band.material_override = _act2_mat_cache["jup_rust"]
	root.add_child(rust_band)

	var anvil := MeshInstance3D.new()
	anvil.mesh = _act2_mesh_cache["jup_anvil_cap"]
	anvil.position = Vector3(0.0, (-height * 0.5 + 0.12) if inverted else (height * 0.5 - 0.12), 0.0)
	if inverted:
		anvil.rotation.z = PI
	anvil.material_override = _act2_mat_cache["jup_amber_glow"]
	root.add_child(anvil)
	return root


func _spawn_saturn_ice_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var tumblers: Array = []
	var bot_root := _make_saturn_ice_column(bot_h, tumblers)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_saturn_ice_column(top_h, tumblers)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"tumblers": tumblers,
		"scored": false,
	})


func _make_saturn_ice_column(height: float, tumblers_out: Array) -> Node3D:
	## Ch. 7 Saturn: Stacked tumbling faceted ice-ring fragments (cached meshes & materials).
	var root := Node3D.new()
	var mats := ["sat_ice_light", "sat_ice_cyan", "sat_ice_champagne", "sat_ice_rim"]
	var count := clampi(int(round(height / 1.35)), 2, 6)
	var step := height / float(count)
	for i in range(count):
		var frag := MeshInstance3D.new()
		frag.mesh = _act2_mesh_cache["sat_shard_core" if (i % 2 == 0) else "sat_shard_prism"]
		var sc := _rng.randf_range(0.76, 1.06)
		frag.scale = Vector3(sc, clampf(step * 0.72, 0.55, 1.15), sc)
		frag.position = Vector3(_rng.randf_range(-0.14, 0.14), -height * 0.5 + step * (float(i) + 0.5), 0.0)
		frag.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.35, 0.35))
		frag.material_override = _act2_mat_cache[mats[i % mats.size()]]
		root.add_child(frag)
		tumblers_out.append({
			"node": frag,
			"sy": _rng.randf_range(0.6, 1.35) * (1.0 if i % 2 == 0 else -1.0),
			"sz": _rng.randf_range(0.35, 0.85) * (-1.0 if i % 2 == 0 else 1.0),
		})
	return root


func _spawn_uranus_ice_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root := _make_uranus_methane_spire(bot_h, false)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_uranus_methane_spire(top_h, true)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_uranus_methane_spire(height: float, inverted: bool) -> Node3D:
	## Ch. 8 Uranus: Pale-cyan methane crystal spires with tilted ring collars (cached assets).
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _act2_mesh_cache["ura_spire_dn" if inverted else "ura_spire_up"]
	body.scale = Vector3(1.0, height, 1.0)
	body.material_override = _act2_mat_cache["ura_cyan"]
	root.add_child(body)

	var collar := MeshInstance3D.new()
	collar.mesh = _act2_mesh_cache["ura_band"]
	collar.position = Vector3(0.0, (-height * 0.12) if inverted else (height * 0.12), 0.0)
	collar.rotation.z = 0.24
	collar.material_override = _act2_mat_cache["ura_deep"]
	root.add_child(collar)

	var tip := MeshInstance3D.new()
	tip.mesh = _act2_mesh_cache["ura_band"]
	tip.scale = Vector3(0.62, 0.85, 0.62)
	tip.position = Vector3(0.0, (-height * 0.5 + 0.12) if inverted else (height * 0.5 - 0.12), 0.0)
	tip.material_override = _act2_mat_cache["ura_ring_glow"]
	root.add_child(tip)
	return root


func _spawn_neptune_ice_obstacle(x_pos: float, gap_y: float, half_gap: float) -> void:
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root := _make_neptune_diamond_pillar(bot_h, false)
	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)

	var top_root := _make_neptune_diamond_pillar(top_h, true)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_neptune_diamond_pillar(height: float, inverted: bool) -> Node3D:
	## Ch. 8 Neptune: Deep cobalt-indigo storm spires studded with high-pressure diamond hail.
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _act2_mesh_cache["nep_spire_dn" if inverted else "nep_spire_up"]
	body.scale = Vector3(1.0, height, 1.0)
	body.material_override = _act2_mat_cache["nep_cobalt"]
	root.add_child(body)

	var base := MeshInstance3D.new()
	base.mesh = _act2_mesh_cache["nep_shard"]
	base.position = Vector3(0.0, (height * 0.25) if inverted else (-height * 0.25), 0.0)
	base.material_override = _act2_mat_cache["nep_indigo"]
	root.add_child(base)

	var tip := MeshInstance3D.new()
	tip.mesh = _act2_mesh_cache["nep_shard"]
	tip.scale = Vector3(0.55, 0.85, 0.55)
	tip.position = Vector3(0.0, (-height * 0.5 + 0.14) if inverted else (height * 0.5 - 0.14), 0.0)
	tip.material_override = _act2_mat_cache["nep_diamond"]
	root.add_child(tip)
	return root


func _spawn_powerup(x_pos: float, forced_kind: String = "") -> void:
	var kinds := ["aerogel_shield", "nanobot_patch", "gyro_stabilizer", "ion_boost"]
	var kind: String = forced_kind
	if kind.is_empty():
		kind = kinds[_rng.randi_range(0, kinds.size() - 1)]
		if bird.current_hull < bird.max_hull and _rng.randf() < 0.45:
			kind = "nanobot_patch"

	var is_cryo := str(current_planet.get("thermal_mode", "none")) == "cryo"
	var col := Color(0.298, 0.910, 1.0)
	var emblem := "GYRO"
	var mat_key := kind
	match kind:
		"gyro_stabilizer":
			col = Color(0.298, 0.910, 1.0)
			emblem = "GYRO"
		"aerogel_shield":
			if is_cryo:
				col = Color(0.431, 0.922, 1.0)
				emblem = "CRYO"
				mat_key = "cryo_shield"
			else:
				col = Color(1.0, 0.722, 0.302)
				emblem = "SHIELD"
		"ion_boost":
			col = Color(0.361, 1.0, 0.694)
			emblem = "ION"
		"nanobot_patch":
			col = Color(0.420, 1.0, 0.584)
			emblem = "REPAIR"
		"iasa_full_suit":
			col = Color(1.0, 0.80, 0.24)
			emblem = "IASA SUIT"

	var root := Node3D.new()
	var y_pos := _rng.randf_range(-2.4, 3.2)
	root.position = Vector3(x_pos, y_pos, 0.0)

	var ring := MeshInstance3D.new()
	ring.mesh = _act2_mesh_cache["pu_ring"]
	ring.rotation = Vector3(PI * 0.5, 0.25, 0.0)
	ring.material_override = _act2_mat_cache["pu_ring_%s" % mat_key]
	root.add_child(ring)

	if kind == "iasa_full_suit":
		var orb := MeshInstance3D.new()
		var osph := SphereMesh.new()
		osph.radius = 0.36
		osph.height = 0.72
		orb.mesh = osph
		orb.material_override = _make_unshaded_mat(Color(1.0, 0.88, 0.42, 0.88))
		root.add_child(orb)
		var ring2 := MeshInstance3D.new()
		ring2.mesh = _act2_mesh_cache["pu_ring"]
		ring2.scale = Vector3.ONE * 1.18
		ring2.rotation = Vector3(0.35, 0.0, PI * 0.25)
		ring2.material_override = _act2_mat_cache["pu_ring_gyro_stabilizer"]
		root.add_child(ring2)

	var disc := MeshInstance3D.new()
	disc.mesh = _act2_mesh_cache["pu_disc"]
	disc.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	disc.material_override = _act2_mat_cache["pu_disc_%s" % mat_key]
	root.add_child(disc)

	var lbl := Label3D.new()
	lbl.text = emblem
	lbl.font_size = 38
	lbl.pixel_size = 0.0085
	lbl.outline_size = 6
	lbl.modulate = col
	lbl.outline_modulate = Color(0.02, 0.05, 0.10, 0.92)
	lbl.no_depth_test = true
	lbl.position = Vector3(0.0, 0.0, 0.12)
	root.add_child(lbl)

	add_child(root)

	_powerups.append({
		"node": root,
		"ring": ring,
		"kind": kind,
		"base_y": y_pos,
		"phase": _rng.randf_range(0.0, TAU),
	})


func _spawn_set_piece_finale(start_x: float) -> void:
	var ftype := str(current_planet.get("finale_type", "thermal_ascent"))
	var ring_count := 1 if ftype == "lunar_launch_ring" else 3
	for i in range(ring_count):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.65
		torus.outer_radius = 1.92
		ring.mesh = torus
		ring.rotation = Vector3(0.0, PI * 0.5, 0.0)
		var mat := _make_unshaded_mat(Color(1.0, 0.92, 0.56))
		ring.material_override = mat
		var ry := 0.5
		if ftype == "thermal_ascent":
			ry = -1.2 + float(i) * 1.5
		elif ftype == "tilted_crosswind_slalom":
			ry = 2.4 if i % 2 == 0 else -1.8
		ring.position = Vector3(start_x + float(i) * 9.5, ry, 0.0)
		add_child(ring)
		_finale_rings.append({"node": ring, "passed": false})


func _update_obstacles(delta: float) -> void:
	var bx := bird.global_position.x
	var by := bird.global_position.y
	var bird_r := 0.42
	var idx := _obstacles.size() - 1
	while idx >= 0:
		var ob: Dictionary = _obstacles[idx]
		var ox: float = ob["x"]
		var gy: float = ob["gap_y"]
		var hg: float = ob["half_gap"]

		if ob.has("tumblers"):
			var tumblers: Array = ob["tumblers"]
			for t_entry in tumblers:
				var tn: MeshInstance3D = t_entry.get("node")
				if is_instance_valid(tn):
					tn.rotation.y += float(t_entry.get("sy", 1.1)) * delta
					tn.rotation.z += float(t_entry.get("sz", 0.7)) * delta

		if not bool(ob["scored"]) and bx > ox + 0.5:
			ob["scored"] = true
			score += 10
			score_changed.emit(score)
			AudioDirector.play_chime()

		if absf(bx - ox) < 0.80 + bird_r:
			if by + bird_r > gy + hg:
				if bird.is_supersonic():
					if ob["top"] != null and is_instance_valid(ob["top"]):
						_smash_obstacle_half(ob, "top", Vector3(ox, by + 0.3, 0.0))
				elif bird.take_damage(-1.0, false):
					cinema.trigger_shake(0.18)
			elif by - bird_r < gy - hg:
				if bird.is_supersonic():
					if ob["bot"] != null and is_instance_valid(ob["bot"]):
						_smash_obstacle_half(ob, "bot", Vector3(ox, by - 0.3, 0.0))
				elif bird.take_damage(1.0, false):
					cinema.trigger_shake(0.18)

		if ox < bx - 16.0:
			for key in ["top", "bot", "guide"]:
				if ob[key] != null and is_instance_valid(ob[key]):
					ob[key].queue_free()
			_obstacles.remove_at(idx)
		idx -= 1


func _on_sonic_boom_triggered() -> void:
	_trigger_hitstop(0.04)
	cinema.add_trauma(0.55)


func _build_debris_particles() -> void:
	_debris_particles = GPUParticles3D.new()
	_debris_particles.name = "ObstacleSmashDebris"
	_debris_particles.amount = 24
	_debris_particles.lifetime = 0.65
	_debris_particles.one_shot = true
	_debris_particles.explosiveness = 0.92
	_debris_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(1.0, 0.35, 0.0)
	pm.spread = 68.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0.0, -14.0, 0.0)
	pm.angular_velocity_min = -8.0
	pm.angular_velocity_max = 8.0
	pm.scale_min = 0.55
	pm.scale_max = 1.45
	_debris_particles.process_material = pm

	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.22, 0.24)
	box.material = _make_flat_toon_mat(Color(0.88, 0.82, 0.68), 0.35)
	_debris_particles.draw_pass_1 = box
	add_child(_debris_particles)


func _smash_obstacle_half(ob: Dictionary, key: String, impact_pos: Vector3) -> void:
	var node: Node3D = ob[key]
	if is_instance_valid(node):
		node.queue_free()
	ob[key] = null
	if not bool(ob["scored"]):
		ob["scored"] = true
	score += 25
	score_changed.emit(score)
	if _debris_particles:
		_debris_particles.global_position = impact_pos
		_debris_particles.restart()
		_debris_particles.emitting = true
	AudioDirector.play_hull_hit()
	cinema.add_trauma(0.24)


func _update_powerups(delta: float) -> void:
	var idx := _powerups.size() - 1
	while idx >= 0:
		var pu: Dictionary = _powerups[idx]
		var n: Node3D = pu["node"]
		if not is_instance_valid(n):
			_powerups.remove_at(idx)
			idx -= 1
			continue
		pu["phase"] = float(pu["phase"]) + delta * 3.0
		n.position.y = float(pu["base_y"]) + sin(float(pu["phase"])) * 0.35
		var ring_node: Node3D = pu.get("ring")
		if is_instance_valid(ring_node):
			ring_node.rotation.y += delta * 2.0

		var dist := Vector2(n.position.x - bird.global_position.x, n.position.y - bird.global_position.y).length()
		if dist < 1.15:
			bird.apply_powerup(str(pu["kind"]))
			score += 25
			score_changed.emit(score)
			n.queue_free()
			_powerups.remove_at(idx)
		elif n.position.x < bird.global_position.x - 14.0:
			n.queue_free()
			_powerups.remove_at(idx)
		idx -= 1


func _update_finale_rings(delta: float) -> void:
	var all_done := true
	for r in _finale_rings:
		var n: MeshInstance3D = r["node"]
		if not is_instance_valid(n):
			continue
		n.rotation.x += delta * 1.1
		if not bool(r["passed"]):
			all_done = false
			var dist := Vector2(n.position.x - bird.global_position.x, n.position.y - bird.global_position.y).length()
			if dist < 2.15 or bird.global_position.x > n.position.x + 2.2:
				r["passed"] = true
				AudioDirector.play_chime(4, 440.0)
				score += 50
				score_changed.emit(score)
				n.visible = false
	if all_done and not _finale_rings.is_empty():
		for r in _finale_rings:
			if is_instance_valid(r["node"]):
				r["node"].queue_free()
		_finale_rings.clear()
		is_running_stage = false
		cinema.play_orbital_escape(current_planet)


func _build_coastal_cliffs_environment() -> void:
	## 5-Layer Illustrated Flat-Vector Parallax Coastal Vista:
	## Layer 1 (Sky): Multi-stop sky shader + soft volumetric cloud bands
	## Layer 2 (Distant Archipelago): Jagged coastal cliffs & islands in atmospheric haze
	## Layer 3 (Ocean Surface): Deep sea + specular horizon shimmer + 3 animated wave/foam layers
	## Layer 4 (Midground Peninsula): Rolling hills, rotating-beam lighthouse, grounded wind turbines
	## Layer 5 (Foreground Atmosphere): Drifting foreground mist wisps & Ch. 2 storm rain/wind
	_coastal_world = Node3D.new()
	_coastal_world.name = "CoastalCliffsBackdrop"
	add_child(_coastal_world)

	var tile_w := 96.0
	var turbine_mat := _make_flat_toon_mat(Color(0.97, 0.98, 1.0), 0.45)

	# --- LAYER 1: Soft Volumetric Cloud Bands ---
	_coastal_cloud_mat = _make_unshaded_mat(Color(1.0, 0.97, 0.92, 0.90))
	for i in range(10):
		var cnode := Node3D.new()
		cnode.position = Vector3(
			-38.0 + float(i) * 8.4,
			_rng.randf_range(2.4, 6.4),
			_rng.randf_range(-52.0, -34.0)
		)
		for p in range(3):
			var puff := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = _rng.randf_range(1.2, 2.2)
			sph.height = sph.radius * 1.15
			puff.mesh = sph
			puff.position = Vector3(float(p - 1) * 1.65, 0.14 if p == 1 else -0.1, 0.0)
			puff.scale = Vector3(1.85, 0.58, 0.50)
			puff.material_override = _coastal_cloud_mat
			cnode.add_child(puff)
		_coastal_world.add_child(cnode)
		_coastal_clouds.append(cnode)

	# --- LAYER 2: Distant Archipelago (Jagged Coastal Cliffs & Islands in Atmospheric Haze) ---
	_archipelago_mat = _make_unshaded_mat(Color(0.49, 0.65, 0.84))
	_archipelago_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_archipelago_crest_mat = _make_unshaded_mat(Color(0.68, 0.80, 0.94, 0.72))
	_archipelago_crest_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var arch_mesh := _build_archipelago_mesh(tile_w, 8.6)
	var arch_tiles: Array[Node3D] = []
	for t_idx in range(2):
		var holder := Node3D.new()
		holder.position = Vector3((float(t_idx) - 0.5) * tile_w, -6.2, -46.0)
		var mi := MeshInstance3D.new()
		mi.mesh = arch_mesh
		mi.material_override = _archipelago_mat
		holder.add_child(mi)

		var crest := MeshInstance3D.new()
		crest.mesh = arch_mesh
		crest.position = Vector3(0.4, 0.25, -0.4)
		crest.material_override = _archipelago_crest_mat
		holder.add_child(crest)
		_coastal_world.add_child(holder)
		arch_tiles.append(holder)
	_hill_layers.append({"tiles": arch_tiles, "width": tile_w, "speed": 0.07, "mat": _archipelago_mat})

	# --- LAYER 3: Ocean Surface (Base Sea + Specular Horizon Shimmer + 3 Animated Wave Silhouettes) ---
	var sea := MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(240.0, 120.0)
	sea.mesh = splane
	sea.position = Vector3(0.0, -6.25, -36.0)
	_sea_mat = _make_unshaded_mat(Color(0.08, 0.45, 0.68))
	sea.material_override = _sea_mat
	_coastal_world.add_child(sea)

	# Specular horizon shimmer bars beneath the sun
	_horizon_mat = _make_unshaded_mat(Color(1.0, 0.86, 0.64, 0.58))
	var shimmer_widths := [52.0, 36.0, 22.0, 13.0]
	var shimmer_zs := [-68.0, -58.0, -48.0, -39.0]
	for i in range(shimmer_widths.size()):
		var sb := MeshInstance3D.new()
		var sp := PlaneMesh.new()
		sp.size = Vector2(shimmer_widths[i], 0.55)
		sb.mesh = sp
		sb.position = Vector3(12.0, -6.20, shimmer_zs[i])
		sb.material_override = _horizon_mat
		_coastal_world.add_child(sb)
		_ocean_shimmer_bars.append(sb)

	# 3 Animated Wave Silhouette Strips with Whitecap Foam Lines
	var wave_specs := [
		{"z": -34.0, "y": -6.12, "col": Color(0.12, 0.54, 0.76), "foam": Color(0.84, 0.96, 1.0, 0.55), "amp": 0.24, "freq": 0.22, "speed": 0.14},
		{"z": -22.0, "y": -6.08, "col": Color(0.15, 0.62, 0.82), "foam": Color(0.92, 0.98, 1.0, 0.70), "amp": 0.30, "freq": 0.28, "speed": 0.24},
		{"z": -9.5,  "y": -6.05, "col": Color(0.18, 0.68, 0.86), "foam": Color(0.96, 1.0, 1.0, 0.85),  "amp": 0.34, "freq": 0.34, "speed": 0.38},
	]
	for i in range(wave_specs.size()):
		var ws: Dictionary = wave_specs[i]
		var wmesh := _build_wave_strip_mesh(tile_w, float(ws["amp"]), float(ws["freq"]))
		var fmesh := _build_wave_foam_mesh(tile_w, float(ws["amp"]), float(ws["freq"]))
		var wmat := _make_unshaded_mat(ws["col"])
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var fmat := _make_unshaded_mat(ws["foam"])
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var wtiles: Array[Node3D] = []
		for t_idx in range(2):
			var wholder := Node3D.new()
			wholder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(ws["y"]), float(ws["z"]))
			var wmi := MeshInstance3D.new()
			wmi.mesh = wmesh
			wmi.material_override = wmat
			wholder.add_child(wmi)
			var fmi := MeshInstance3D.new()
			fmi.mesh = fmesh
			fmi.position = Vector3(0.0, 0.04, 0.05)
			fmi.material_override = fmat
			wholder.add_child(fmi)
			_coastal_world.add_child(wholder)
			wtiles.append(wholder)
		_wave_layers.append({
			"tiles": wtiles,
			"width": tile_w,
			"speed": float(ws["speed"]),
			"base_y": float(ws["y"]),
			"phase": float(i) * 1.4,
			"wmat": wmat,
			"fmat": fmat,
		})

	# --- LAYER 4: Midground Peninsula, Rotating-Beam Lighthouse & Grounded Wind Turbines ---
	_peninsula_mat = _make_unshaded_mat(Color(0.18, 0.58, 0.46))
	_peninsula_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_peninsula_cliff_mat = _make_unshaded_mat(Color(0.84, 0.66, 0.46))
	_peninsula_cliff_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pen_mesh := _build_ridge_mesh(tile_w, 4.4, 0.14)
	var cliff_mesh := _build_ridge_mesh(tile_w, 2.0, 0.14)
	var pen_tiles: Array[Node3D] = []
	for t_idx in range(2):
		var holder := Node3D.new()
		holder.position = Vector3((float(t_idx) - 0.5) * tile_w, -6.2, -17.0)

		var mi := MeshInstance3D.new()
		mi.mesh = pen_mesh
		mi.material_override = _peninsula_mat
		holder.add_child(mi)

		var cmi := MeshInstance3D.new()
		cmi.mesh = cliff_mesh
		cmi.position = Vector3(0.0, 0.0, 0.08)
		cmi.material_override = _peninsula_cliff_mat
		holder.add_child(cmi)

		# Tiny Coastal Lighthouse with Rotating Light Beam embedded on headland peak
		var lh_x := 0.0
		var lh_y := _sample_ridge_height(lh_x, 4.4, 0.14)
		var lighthouse := _make_coastal_lighthouse()
		lighthouse.position = Vector3(lh_x, lh_y - 0.55, 0.25)
		holder.add_child(lighthouse)

		# Grounded Ridge Wind Turbines (masts sunk 1.2u deep into hill crest)
		for tx in [-30.0, 26.0]:
			var ty := _sample_ridge_height(tx, 4.4, 0.14)
			var turb := _make_grounded_ridge_turbine(turbine_mat)
			turb.position = Vector3(tx, ty - 1.1, 0.22)
			holder.add_child(turb)

		# Grounded Offshore Wind Turbines anchored into the ocean surface (Z = -12.5)
		for ox in [-15.0, 14.0]:
			var oturb := _make_offshore_wind_turbine(turbine_mat)
			oturb.position = Vector3(ox, 0.0, 4.5) # Local Z=-12.5 in world
			holder.add_child(oturb)

		_coastal_world.add_child(holder)
		pen_tiles.append(holder)
	_hill_layers.append({"tiles": pen_tiles, "width": tile_w, "speed": 0.34, "mat": _peninsula_mat})

	# --- LAYER 5: Foreground Mist Wisps & Chapter 2 Storm Rain/Wind ---
	_mist_wisp_mat = _make_unshaded_mat(Color(1.0, 0.96, 0.90, 0.14))
	for i in range(7):
		var wisp := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(_rng.randf_range(5.5, 9.5), _rng.randf_range(0.14, 0.26), 0.04)
		wisp.mesh = box
		wisp.material_override = _mist_wisp_mat
		wisp.position = Vector3(
			_rng.randf_range(-20.0, 28.0),
			_rng.randf_range(-4.5, 4.8),
			_rng.randf_range(3.6, 5.2)
		)
		_coastal_world.add_child(wisp)
		_fg_mist_wisps.append(wisp)

	# Soft Mid-Air Breeze Streaks
	var breeze_mat := _make_unshaded_mat(Color(1.0, 0.98, 0.92, 0.26))
	for i in range(6):
		var b := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(4.5, 0.045, 0.04)
		b.mesh = box
		b.material_override = breeze_mat
		b.position = Vector3(_rng.randf_range(-16.0, 22.0), -2.2 + float(i) * 1.3, -2.5)
		_coastal_world.add_child(b)
		_breeze_ribbons.append(b)

	# Chapter 2 Storm FX Root (Rain Streaks, Wind Gust Ribbons, Restricted IASA Silhouette)
	_storm_fx_root = Node3D.new()
	_storm_fx_root.name = "StormFX"
	_storm_fx_root.visible = false
	_coastal_world.add_child(_storm_fx_root)

	_rain_particles = GPUParticles3D.new()
	_rain_particles.amount = 160
	_rain_particles.lifetime = 0.85
	_rain_particles.position = Vector3(6.0, 9.5, 1.5)
	var rproc := ParticleProcessMaterial.new()
	rproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rproc.emission_box_extents = Vector3(18.0, 1.0, 7.0)
	rproc.direction = Vector3(-0.36, -1.0, 0.0).normalized()
	rproc.spread = 4.0
	rproc.initial_velocity_min = 22.0
	rproc.initial_velocity_max = 28.0
	rproc.gravity = Vector3(-9.0, -18.0, 0.0)
	_rain_particles.process_material = rproc
	var rbox := BoxMesh.new()
	rbox.size = Vector3(0.028, 0.72, 0.028)
	rbox.material = _make_unshaded_mat(Color(0.68, 0.90, 1.0, 0.44))
	_rain_particles.draw_pass_1 = rbox
	_rain_particles.rotation.z = -0.34
	_storm_fx_root.add_child(_rain_particles)

	var gust_mat := _make_unshaded_mat(Color(0.55, 0.92, 1.0, 0.36))
	for i in range(10):
		var g := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(_rng.randf_range(4.2, 7.2), 0.065, 0.04)
		g.mesh = gbox
		g.material_override = gust_mat
		g.position = Vector3(_rng.randf_range(-18.0, 26.0), _rng.randf_range(-3.6, 5.2), _rng.randf_range(-3.0, 2.5))
		_storm_fx_root.add_child(g)
		_gust_ribbons.append(g)

	_distant_iasa_silhouette = Node3D.new()
	_distant_iasa_silhouette.position = Vector3(14.0, -3.5, -24.0)
	_storm_fx_root.add_child(_distant_iasa_silhouette)
	var sil_mat := _make_unshaded_mat(Color(0.18, 0.36, 0.50))
	var dome := MeshInstance3D.new()
	var dsph := SphereMesh.new()
	dsph.radius = 2.6
	dsph.height = 5.2
	dome.mesh = dsph
	dome.scale = Vector3(1.6, 0.85, 0.6)
	dome.material_override = sil_mat
	_distant_iasa_silhouette.add_child(dome)
	var spire := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.1
	scyl.bottom_radius = 0.25
	scyl.height = 4.2
	spire.mesh = scyl
	spire.position = Vector3(3.2, 1.8, 0.0)
	spire.material_override = sil_mat
	_distant_iasa_silhouette.add_child(spire)
	var sbeacon := MeshInstance3D.new()
	var bdot := SphereMesh.new()
	bdot.radius = 0.22
	bdot.height = 0.44
	sbeacon.mesh = bdot
	sbeacon.position = Vector3(3.2, 4.0, 0.0)
	sbeacon.material_override = _make_unshaded_mat(Color(1.0, 0.30, 0.30))
	_distant_iasa_silhouette.add_child(sbeacon)


func _make_coastal_lighthouse() -> Node3D:
	var root := Node3D.new()
	var white_mat := _make_flat_toon_mat(Color(0.98, 0.97, 0.95), 0.4)
	var coral_mat := _make_flat_toon_mat(Color(0.94, 0.38, 0.28), 0.45)
	var dark_mat := _make_flat_toon_mat(Color(0.14, 0.20, 0.32), 0.3)

	# Grounded stone base + striped tower
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.38
	bc.bottom_radius = 0.48
	bc.height = 0.8
	bc.radial_segments = 10
	base.mesh = bc
	base.position = Vector3(0.0, 0.4, 0.0)
	base.material_override = dark_mat
	root.add_child(base)

	var stripe_cols := [white_mat, coral_mat, white_mat]
	for i in range(3):
		var seg := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.24 - float(i) * 0.025
		sc.bottom_radius = 0.28 - float(i) * 0.025
		sc.height = 0.72
		sc.radial_segments = 10
		seg.mesh = sc
		seg.position = Vector3(0.0, 1.15 + float(i) * 0.7, 0.0)
		seg.material_override = stripe_cols[i]
		root.add_child(seg)

	var lantern := MeshInstance3D.new()
	var ls := SphereMesh.new()
	ls.radius = 0.22
	ls.height = 0.44
	lantern.mesh = ls
	lantern.position = Vector3(0.0, 3.05, 0.0)
	lantern.material_override = _make_unshaded_mat(Color(1.0, 0.94, 0.62))
	root.add_child(lantern)

	var cap := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.02
	cc.bottom_radius = 0.28
	cc.height = 0.32
	cap.mesh = cc
	cap.position = Vector3(0.0, 3.35, 0.0)
	cap.material_override = coral_mat
	root.add_child(cap)

	# Rotating volumetric golden light beam
	var beam_pivot := Node3D.new()
	beam_pivot.position = Vector3(0.0, 3.05, 0.0)
	root.add_child(beam_pivot)
	var beam := MeshInstance3D.new()
	var bcone := CylinderMesh.new()
	bcone.top_radius = 0.14
	bcone.bottom_radius = 1.45
	bcone.height = 9.5
	bcone.radial_segments = 12
	beam.mesh = bcone
	beam.rotation.z = -PI * 0.5
	beam.position = Vector3(4.8, 0.0, 0.0)
	beam.material_override = _make_unshaded_mat(Color(1.0, 0.94, 0.65, 0.20))
	beam_pivot.add_child(beam)
	_lighthouse_beams.append(beam_pivot)
	return root


func _make_grounded_ridge_turbine(mat: Material) -> Node3D:
	var root := Node3D.new()
	var mast := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.15
	cyl.height = 4.2 # Sunk 1.1u into hill crest so it is 100% grounded
	cyl.radial_segments = 8
	mast.mesh = cyl
	mast.position = Vector3(0.0, 2.1, 0.0)
	mast.material_override = mat
	root.add_child(mast)

	var rotor := _make_wind_turbine_rotor(1.35, mat)
	rotor.position = Vector3(0.0, 4.18, 0.12)
	root.add_child(rotor)
	return root


func _make_offshore_wind_turbine(mat: Material) -> Node3D:
	var root := Node3D.new()
	# Yellow-amber offshore monopile foundation + white sea-foam collar anchored into ocean
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.17
	bc.bottom_radius = 0.22
	bc.height = 1.4
	bc.radial_segments = 8
	base.mesh = bc
	base.position = Vector3(0.0, 0.55, 0.0)
	base.material_override = _make_flat_toon_mat(Color(0.96, 0.76, 0.26), 0.4)
	root.add_child(base)

	var foam := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 0.34
	fc.bottom_radius = 0.38
	fc.height = 0.10
	fc.radial_segments = 10
	foam.mesh = fc
	foam.position = Vector3(0.0, 0.10, 0.0)
	foam.material_override = _make_unshaded_mat(Color(0.94, 0.99, 1.0, 0.85))
	root.add_child(foam)

	var mast := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.15
	cyl.height = 4.4
	cyl.radial_segments = 8
	mast.mesh = cyl
	mast.position = Vector3(0.0, 3.3, 0.0)
	mast.material_override = mat
	root.add_child(mast)

	var rotor := _make_wind_turbine_rotor(1.50, mat)
	rotor.position = Vector3(0.0, 5.45, 0.14)
	root.add_child(rotor)
	return root


func _sample_ridge_height(x: float, amp: float, freq: float, width: float = 96.0) -> float:
	var half_w := width * 0.5
	var t_norm := (x + half_w) / maxf(width, 1.0)
	var cycles := maxf(roundf(width * freq / TAU), 1.0)
	var wave := 0.55 + 0.30 * sin(t_norm * TAU * cycles) + 0.15 * cos(t_norm * TAU * cycles * 2.0)
	return maxf(0.6, amp * wave)


func _build_ridge_mesh(width: float, amp: float, freq: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 36
	var half_w := width * 0.5
	for i in range(steps):
		var u0 := float(i) / float(steps)
		var u1 := float(i + 1) / float(steps)
		var x0 := lerpf(-half_w, half_w, u0)
		var x1 := lerpf(-half_w, half_w, u1)
		var y0 := _sample_ridge_height(x0, amp, freq, width)
		var y1 := _sample_ridge_height(x1, amp, freq, width)
		var b0 := Vector3(x0, -0.5, 0.0)
		var b1 := Vector3(x1, -0.5, 0.0)
		var t0 := Vector3(x0, y0, 0.0)
		var t1 := Vector3(x1, y1, 0.0)
		# Clockwise winding for +Z facing front faces in Godot 4
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(b0)
		st.add_vertex(t1)
		st.add_vertex(b1)
	return st.commit()


func _build_archipelago_mesh(width: float, max_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 36
	var half_w := width * 0.5
	for i in range(steps):
		var x0 := lerpf(-half_w, half_w, float(i) / float(steps))
		var x1 := lerpf(-half_w, half_w, float(i + 1) / float(steps))
		var y0 := maxf(0.2, max_h * pow(maxf(0.0, sin(x0 * 0.11) * 0.65 + cos(x0 * 0.23) * 0.35), 1.25))
		var y1 := maxf(0.2, max_h * pow(maxf(0.0, sin(x1 * 0.11) * 0.65 + cos(x1 * 0.23) * 0.35), 1.25))
		var b0 := Vector3(x0, -0.5, 0.0)
		var b1 := Vector3(x1, -0.5, 0.0)
		var t0 := Vector3(x0, y0, 0.0)
		var t1 := Vector3(x1, y1, 0.0)
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(b0)
		st.add_vertex(t1)
		st.add_vertex(b1)
	return st.commit()


func _build_wave_strip_mesh(width: float, amp: float, freq: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 48
	var half_w := width * 0.5
	for i in range(steps):
		var x0 := lerpf(-half_w, half_w, float(i) / float(steps))
		var x1 := lerpf(-half_w, half_w, float(i + 1) / float(steps))
		var y0 := amp * absf(sin(x0 * freq))
		var y1 := amp * absf(sin(x1 * freq))
		var b0 := Vector3(x0, -1.0, 0.0)
		var b1 := Vector3(x1, -1.0, 0.0)
		var t0 := Vector3(x0, y0, 0.0)
		var t1 := Vector3(x1, y1, 0.0)
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(b0)
		st.add_vertex(t1)
		st.add_vertex(b1)
	return st.commit()


func _build_wave_foam_mesh(width: float, amp: float, freq: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 48
	var half_w := width * 0.5
	for i in range(steps):
		var x0 := lerpf(-half_w, half_w, float(i) / float(steps))
		var x1 := lerpf(-half_w, half_w, float(i + 1) / float(steps))
		var y0 := amp * absf(sin(x0 * freq))
		var y1 := amp * absf(sin(x1 * freq))
		var b0 := Vector3(x0, y0 - 0.09, 0.0)
		var b1 := Vector3(x1, y1 - 0.09, 0.0)
		var t0 := Vector3(x0, y0 + 0.04, 0.0)
		var t1 := Vector3(x1, y1 + 0.04, 0.0)
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(b0)
		st.add_vertex(t1)
		st.add_vertex(b1)
	return st.commit()


func _build_space_planetary_environment() -> void:
	_space_world = Node3D.new()
	_space_world.name = "PlanetaryBackdrop"
	_space_world.visible = false
	add_child(_space_world)

	_planet_mesh = MeshInstance3D.new()
	var psph := SphereMesh.new()
	psph.radius = 62.0
	psph.height = 124.0
	psph.radial_segments = 28
	psph.rings = 18
	_planet_mesh.mesh = psph
	_planet_mesh.position = Vector3(4.0, -68.5, -24.0)
	_planet_mat = ShaderMaterial.new()
	_planet_mat.shader = PLANET_SHADER
	_planet_mesh.material_override = _planet_mat
	_space_world.add_child(_planet_mesh)

	_atmo_mesh = MeshInstance3D.new()
	var asph := SphereMesh.new()
	asph.radius = 65.2
	asph.height = 130.4
	asph.radial_segments = 28
	asph.rings = 18
	_atmo_mesh.mesh = asph
	_atmo_mesh.position = _planet_mesh.position
	_atmo_mat = ShaderMaterial.new()
	_atmo_mat.shader = ATMO_SHADER
	_atmo_mesh.material_override = _atmo_mat
	_space_world.add_child(_atmo_mesh)

	_ring_mesh = MeshInstance3D.new()
	var rtorus := TorusMesh.new()
	rtorus.inner_radius = 74.0
	rtorus.outer_radius = 104.0
	rtorus.rings = 64
	_ring_mesh.mesh = rtorus
	_ring_mesh.scale = Vector3(1.0, 0.04, 1.0)
	_ring_mesh.position = _planet_mesh.position
	_ring_mesh.material_override = _make_unshaded_mat(Color(0.95, 0.88, 0.70, 0.65))
	_ring_mesh.visible = false
	_space_world.add_child(_ring_mesh)

	_distant_earth = MeshInstance3D.new()
	var esph := SphereMesh.new()
	esph.radius = 8.8
	esph.height = 17.6
	_distant_earth.mesh = esph
	_distant_earth.position = Vector3(16.0, 9.8, -46.0)
	var emat := ShaderMaterial.new()
	emat.shader = PLANET_SHADER
	emat.set_shader_parameter("primary_color", Color(0.16, 0.48, 0.82))
	emat.set_shader_parameter("secondary_color", Color(0.28, 0.62, 0.42))
	emat.set_shader_parameter("accent_color", Color(0.98, 0.96, 0.90))
	emat.set_shader_parameter("atmosphere_tint", Color(0.42, 0.84, 1.0))
	emat.set_shader_parameter("cloud_cover", 0.65)
	_distant_earth.material_override = emat
	_space_world.add_child(_distant_earth)

	var tile_w := 96.0

	# --- ACT II CH. 3: LUNAR VISTA (Cratered Ridges + Sunlit Regolith) ---
	_lunar_vista = Node3D.new()
	_lunar_vista.name = "LunarVista"
	_lunar_vista.visible = false
	_space_world.add_child(_lunar_vista)

	var l_floor := MeshInstance3D.new()
	var lfp := PlaneMesh.new()
	lfp.size = Vector2(240.0, 110.0)
	l_floor.mesh = lfp
	l_floor.position = Vector3(0.0, -6.22, -32.0)
	l_floor.material_override = _make_unshaded_mat(Color(0.24, 0.26, 0.34))
	_lunar_vista.add_child(l_floor)

	var lunar_specs := [
		{"z": -38.0, "y": -6.18, "amp": 6.4, "freq": 0.13, "speed": 0.08, "col": Color(0.26, 0.30, 0.42)},
		{"z": -18.0, "y": -6.18, "amp": 3.8, "freq": 0.18, "speed": 0.24, "col": Color(0.58, 0.62, 0.72)},
	]
	for lspec in lunar_specs:
		var lmesh := _build_ridge_mesh(tile_w, float(lspec["amp"]), float(lspec["freq"]))
		var lmat := _make_unshaded_mat(lspec["col"])
		lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var ltiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(lspec["y"]), float(lspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = lmesh
			mi.material_override = lmat
			holder.add_child(mi)
			if float(lspec["z"]) > -25.0:
				for cx in [-32.0, -10.0, 14.0, 34.0]:
					var rim := MeshInstance3D.new()
					var rcyl := CylinderMesh.new()
					rcyl.top_radius = 2.4
					rcyl.bottom_radius = 2.9
					rcyl.height = 0.35
					rcyl.radial_segments = 12
					rim.mesh = rcyl
					rim.position = Vector3(cx, 0.15, 3.2)
					rim.material_override = _make_unshaded_mat(Color(0.46, 0.49, 0.58))
					holder.add_child(rim)
			_lunar_vista.add_child(holder)
			ltiles.append(holder)
		_lunar_layers.append({"tiles": ltiles, "width": tile_w, "speed": float(lspec["speed"])})

	# --- ACT II CH. 4: MARS VISTA (Olympus Mons + Layered Rust Canyons + Dust Gusts) ---
	_mars_vista = Node3D.new()
	_mars_vista.name = "MarsVista"
	_mars_vista.visible = false
	_space_world.add_child(_mars_vista)

	var m_floor := MeshInstance3D.new()
	var mfp := PlaneMesh.new()
	mfp.size = Vector2(240.0, 110.0)
	m_floor.mesh = mfp
	m_floor.position = Vector3(0.0, -6.22, -32.0)
	m_floor.material_override = _make_unshaded_mat(Color(0.46, 0.18, 0.14))
	_mars_vista.add_child(m_floor)

	var olympus := MeshInstance3D.new()
	olympus.mesh = _build_olympus_mons_mesh(68.0, 12.2)
	olympus.position = Vector3(14.0, -6.18, -52.0)
	var oly_mat := _make_unshaded_mat(Color(0.56, 0.24, 0.20))
	oly_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	olympus.material_override = oly_mat
	_mars_vista.add_child(olympus)

	var mars_specs := [
		{"z": -34.0, "y": -6.18, "amp": 5.8, "freq": 0.14, "speed": 0.10, "col": Color(0.64, 0.27, 0.19)},
		{"z": -16.0, "y": -6.18, "amp": 3.5, "freq": 0.21, "speed": 0.28, "col": Color(0.84, 0.42, 0.26)},
	]
	for mspec in mars_specs:
		var mmesh := _build_ridge_mesh(tile_w, float(mspec["amp"]), float(mspec["freq"]))
		var mmat := _make_unshaded_mat(mspec["col"])
		mmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mtiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(mspec["y"]), float(mspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = mmesh
			mi.material_override = mmat
			holder.add_child(mi)
			_mars_vista.add_child(holder)
			mtiles.append(holder)
		_mars_layers.append({"tiles": mtiles, "width": tile_w, "speed": float(mspec["speed"])})

	var dust_rib_mat := _make_unshaded_mat(Color(0.98, 0.64, 0.40, 0.32))
	for i in range(8):
		var dr := MeshInstance3D.new()
		var dbox := BoxMesh.new()
		dbox.size = Vector3(_rng.randf_range(4.8, 8.2), 0.055, 0.04)
		dr.mesh = dbox
		dr.material_override = dust_rib_mat
		dr.position = Vector3(_rng.randf_range(-18.0, 24.0), _rng.randf_range(-4.0, 3.8), _rng.randf_range(-3.0, 2.5))
		_mars_vista.add_child(dr)
		_mars_dust_ribbons.append(dr)

	_mars_dust_particles = GPUParticles3D.new()
	_mars_dust_particles.amount = 48
	_mars_dust_particles.lifetime = 1.15
	_mars_dust_particles.emitting = false
	_mars_dust_particles.position = Vector3(12.0, 0.0, 1.0)
	var mproc := ParticleProcessMaterial.new()
	mproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mproc.emission_box_extents = Vector3(14.0, 5.5, 5.0)
	mproc.direction = Vector3(-1.0, 0.14, 0.0).normalized()
	mproc.spread = 12.0
	mproc.initial_velocity_min = 10.0
	mproc.initial_velocity_max = 16.0
	mproc.gravity = Vector3(-3.0, -0.5, 0.0)
	_mars_dust_particles.process_material = mproc
	var mpsph := SphereMesh.new()
	mpsph.radius = 0.055
	mpsph.height = 0.11
	mpsph.material = _make_unshaded_mat(Color(0.98, 0.62, 0.38, 0.52))
	_mars_dust_particles.draw_pass_1 = mpsph
	_mars_vista.add_child(_mars_dust_particles)

	# --- ACT II CH. 5: VENUS VISTA (Amber Sulfuric Cloud Sea + Convective Furnace Deck) ---
	_venus_vista = Node3D.new()
	_venus_vista.name = "VenusVista"
	_venus_vista.visible = false
	_space_world.add_child(_venus_vista)

	var v_furnace := MeshInstance3D.new()
	var vfp := PlaneMesh.new()
	vfp.size = Vector2(240.0, 110.0)
	v_furnace.mesh = vfp
	v_furnace.position = Vector3(0.0, -6.16, -32.0)
	v_furnace.material_override = _make_unshaded_mat(Color(0.92, 0.42, 0.12))
	_venus_vista.add_child(v_furnace)

	var venus_specs := [
		{"z": -32.0, "y": -6.12, "amp": 4.2, "freq": 0.20, "speed": 0.12, "col": Color(0.86, 0.52, 0.16)},
		{"z": -15.0, "y": -6.10, "amp": 2.8, "freq": 0.26, "speed": 0.28, "col": Color(0.98, 0.72, 0.28)},
	]
	for vspec in venus_specs:
		var vmesh := _build_wave_strip_mesh(tile_w, float(vspec["amp"]), float(vspec["freq"]))
		var vmat := _make_unshaded_mat(vspec["col"])
		vmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var vtiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(vspec["y"]), float(vspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = vmesh
			mi.material_override = vmat
			holder.add_child(mi)
			_venus_vista.add_child(holder)
			vtiles.append(holder)
		_venus_cloud_layers.append({"tiles": vtiles, "width": tile_w, "speed": float(vspec["speed"])})

	var upper_cool_mat := _make_unshaded_mat(Color(1.0, 0.90, 0.56, 0.48))
	for i in range(6):
		var uc := MeshInstance3D.new()
		var ubox := BoxMesh.new()
		ubox.size = Vector3(_rng.randf_range(9.0, 15.0), 0.75, 1.2)
		uc.mesh = ubox
		uc.material_override = upper_cool_mat
		uc.position = Vector3(-32.0 + float(i) * 14.0, _rng.randf_range(4.4, 6.2), _rng.randf_range(-24.0, -12.0))
		_venus_vista.add_child(uc)

	_venus_haze_particles = GPUParticles3D.new()
	_venus_haze_particles.amount = 40
	_venus_haze_particles.lifetime = 1.4
	_venus_haze_particles.emitting = false
	_venus_haze_particles.position = Vector3(2.0, -4.5, 0.5)
	var vproc := ParticleProcessMaterial.new()
	vproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	vproc.emission_box_extents = Vector3(16.0, 1.2, 4.0)
	vproc.direction = Vector3(-0.35, 1.0, 0.0).normalized()
	vproc.spread = 18.0
	vproc.initial_velocity_min = 3.2
	vproc.initial_velocity_max = 5.4
	vproc.gravity = Vector3(-1.2, 1.8, 0.0)
	_venus_haze_particles.process_material = vproc
	var vpsph := SphereMesh.new()
	vpsph.radius = 0.075
	vpsph.height = 0.15
	vpsph.material = _make_unshaded_mat(Color(1.0, 0.82, 0.36, 0.45))
	_venus_haze_particles.draw_pass_1 = vpsph
	_venus_vista.add_child(_venus_haze_particles)

	# --- GALILEAN MOONS (Displayed beside Jupiter during Act II -> Act III Deep-Space Transit) ---
	_galilean_moons = Node3D.new()
	_galilean_moons.name = "GalileanMoons"
	_galilean_moons.visible = false
	_space_world.add_child(_galilean_moons)
	var g_specs := [
		{"r": 1.15, "pos": Vector3(-16.5, 4.2, 6.0), "col": Color(0.96, 0.78, 0.26)},   # Io
		{"r": 0.95, "pos": Vector3(-23.0, -3.5, 10.5), "col": Color(0.86, 0.94, 0.98)}, # Europa
		{"r": 1.48, "pos": Vector3(19.5, 6.8, -8.5), "col": Color(0.68, 0.64, 0.58)},   # Ganymede
		{"r": 1.32, "pos": Vector3(26.0, -5.2, -12.0), "col": Color(0.46, 0.44, 0.42)}, # Callisto
	]
	for gspec in g_specs:
		var gm := MeshInstance3D.new()
		var gs := SphereMesh.new()
		gs.radius = float(gspec["r"])
		gs.height = float(gspec["r"]) * 2.0
		gs.radial_segments = 14
		gs.rings = 8
		gm.mesh = gs
		gm.position = gspec["pos"]
		gm.material_override = _make_flat_toon_mat(gspec["col"], 0.42)
		_galilean_moons.add_child(gm)

	# --- ACT III CH. 6: JUPITER VISTA (Ochre/Cream/Rust Cloud Belts + Lightning + Directional Jet Ribbons) ---
	_jupiter_vista = Node3D.new()
	_jupiter_vista.name = "JupiterVista"
	_jupiter_vista.visible = false
	_space_world.add_child(_jupiter_vista)

	var j_floor := MeshInstance3D.new()
	var jfp := PlaneMesh.new()
	jfp.size = Vector2(240.0, 110.0)
	j_floor.mesh = jfp
	j_floor.position = Vector3(0.0, -6.22, -32.0)
	j_floor.material_override = _make_unshaded_mat(Color(0.36, 0.16, 0.10))
	_jupiter_vista.add_child(j_floor)

	var jup_specs := [
		{"z": -42.0, "y": -6.12, "amp": 5.4, "freq": 0.15, "speed": 0.10, "col": Color(0.56, 0.25, 0.16)},
		{"z": -28.0, "y": -6.10, "amp": 3.8, "freq": 0.20, "speed": 0.20, "col": Color(0.84, 0.56, 0.34)},
		{"z": -15.0, "y": -6.08, "amp": 2.4, "freq": 0.26, "speed": 0.34, "col": Color(0.95, 0.84, 0.66)},
	]
	for jspec in jup_specs:
		var jmesh := _build_wave_strip_mesh(tile_w, float(jspec["amp"]), float(jspec["freq"]))
		var jmat := _make_unshaded_mat(jspec["col"])
		jmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var jtiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(jspec["y"]), float(jspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = jmesh
			mi.material_override = jmat
			holder.add_child(mi)
			_jupiter_vista.add_child(holder)
			jtiles.append(holder)
		_jupiter_layers.append({"tiles": jtiles, "width": tile_w, "speed": float(jspec["speed"])})

	# Upper cream/rust sky cloud belts
	var j_upper_mat := _make_unshaded_mat(Color(0.76, 0.46, 0.28, 0.82))
	for i in range(4):
		var ub := MeshInstance3D.new()
		var ubox := BoxMesh.new()
		ubox.size = Vector3(38.0, 1.35, 0.4)
		ub.mesh = ubox
		ub.material_override = j_upper_mat
		ub.position = Vector3(-36.0 + float(i) * 26.0, 5.4 + float(i % 2) * 0.9, -36.0)
		_jupiter_vista.add_child(ub)

	# Distant cloud-lightning flash panels
	for i in range(3):
		var lpanel := MeshInstance3D.new()
		var lbox := BoxMesh.new()
		lbox.size = Vector3(14.0, 1.4, 0.2)
		lpanel.mesh = lbox
		var lmat := _make_unshaded_mat(Color(1.0, 0.94, 0.76, 0.0))
		lpanel.material_override = lmat
		lpanel.position = Vector3(-18.0 + float(i) * 18.0, -1.6 + float(i) * 2.4, -39.0 - float(i) * 1.5)
		_jupiter_vista.add_child(lpanel)
		_jupiter_lightning_mats.append(lmat)
		_jupiter_lightning_timers.append(0.8 + float(i) * 1.35)

	# Alternating directional jet-stream wind ribbons (upper Eastward +X, lower Westward -X)
	var j_east_mat := _make_unshaded_mat(Color(1.0, 0.92, 0.72, 0.44))
	var j_west_mat := _make_unshaded_mat(Color(0.96, 0.54, 0.30, 0.44))
	for i in range(10):
		var is_east := (i < 5)
		var jr := MeshInstance3D.new()
		var jbox := BoxMesh.new()
		jbox.size = Vector3(_rng.randf_range(5.4, 8.6), 0.065, 0.05)
		jr.mesh = jbox
		jr.material_override = j_east_mat if is_east else j_west_mat
		jr.position = Vector3(
			_rng.randf_range(-20.0, 24.0),
			_rng.randf_range(2.0, 5.2) if is_east else _rng.randf_range(-3.6, -0.8),
			_rng.randf_range(-3.0, 2.2)
		)
		_jupiter_vista.add_child(jr)
		_jupiter_jet_ribbons.append({
			"node": jr,
			"dir": 1.0 if is_east else -1.0,
			"spd": _rng.randf_range(13.0, 18.0),
		})

	# --- ACT III CH. 7: SATURN VISTA (Pale-Gold Bands + Sweeping Sunlit Ice Rings + Shadow Bands) ---
	_saturn_vista = Node3D.new()
	_saturn_vista.name = "SaturnVista"
	_saturn_vista.visible = false
	_space_world.add_child(_saturn_vista)

	var s_floor := MeshInstance3D.new()
	var sfp := PlaneMesh.new()
	sfp.size = Vector2(240.0, 110.0)
	s_floor.mesh = sfp
	s_floor.position = Vector3(0.0, -6.22, -32.0)
	s_floor.material_override = _make_unshaded_mat(Color(0.56, 0.48, 0.32))
	_saturn_vista.add_child(s_floor)

	var sat_specs := [
		{"z": -38.0, "y": -6.14, "amp": 4.2, "freq": 0.16, "speed": 0.10, "col": Color(0.68, 0.58, 0.38)},
		{"z": -16.0, "y": -6.10, "amp": 2.6, "freq": 0.22, "speed": 0.26, "col": Color(0.92, 0.84, 0.62)},
	]
	for sspec in sat_specs:
		var smesh := _build_wave_strip_mesh(tile_w, float(sspec["amp"]), float(sspec["freq"]))
		var smat := _make_unshaded_mat(sspec["col"])
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var stiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(sspec["y"]), float(sspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = smesh
			mi.material_override = smat
			holder.add_child(mi)
			_saturn_vista.add_child(holder)
			stiles.append(holder)
		_saturn_layers.append({"tiles": stiles, "width": tile_w, "speed": float(sspec["speed"])})

	# Sweeping diagonal sunlit ice rings & soft geometric shadow bands across the sky
	_saturn_sky_rings = Node3D.new()
	_saturn_sky_rings.position = Vector3(6.0, 4.4, -48.0)
	_saturn_sky_rings.rotation = Vector3(0.0, 0.0, -0.34)
	_saturn_vista.add_child(_saturn_sky_rings)
	var ring_bands := [
		{"y": -2.2, "h": 1.35, "col": Color(0.96, 0.90, 0.74, 0.72)},
		{"y": -0.3, "h": 1.95, "col": Color(0.88, 0.94, 1.0, 0.64)},
		{"y": 1.9, "h": 0.95, "col": Color(0.98, 0.92, 0.76, 0.52)},
		{"y": 3.2, "h": 0.42, "col": Color(0.82, 0.92, 1.0, 0.36)},
	]
	for rband in ring_bands:
		var rb := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(170.0, float(rband["h"]), 0.25)
		rb.mesh = rbox
		rb.position = Vector3(0.0, float(rband["y"]), 0.0)
		rb.material_override = _make_unshaded_mat(rband["col"])
		_saturn_sky_rings.add_child(rb)

	var shadow_mat := _make_unshaded_mat(Color(0.14, 0.16, 0.24, 0.22))
	for si in range(3):
		var sb := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(150.0, 1.15, 0.15)
		sb.mesh = sbox
		sb.position = Vector3(4.0, -4.8 + float(si) * 2.1, -34.0)
		sb.rotation = Vector3(0.0, 0.0, -0.34)
		sb.material_override = shadow_mat
		_saturn_vista.add_child(sb)

	_saturn_ice_particles = GPUParticles3D.new()
	_saturn_ice_particles.amount = 32
	_saturn_ice_particles.lifetime = 1.5
	_saturn_ice_particles.emitting = false
	_saturn_ice_particles.position = Vector3(10.0, 0.5, 1.0)
	var sproc := ParticleProcessMaterial.new()
	sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sproc.emission_box_extents = Vector3(14.0, 5.5, 4.0)
	sproc.direction = Vector3(-1.0, -0.08, 0.0).normalized()
	sproc.spread = 14.0
	sproc.initial_velocity_min = 6.0
	sproc.initial_velocity_max = 10.0
	sproc.gravity = Vector3(0.0, -0.4, 0.0)
	_saturn_ice_particles.process_material = sproc
	var spsph := SphereMesh.new()
	spsph.radius = 0.055
	spsph.height = 0.11
	spsph.material = _make_unshaded_mat(Color(0.86, 0.96, 1.0, 0.65))
	_saturn_ice_particles.draw_pass_1 = spsph
	_saturn_vista.add_child(_saturn_ice_particles)

	# --- ACT III CH. 8A: URANUS VISTA (Pale-Cyan Methane Haze + Tilted Ring Arc + Slanted Crosswinds) ---
	_uranus_vista = Node3D.new()
	_uranus_vista.name = "UranusVista"
	_uranus_vista.visible = false
	_space_world.add_child(_uranus_vista)

	var u_floor := MeshInstance3D.new()
	var ufp := PlaneMesh.new()
	ufp.size = Vector2(240.0, 110.0)
	u_floor.mesh = ufp
	u_floor.position = Vector3(0.0, -6.22, -32.0)
	u_floor.material_override = _make_unshaded_mat(Color(0.14, 0.42, 0.52))
	_uranus_vista.add_child(u_floor)

	var ura_specs := [
		{"z": -40.0, "y": -6.14, "amp": 4.4, "freq": 0.14, "speed": 0.10, "col": Color(0.24, 0.58, 0.68)},
		{"z": -16.0, "y": -6.10, "amp": 2.4, "freq": 0.22, "speed": 0.24, "col": Color(0.48, 0.86, 0.90)},
	]
	for uspec in ura_specs:
		var umesh := _build_wave_strip_mesh(tile_w, float(uspec["amp"]), float(uspec["freq"]))
		var umat := _make_unshaded_mat(uspec["col"])
		umat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var utiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(uspec["y"]), float(uspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = umesh
			mi.material_override = umat
			holder.add_child(mi)
			_uranus_vista.add_child(holder)
			utiles.append(holder)
		_uranus_layers.append({"tiles": utiles, "width": tile_w, "speed": float(uspec["speed"])})

	_uranus_tilted_rings = Node3D.new()
	_uranus_tilted_rings.position = Vector3(12.0, 2.0, -46.0)
	_uranus_tilted_rings.rotation = Vector3(0.0, 0.0, 1.36)
	_uranus_vista.add_child(_uranus_tilted_rings)
	for ri in range(3):
		var urb := MeshInstance3D.new()
		var urbox := BoxMesh.new()
		urbox.size = Vector3(140.0, 0.55 if ri != 1 else 0.95, 0.2)
		urb.mesh = urbox
		urb.position = Vector3(0.0, -1.6 + float(ri) * 1.6, 0.0)
		urb.material_override = _make_unshaded_mat(Color(0.72, 0.96, 1.0, 0.36 if ri == 1 else 0.22))
		_uranus_tilted_rings.add_child(urb)

	var u_rib_mat := _make_unshaded_mat(Color(0.78, 0.98, 1.0, 0.34))
	for i in range(8):
		var is_upper := (i < 4)
		var ur := MeshInstance3D.new()
		var urbox := BoxMesh.new()
		urbox.size = Vector3(_rng.randf_range(5.0, 8.0), 0.055, 0.04)
		ur.mesh = urbox
		ur.material_override = u_rib_mat
		ur.rotation.z = 0.42 if is_upper else -0.42
		ur.position = Vector3(_rng.randf_range(-20.0, 24.0), _rng.randf_range(1.5, 5.0) if is_upper else _rng.randf_range(-4.0, -0.8), _rng.randf_range(-2.5, 2.0))
		_uranus_vista.add_child(ur)
		_uranus_crosswind_ribbons.append({
			"node": ur,
			"vx": -11.5 if is_upper else 10.5,
			"vy": -4.6 if is_upper else 4.2,
		})

	# --- ACT III CH. 8B: NEPTUNE VISTA (Deep Cobalt Twilight + White Companion Cirrus + Supersonic Jets) ---
	_neptune_vista = Node3D.new()
	_neptune_vista.name = "NeptuneVista"
	_neptune_vista.visible = false
	_space_world.add_child(_neptune_vista)

	var n_floor := MeshInstance3D.new()
	var nfp := PlaneMesh.new()
	nfp.size = Vector2(240.0, 110.0)
	n_floor.mesh = nfp
	n_floor.position = Vector3(0.0, -6.22, -32.0)
	n_floor.material_override = _make_unshaded_mat(Color(0.04, 0.10, 0.34))
	_neptune_vista.add_child(n_floor)

	var nep_specs := [
		{"z": -40.0, "y": -6.14, "amp": 4.8, "freq": 0.15, "speed": 0.12, "col": Color(0.06, 0.16, 0.48)},
		{"z": -16.0, "y": -6.10, "amp": 3.0, "freq": 0.24, "speed": 0.32, "col": Color(0.14, 0.34, 0.80)},
	]
	for nspec in nep_specs:
		var nmesh := _build_wave_strip_mesh(tile_w, float(nspec["amp"]), float(nspec["freq"]))
		var nmat := _make_unshaded_mat(nspec["col"])
		nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var ntiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(nspec["y"]), float(nspec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = nmesh
			mi.material_override = nmat
			holder.add_child(mi)
			_neptune_vista.add_child(holder)
			ntiles.append(holder)
		_neptune_layers.append({"tiles": ntiles, "width": tile_w, "speed": float(nspec["speed"])})

	var cirrus_mat := _make_unshaded_mat(Color(0.92, 0.97, 1.0, 0.72))
	for i in range(6):
		var cnode := Node3D.new()
		cnode.position = Vector3(-30.0 + float(i) * 13.0, _rng.randf_range(3.2, 6.2), _rng.randf_range(-38.0, -24.0))
		var cm := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(_rng.randf_range(8.5, 14.0), 0.38, 0.2)
		cm.mesh = cbox
		cm.material_override = cirrus_mat
		cnode.add_child(cm)
		_neptune_vista.add_child(cnode)
		_neptune_cirrus_clouds.append(cnode)

	var n_jet_mat := _make_unshaded_mat(Color(0.54, 0.86, 1.0, 0.42))
	for i in range(10):
		var nr := MeshInstance3D.new()
		var nbox := BoxMesh.new()
		nbox.size = Vector3(_rng.randf_range(6.8, 10.5), 0.055, 0.04)
		nr.mesh = nbox
		nr.material_override = n_jet_mat
		nr.position = Vector3(_rng.randf_range(-20.0, 26.0), _rng.randf_range(-3.8, 4.8), _rng.randf_range(-3.0, 2.5))
		_neptune_vista.add_child(nr)
		_neptune_supersonic_ribbons.append(nr)

	# --- ACT III FINALE: IASA-VOYAGER STAR-SKIFF WITH GOLDEN PLAQUE ---
	_voyager_skiff = _build_voyager_skiff()
	_voyager_skiff.visible = false
	_space_world.add_child(_voyager_skiff)

	# --- ACT IV CH. 9: HELIOPAUSE & OORT CLOUD ---
	_heliopause_vista = Node3D.new()
	_heliopause_vista.name = "HeliopauseVista"
	_heliopause_vista.visible = false
	_space_world.add_child(_heliopause_vista)
	var oort_mat := _make_flat_toon_mat(Color(0.36, 0.48, 0.68), 0.55)
	for i in range(10):
		var ice := MeshInstance3D.new()
		var ibox := BoxMesh.new()
		ibox.size = Vector3(_rng.randf_range(1.2, 3.2), _rng.randf_range(1.0, 2.8), _rng.randf_range(1.2, 2.8))
		ice.mesh = ibox
		ice.material_override = oort_mat
		ice.position = Vector3(-28.0 + float(i) * 6.5, _rng.randf_range(-5.0, 4.8), _rng.randf_range(-28.0, -14.0))
		ice.rotation = Vector3(_rng.randf() * 0.8, _rng.randf() * 0.8, _rng.randf() * 0.8)
		_heliopause_vista.add_child(ice)

	# --- ACT IV CH. 10: PROXIMA CENTAURI B (CRIMSON DESERT & FROZEN GLACIERS) ---
	_proxima_vista = Node3D.new()
	_proxima_vista.name = "ProximaVista"
	_proxima_vista.visible = false
	_space_world.add_child(_proxima_vista)
	var p_desert_mat := _make_unshaded_mat(Color(0.56, 0.18, 0.12))
	p_desert_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var p_ice_mat := _make_unshaded_mat(Color(0.46, 0.66, 0.90))
	p_ice_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var p_ridge_mesh := _build_ridge_mesh(96.0, 4.6, 0.15)
	var p_desert := MeshInstance3D.new()
	p_desert.mesh = p_ridge_mesh
	p_desert.material_override = p_desert_mat
	p_desert.position = Vector3(0.0, -6.2, -22.0)
	_proxima_vista.add_child(p_desert)
	var p_glacier := MeshInstance3D.new()
	p_glacier.mesh = p_ridge_mesh
	p_glacier.material_override = p_ice_mat
	p_glacier.position = Vector3(0.0, 10.8, -26.0)
	p_glacier.rotation.z = PI
	_proxima_vista.add_child(p_glacier)

	# --- ACT V CH. 11–12: ACCRETION SPIRAL & PHOTON SPHERE ---
	_singularity_vista = Node3D.new()
	_singularity_vista.name = "SingularityVista"
	_singularity_vista.visible = false
	_space_world.add_child(_singularity_vista)
	var gold_jet_mat := _make_unshaded_mat(Color(1.0, 0.72, 0.24, 0.44))
	var violet_jet_mat := _make_unshaded_mat(Color(0.68, 0.36, 1.0, 0.40))
	for i in range(10):
		var rib := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(_rng.randf_range(5.5, 11.0), 0.14, 0.12)
		rib.mesh = rbox
		rib.material_override = gold_jet_mat if i % 2 == 0 else violet_jet_mat
		rib.position = Vector3(-24.0 + float(i) * 5.6, _rng.randf_range(-4.4, 4.8), _rng.randf_range(-20.0, -8.0))
		rib.rotation.z = -0.18 if i % 2 == 0 else 0.14
		_singularity_vista.add_child(rib)

	# --- GRAND FINALE: PALE BLUE DOT (EARTH) ---
	_pale_blue_dot = MeshInstance3D.new()
	_pale_blue_dot.name = "PaleBlueDot"
	var pbd_sph := SphereMesh.new()
	pbd_sph.radius = 1.65
	pbd_sph.height = 3.30
	_pale_blue_dot.mesh = pbd_sph
	var pbd_mat := _make_unshaded_mat(Color(0.28, 0.68, 1.0))
	_pale_blue_dot.material_override = pbd_mat
	_pale_blue_dot.visible = false
	_space_world.add_child(_pale_blue_dot)

	for i in range(12):
		var cluster := Node3D.new()
		cluster.position = Vector3(-32.0 + float(i) * 6.4, _rng.randf_range(-4.8, 5.4), _rng.randf_range(-20.0, -7.5))
		var cmat := _make_unshaded_mat(Color(1.0, 0.92, 0.82, 0.72))
		for p in range(3):
			var puff := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = _rng.randf_range(1.6, 2.8)
			sph.height = sph.radius * 1.1
			puff.mesh = sph
			puff.position = Vector3(float(p - 1) * 1.8, _rng.randf_range(-0.3, 0.4), 0.0)
			puff.scale = Vector3(1.5, 0.65, 0.9)
			puff.material_override = cmat
			cluster.add_child(puff)
		_space_world.add_child(cluster)
		_space_clouds.append(cluster)

	for i in range(6):
		var rib := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(6.5, 0.06, 0.06)
		rib.mesh = box
		rib.material_override = _make_unshaded_mat(Color(1.0, 1.0, 1.0, 0.22))
		rib.position = Vector3(_rng.randf_range(-16.0, 22.0), -3.2 + float(i) * 1.4, -2.5)
		_space_world.add_child(rib)
		_wind_ribbons.append(rib)

	_lunar_launchpad = Node3D.new()
	_lunar_launchpad.position = Vector3(0.0, -3.0, 0.0)
	_lunar_launchpad.visible = false
	add_child(_lunar_launchpad)
	var pad := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 1.6
	pcyl.bottom_radius = 2.0
	pcyl.height = 0.35
	pad.mesh = pcyl
	pad.material_override = _make_flat_toon_mat(Color(0.55, 0.58, 0.64), 0.3)
	_lunar_launchpad.add_child(pad)


func _build_ghost_trajectory_arc() -> void:
	_ghost_mm = MultiMesh.new()
	_ghost_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ghost_mm.use_colors = true
	_ghost_mm.instance_count = GHOST_DOT_COUNT
	var sph := SphereMesh.new()
	sph.radius = 0.095
	sph.height = 0.19
	sph.radial_segments = 8
	sph.rings = 4
	_ghost_mm.mesh = sph
	_ghost_mm_inst = MultiMeshInstance3D.new()
	_ghost_mm_inst.name = "GhostTrajectoryArc"
	_ghost_mm_inst.multimesh = _ghost_mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	_ghost_mm_inst.material_override = mat
	_ghost_mm_inst.visible = false
	add_child(_ghost_mm_inst)


func _update_ghost_trajectory_arc() -> void:
	# Strictly hidden throughout Act I (zero equipment / zero HUD)
	if GameState.is_act_one(current_planet_id):
		_set_ghost_arc_visible(false)
		return
	var enabled := GameState.ghost_arc_enabled and is_running_stage and bird.is_gameplay_active
	if not enabled:
		_set_ghost_arc_visible(false)
		return
	_ghost_mm_inst.visible = true
	# ~0.43s predictive trajectory arc (12 dots * 0.036s, single MultiMesh draw call)
	var pts := bird.predict_trajectory_points(GHOST_DOT_COUNT, 0.036)
	var count := mini(pts.size(), GHOST_DOT_COUNT)
	for i in range(GHOST_DOT_COUNT):
		if i == 0 or i >= count:
			_ghost_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
			_ghost_mm.set_instance_color(i, Color(0.52, 0.96, 1.0, 0.0))
		else:
			var t := float(i) / float(GHOST_DOT_COUNT - 1)
			var sc := lerpf(0.72, 0.28, t)
			_ghost_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), pts[i]))
			_ghost_mm.set_instance_color(i, Color(0.52, 0.96, 1.0, lerpf(0.24, 0.04, t)))


func _set_ghost_arc_visible(vis: bool) -> void:
	if _ghost_mm_inst:
		_ghost_mm_inst.visible = vis


func _emit_visor_overlay() -> void:
	if camera == null or bird == null:
		return
	var bird_world := bird.global_position
	var bird_scr := camera.unproject_position(bird_world) if not camera.is_position_behind(bird_world) else Vector2(-999.0, -999.0)
	var near_obs: Array[Dictionary] = []
	for ob in _obstacles:
		var ox: float = float(ob["x"])
		if ox > bird_world.x - 0.5 and ox < bird_world.x + 15.0:
			var gy: float = float(ob["gap_y"])
			var hg: float = float(ob["half_gap"])
			var top_w := Vector3(ox, gy + hg, 0.0)
			var bot_w := Vector3(ox, gy - hg, 0.0)
			if not camera.is_position_behind(top_w) and not camera.is_position_behind(bot_w):
				near_obs.append({
					"top": camera.unproject_position(top_w),
					"bot": camera.unproject_position(bot_w),
				})
			if near_obs.size() >= 2:
				break
	var payload := {
		"bird_screen": bird_scr,
		"near_obstacles": near_obs,
		"in_boss": in_boss_phase,
	}
	if in_boss_phase and boss:
		var bdata := boss.collect_visor_overlay_data(camera)
		for k in bdata.keys():
			payload[k] = bdata[k]
	visor_overlay_updated.emit(payload)


func _update_coastal_parallax(delta: float) -> void:
	var scroll_base := maxf(bird.velocity.x, 3.0) if is_running_stage else (0.0 if cinema.mode == CinemaDirector.Mode.IASA_WINDOW_SLAM else 2.2)
	bird.effective_scroll_speed = scroll_base
	for layer in _hill_layers:
		_scroll_tile_chain(layer["tiles"], float(layer["width"]), scroll_base * float(layer["speed"]), delta)
	for wl in _wave_layers:
		var wtiles: Array = wl["tiles"]
		var ww: float = float(wl["width"])
		var wspd: float = float(wl["speed"])
		var base_y: float = float(wl["base_y"])
		var ph: float = float(wl["phase"])
		var bob := sin(_anim_time * 1.9 + ph) * 0.07
		_scroll_tile_chain(wtiles, ww, scroll_base * wspd, delta)
		for tile in wtiles:
			tile.position.y = base_y + bob
	for i in range(_ocean_shimmer_bars.size()):
		var sb := _ocean_shimmer_bars[i]
		sb.scale.x = 1.0 + sin(_anim_time * 1.6 + float(i) * 0.9) * 0.08
	for cn in _coastal_clouds:
		cn.position.x -= scroll_base * (0.14 if current_planet_id == "earth_gale" else 0.05) * delta
		if cn.position.x < -46.0:
			cn.position.x += 92.0
	for br in _breeze_ribbons:
		br.position.x -= (scroll_base * 0.85 + 3.0) * delta
		if br.position.x < -24.0:
			br.position.x += 50.0
	for fw in _fg_mist_wisps:
		fw.position.x -= (scroll_base * 1.25 + 2.4) * delta
		if fw.position.x < -28.0:
			fw.position.x += 58.0
	if _storm_fx_root and _storm_fx_root.visible:
		for g in _gust_ribbons:
			g.position.x -= 22.0 * delta
			if g.position.x < -24.0:
				g.position.x += 52.0


func _apply_coastal_palette(is_gale: bool) -> void:
	if _sea_mat:
		_sea_mat.albedo_color = Color(0.03, 0.16, 0.25) if is_gale else Color(0.08, 0.45, 0.68)
	if _horizon_mat:
		_horizon_mat.albedo_color = Color(0.32, 0.62, 0.72, 0.42) if is_gale else Color(1.0, 0.86, 0.64, 0.58)
	if _coastal_cloud_mat:
		_coastal_cloud_mat.albedo_color = Color(0.14, 0.28, 0.44, 0.92) if is_gale else Color(1.0, 0.97, 0.92, 0.90)
	if _mist_wisp_mat:
		_mist_wisp_mat.albedo_color = Color(0.55, 0.88, 0.96, 0.22) if is_gale else Color(1.0, 0.96, 0.90, 0.14)
	if _archipelago_mat:
		_archipelago_mat.albedo_color = Color(0.09, 0.15, 0.28) if is_gale else Color(0.49, 0.65, 0.84)
	if _archipelago_crest_mat:
		_archipelago_crest_mat.albedo_color = Color(0.16, 0.30, 0.44, 0.70) if is_gale else Color(0.68, 0.80, 0.94, 0.72)
	if _peninsula_mat:
		_peninsula_mat.albedo_color = Color(0.08, 0.26, 0.32) if is_gale else Color(0.18, 0.58, 0.46)
	if _peninsula_cliff_mat:
		_peninsula_cliff_mat.albedo_color = Color(0.15, 0.24, 0.36) if is_gale else Color(0.84, 0.66, 0.46)

	var gale_waves := [Color(0.05, 0.22, 0.34), Color(0.07, 0.28, 0.40), Color(0.09, 0.34, 0.46)]
	var sun_waves := [Color(0.12, 0.54, 0.76), Color(0.15, 0.62, 0.82), Color(0.18, 0.68, 0.86)]
	for i in range(_wave_layers.size()):
		var wmat := _wave_layers[i].get("wmat") as StandardMaterial3D
		var fmat := _wave_layers[i].get("fmat") as StandardMaterial3D
		if wmat:
			wmat.albedo_color = gale_waves[i] if is_gale else sun_waves[i]
		if fmat:
			fmat.albedo_color = Color(0.48, 0.82, 0.90, 0.68) if is_gale else Color(0.94, 0.99, 1.0, 0.72)

	if _storm_fx_root:
		_storm_fx_root.visible = is_gale
	if _rain_particles:
		_rain_particles.emitting = is_gale


func _start_iasa_window_slam_sequence(fac_pos: Vector3) -> void:
	is_running_stage = false
	_clear_obstacles_only()
	cinema.play_iasa_window_slam(fac_pos)


func _start_ice_giant_orbital_skim() -> void:
	is_running_stage = false
	_carried_chapter_score = score
	_clear_dynamic_objects()
	GameState.mark_planet_completed("uranus", score)
	GameState.unlock_logbook("neptune")
	var nep := PlanetsData.get_planet("neptune")
	apply_planet_environment("neptune")
	if _neptune_vista:
		_neptune_vista.visible = false
	if world_env and world_env.environment and world_env.environment.sky and world_env.environment.sky.sky_material is ShaderMaterial:
		(world_env.environment.sky.sky_material as ShaderMaterial).set_shader_parameter("starfield_strength", 0.92)
	if _planet_mesh and _atmo_mesh:
		_planet_mesh.visible = true
		_planet_mesh.scale = Vector3.ONE * 0.34
		_planet_mesh.position = Vector3(24.0, -3.2, -40.0)
		_atmo_mesh.visible = true
		_atmo_mesh.scale = Vector3.ONE * 0.34
		_atmo_mesh.position = _planet_mesh.position
	bird.configure_for_planet(nep, GameState.get_suit_tier_for_planet("neptune"))
	AudioDirector.set_planet_soundscape("neptune")
	cinema.play_ice_giant_skim(nep)


func launch_grand_finale_epilogue() -> void:
	is_running_stage = false
	in_boss_phase = false
	_clear_dynamic_objects()
	boss.visible = false
	apply_planet_environment("photon_sphere")
	if _singularity_vista:
		_singularity_vista.visible = false
	if _planet_mesh:
		_planet_mesh.visible = false
	if _atmo_mesh:
		_atmo_mesh.visible = false
	if _coastal_sky_mat and world_env and world_env.environment and world_env.environment.sky:
		world_env.environment.sky.sky_material = _coastal_sky_mat
		_coastal_sky_mat.set_shader_parameter("zenith_color", Color(0.02, 0.04, 0.14))
		_coastal_sky_mat.set_shader_parameter("mid_sky_color", Color(0.12, 0.18, 0.36))
		_coastal_sky_mat.set_shader_parameter("horizon_color", Color(0.32, 0.54, 0.78))
		_coastal_sky_mat.set_shader_parameter("starfield_strength", 0.92)
		_coastal_sky_mat.set_shader_parameter("sun_disc_radius", 0.028)
		_coastal_sky_mat.set_shader_parameter("mist_strength", 0.0)
	if _pale_blue_dot:
		_pale_blue_dot.visible = true
		_pale_blue_dot.position = Vector3(16.0, 1.4, -22.0)
	cinema.play_grand_finale_epilogue()


func _is_bird_sheltered_in_arch() -> bool:
	var bx := bird.global_position.x
	var by := bird.global_position.y
	for ob in _obstacles:
		if absf(float(ob["x"]) - bx) < 2.2 and absf(float(ob["gap_y"]) - by) < float(ob["half_gap"]) * 0.92:
			return true
	return false


func launch_act_three_finale() -> void:
	is_running_stage = false
	in_boss_phase = false
	_clear_dynamic_objects()
	boss.visible = false
	apply_planet_environment("neptune")
	if _neptune_vista:
		_neptune_vista.visible = false
	if world_env and world_env.environment and world_env.environment.sky and world_env.environment.sky.sky_material is ShaderMaterial:
		var sm := world_env.environment.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("zenith_color", Color(0.01, 0.02, 0.08))
		sm.set_shader_parameter("mid_sky_color", Color(0.02, 0.04, 0.14))
		sm.set_shader_parameter("horizon_color", Color(0.04, 0.08, 0.22))
		sm.set_shader_parameter("starfield_strength", 1.0)
		sm.set_shader_parameter("sun_disc_radius", 0.010)
	if _planet_mesh and _atmo_mesh:
		_planet_mesh.visible = true
		_planet_mesh.scale = Vector3.ONE * 0.24
		_planet_mesh.position = Vector3(-18.0, -14.0, -36.0)
		_atmo_mesh.visible = true
		_atmo_mesh.scale = Vector3.ONE * 0.24
		_atmo_mesh.position = _planet_mesh.position
	if _voyager_skiff:
		_voyager_skiff.visible = true
		_voyager_skiff.position = Vector3(16.0, 2.2, -10.0)
	cinema.play_act_three_finale_voyager(bird.global_position + Vector3(16.0, 1.2, -10.0))


func _build_voyager_skiff() -> Node3D:
	## Gleaming autonomous star-skiff (IASA-Voyager) with Golden Plaque waiting at the Solar System edge.
	var root := Node3D.new()
	var white_dish_mat := _make_flat_toon_mat(Color(0.95, 0.97, 1.0), 0.55)
	var titanium_mat := _make_flat_toon_mat(Color(0.68, 0.74, 0.82), 0.50)
	var gold_plaque_mat := _make_flat_toon_mat(Color(1.0, 0.84, 0.28), 0.65)
	gold_plaque_mat.emission = Color(1.0, 0.80, 0.22)
	gold_plaque_mat.emission_energy_multiplier = 0.75

	# High-gain parabolic dish
	var dish := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = 2.4
	dc.bottom_radius = 0.55
	dc.height = 0.65
	dc.radial_segments = 16
	dish.mesh = dc
	dish.rotation = Vector3(0.0, 0.0, 0.75)
	dish.material_override = white_dish_mat
	root.add_child(dish)

	# Decagonal bus body
	var bus := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.88
	bc.bottom_radius = 0.88
	bc.height = 0.92
	bc.radial_segments = 10
	bus.mesh = bc
	bus.position = Vector3(0.45, -0.55, 0.0)
	bus.rotation = Vector3(0.0, 0.0, 0.75)
	bus.material_override = titanium_mat
	root.add_child(bus)

	# Gleaming Golden Plaque mounted on the bus
	var plaque := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.42
	pc.bottom_radius = 0.42
	pc.height = 0.08
	pc.radial_segments = 14
	plaque.mesh = pc
	plaque.position = Vector3(0.48, -0.55, 0.92)
	plaque.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	plaque.material_override = gold_plaque_mat
	root.add_child(plaque)

	# Long magnetometer boom + RTG power boom
	var boom := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(5.2, 0.09, 0.09)
	boom.mesh = b_box
	boom.position = Vector3(2.8, -1.35, 0.0)
	boom.rotation = Vector3(0.0, 0.0, -0.25)
	boom.material_override = titanium_mat
	root.add_child(boom)

	var rtg := MeshInstance3D.new()
	var r_cyl := CylinderMesh.new()
	r_cyl.top_radius = 0.22
	r_cyl.bottom_radius = 0.26
	r_cyl.height = 1.65
	r_cyl.radial_segments = 8
	rtg.mesh = r_cyl
	rtg.position = Vector3(-0.75, -1.25, 0.45)
	rtg.rotation = Vector3(0.0, 0.0, 1.1)
	rtg.material_override = _make_flat_toon_mat(Color(0.24, 0.28, 0.36), 0.35)
	root.add_child(rtg)

	# Pulsing cyan navigation beacon at feed horn tip
	var beacon := MeshInstance3D.new()
	var bsph := SphereMesh.new()
	bsph.radius = 0.16
	bsph.height = 0.32
	beacon.mesh = bsph
	beacon.position = Vector3(-1.25, 1.15, 0.0)
	_voyager_beacon_mat = _make_unshaded_mat(Color(0.38, 0.94, 1.0))
	beacon.material_override = _voyager_beacon_mat
	root.add_child(beacon)
	return root


func _build_olympus_mons_mesh(width: float, peak_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [
		Vector2(-width * 0.5, -0.5),
		Vector2(-width * 0.26, peak_h * 0.42),
		Vector2(-width * 0.10, peak_h * 0.88),
		Vector2(-width * 0.04, peak_h),
		Vector2(width * 0.05, peak_h * 0.96),
		Vector2(width * 0.12, peak_h * 0.84),
		Vector2(width * 0.30, peak_h * 0.38),
		Vector2(width * 0.5, -0.5),
	]
	for i in range(pts.size() - 1):
		var b0 := Vector3(pts[i].x, -0.5, 0.0)
		var b1 := Vector3(pts[i + 1].x, -0.5, 0.0)
		var t0 := Vector3(pts[i].x, pts[i].y, 0.0)
		var t1 := Vector3(pts[i + 1].x, pts[i + 1].y, 0.0)
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(b0)
		st.add_vertex(t1)
		st.add_vertex(b1)
	return st.commit()


func _update_space_parallax(delta: float) -> void:
	var scroll := maxf(bird.velocity.x, 3.0) if is_running_stage else 1.6
	bird.effective_scroll_speed = scroll
	for layer in _lunar_layers:
		if _lunar_vista == null or not _lunar_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	for layer in _mars_layers:
		if _mars_vista == null or not _mars_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	if _mars_vista and _mars_vista.visible:
		for dr in _mars_dust_ribbons:
			if dr.visible:
				dr.position.x -= (scroll * 1.4 + 9.0) * delta
				if dr.position.x < -24.0:
					dr.position.x = 26.0
	for layer in _venus_cloud_layers:
		if _venus_vista == null or not _venus_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	if _galilean_moons and _galilean_moons.visible:
		_galilean_moons.rotation.y += delta * 0.14
	for layer in _jupiter_layers:
		if _jupiter_vista == null or not _jupiter_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	if _jupiter_vista and _jupiter_vista.visible:
		for jr_entry in _jupiter_jet_ribbons:
			var jr: MeshInstance3D = jr_entry.get("node")
			if is_instance_valid(jr) and jr.visible:
				var jdir: float = float(jr_entry.get("dir", 1.0))
				var jspd: float = float(jr_entry.get("spd", 15.0))
				jr.position.x += jdir * jspd * delta
				if jdir > 0.0 and jr.position.x > 26.0:
					jr.position.x = -24.0
				elif jdir < 0.0 and jr.position.x < -24.0:
					jr.position.x = 26.0
		for li in range(_jupiter_lightning_mats.size()):
			_jupiter_lightning_timers[li] -= delta
			var lmat := _jupiter_lightning_mats[li]
			if _jupiter_lightning_timers[li] <= 0.0:
				_jupiter_lightning_timers[li] = _rng.randf_range(1.8, 4.2)
				lmat.albedo_color.a = 0.62
			else:
				lmat.albedo_color.a = maxf(lmat.albedo_color.a - delta * 2.8, 0.0)
	for layer in _saturn_layers:
		if _saturn_vista == null or not _saturn_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	for layer in _uranus_layers:
		if _uranus_vista == null or not _uranus_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	if _uranus_vista and _uranus_vista.visible:
		for ur_entry in _uranus_crosswind_ribbons:
			var ur: MeshInstance3D = ur_entry.get("node")
			if is_instance_valid(ur) and ur.visible:
				ur.position.x += float(ur_entry.get("vx", -10.0)) * delta
				ur.position.y += float(ur_entry.get("vy", 0.0)) * delta
				if ur.position.x < -24.0:
					ur.position.x = 24.0
					ur.position.y = _rng.randf_range(1.2, 5.0)
				elif ur.position.x > 24.0:
					ur.position.x = -24.0
					ur.position.y = _rng.randf_range(-4.0, -0.6)
	for layer in _neptune_layers:
		if _neptune_vista == null or not _neptune_vista.visible:
			break
		_scroll_parallax_layer(layer, scroll, delta)
	if _neptune_vista and _neptune_vista.visible:
		for cn in _neptune_cirrus_clouds:
			cn.position.x -= (scroll * 0.45 + 4.5) * delta
			if cn.position.x < -42.0:
				cn.position.x = 44.0
		for nr in _neptune_supersonic_ribbons:
			if nr.visible:
				nr.position.x -= (scroll * 1.45 + 15.0) * delta
				if nr.position.x < -26.0:
					nr.position.x = 28.0
	if _voyager_skiff and _voyager_skiff.visible:
		_voyager_skiff.rotation.y = sin(_anim_time * 0.45) * 0.14
		if _voyager_beacon_mat:
			var pulse := 0.55 + 0.45 * sin(_anim_time * 5.0)
			_voyager_beacon_mat.albedo_color = Color(0.38, 0.94, 1.0) * (0.7 + pulse * 0.6)
	for cn in _space_clouds:
		if not cn.visible:
			continue
		cn.position.x -= scroll * 0.25 * delta
		if cn.position.x < -36.0:
			cn.position.x = 38.0
	for wr in _wind_ribbons:
		if not wr.visible:
			continue
		wr.position.x -= (scroll * 1.15 + 8.0) * delta
		if wr.position.x < -22.0:
			wr.position.x = 24.0


func _scroll_tile_chain(tiles: Array, chunk_width: float, speed_x: float, delta: float) -> void:
	if tiles.is_empty():
		return
	var step := speed_x * delta
	for tile in tiles:
		tile.position.x -= step
	var recycle_x := -chunk_width
	for tile in tiles:
		if tile.position.x < recycle_x:
			var max_x := -1e9
			for other in tiles:
				if other != tile and other.position.x > max_x:
					max_x = other.position.x
			if max_x > -1e8:
				tile.position.x = max_x + chunk_width
			else:
				tile.position.x += chunk_width * float(tiles.size())


func _scroll_parallax_layer(layer: Dictionary, scroll_base: float, delta: float) -> void:
	_scroll_tile_chain(layer["tiles"], float(layer["width"]), scroll_base * float(layer["speed"]), delta)


func _spawn_gust_zone(x_pos: float, strength: float) -> void:
	var half_w := 5.5
	var center_y := _rng.randf_range(-1.8, 2.6)
	var half_h := 2.45
	var root := Node3D.new()
	root.position = Vector3(x_pos, center_y, 0.0)
	add_child(root)

	var ribbons: Array[MeshInstance3D] = []
	for i in range(6):
		var rb := MeshInstance3D.new()
		rb.mesh = _act2_mesh_cache["gust_ribbon"]
		rb.material_override = _act2_mat_cache["gust_ribbon_mat"]
		rb.position = Vector3(
			_rng.randf_range(-half_w * 0.6, half_w * 0.6),
			_rng.randf_range(-half_h * 0.8, half_h * 0.8),
			_rng.randf_range(-1.4, 1.4)
		)
		root.add_child(rb)
		ribbons.append(rb)

	_gust_zones.append({
		"node": root,
		"ribbons": ribbons,
		"x": x_pos,
		"half_w": half_w,
		"y": center_y,
		"half_h": half_h,
		"strength": strength,
		"entered": false,
	})


func _update_gust_zones(delta: float) -> void:
	var bx := bird.global_position.x
	var by := bird.global_position.y
	var in_any := false
	var active_vec := Vector2.ZERO
	var active_str := 0.0

	var idx := _gust_zones.size() - 1
	while idx >= 0:
		var gz: Dictionary = _gust_zones[idx]
		var gx: float = float(gz["x"])
		var hw: float = float(gz["half_w"])
		var gy: float = float(gz["y"])
		var hh: float = float(gz["half_h"])
		var st: float = float(gz["strength"])
		var rbs: Array = gz["ribbons"]
		for rnode in rbs:
			if is_instance_valid(rnode):
				rnode.position.x -= (18.0 + st * 8.0) * delta
				if rnode.position.x < -hw:
					rnode.position.x = hw

		if absf(bx - gx) < hw and absf(by - gy) < hh:
			in_any = true
			active_str = maxf(active_str, st)
			active_vec = Vector2(-7.8 * st, sin(_anim_time * 9.0) * 2.4 * st)
			if not bool(gz["entered"]):
				gz["entered"] = true
				if bird.gyro_timer <= 0.0:
					AudioDirector.play_wind_gust_roar(st)
					cinema.add_trauma(0.42 * st)
			if bird.gyro_timer <= 0.0:
				cinema.add_trauma(delta * 0.55 * st)
		elif gx < bx - 22.0:
			var gnode: Node3D = gz["node"]
			if is_instance_valid(gnode):
				gnode.queue_free()
			_gust_zones.remove_at(idx)
		idx -= 1

	if in_any:
		bird.set_external_gust(active_vec, active_str)
		critical_crosswind_changed.emit(bird.gyro_timer <= 0.0, active_str)
	else:
		bird.set_external_gust(Vector2.ZERO, 0.0)
		critical_crosswind_changed.emit(false, 0.0)


func _init_freeplay_biome_cache() -> void:
	# Shared Gust Corridor Ribbon
	var gbox := BoxMesh.new()
	gbox.size = Vector3(3.4, 0.065, 0.04)
	_act2_mesh_cache["gust_ribbon"] = gbox
	_act2_mat_cache["gust_ribbon_mat"] = _make_unshaded_mat(Color(0.84, 0.97, 1.0, 0.56))

	# Shared Freeplay Unit Primitives
	_act2_mesh_cache["fp_box_unit"] = BoxMesh.new()
	_act2_mesh_cache["fp_cyl_8"] = _make_unit_cyl(0.5, 0.5, 8, 1.0)
	_act2_mesh_cache["fp_cone_6"] = _make_unit_cyl(0.08, 0.68, 6, 1.0)
	_act2_mesh_cache["fp_spire_4"] = _make_unit_cyl(0.18, 0.92, 4, 1.0)
	_act2_mesh_cache["fp_sail_tri"] = _make_unit_cyl(0.04, 0.72, 3, 1.0)

	# Shared Freeplay Materials across all 6 Biomes
	var fp_cols := {
		"fp_barn_red": Color(0.82, 0.22, 0.18),
		"fp_hay_gold": Color(0.94, 0.78, 0.34),
		"fp_white": Color(0.96, 0.97, 1.0),
		"fp_dark_sil": Color(0.16, 0.20, 0.28),
		"fp_basalt": Color(0.32, 0.35, 0.44),
		"fp_turf": Color(0.22, 0.72, 0.46),
		"fp_brick": Color(0.68, 0.30, 0.24),
		"fp_steel": Color(0.58, 0.66, 0.76),
		"fp_water_tower": Color(0.44, 0.72, 0.88),
		"fp_glass": Color(0.24, 0.56, 0.84),
		"fp_crane_yellow": Color(0.98, 0.76, 0.18),
		"fp_neon_cyan": Color(0.32, 0.94, 1.0),
		"fp_pine": Color(0.12, 0.42, 0.26),
		"fp_granite": Color(0.46, 0.50, 0.58),
		"fp_snow": Color(0.94, 0.97, 1.0),
		"fp_mesa": Color(0.76, 0.34, 0.20),
		"fp_ochre": Color(0.92, 0.58, 0.32),
		"fp_cactus": Color(0.22, 0.54, 0.30),
	}
	for fkey in fp_cols.keys():
		var fcol: Color = fp_cols[fkey]
		if fkey in ["fp_neon_cyan", "fp_snow"]:
			_act2_mat_cache[fkey] = _make_unshaded_mat(fcol)
		else:
			_act2_mat_cache[fkey] = _make_flat_toon_mat(fcol, 0.42)


func _build_freeplay_environment() -> void:
	_freeplay_backdrop = Node3D.new()
	_freeplay_backdrop.name = "FreeplayBackdrop"
	_freeplay_backdrop.visible = false
	add_child(_freeplay_backdrop)

	var tile_w := 96.0
	_fp_floor_mat = _make_unshaded_mat(Color(0.36, 0.58, 0.24))
	var fp_floor := MeshInstance3D.new()
	var fpl := PlaneMesh.new()
	fpl.size = Vector2(240.0, 120.0)
	fp_floor.mesh = fpl
	fp_floor.position = Vector3(0.0, -6.24, -34.0)
	fp_floor.material_override = _fp_floor_mat
	_freeplay_backdrop.add_child(fp_floor)

	_fp_bg_mat = _make_unshaded_mat(Color(0.46, 0.68, 0.52))
	_fp_bg_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fp_mid_mat = _make_unshaded_mat(Color(0.28, 0.62, 0.30))
	_fp_mid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var specs := [
		{"z": -44.0, "y": -6.2, "amp": 7.2, "freq": 0.11, "speed": 0.08, "mat": _fp_bg_mat},
		{"z": -20.0, "y": -6.2, "amp": 4.2, "freq": 0.18, "speed": 0.26, "mat": _fp_mid_mat},
	]
	for sp in specs:
		var rmesh := _build_ridge_mesh(tile_w, float(sp["amp"]), float(sp["freq"]))
		var tiles: Array[Node3D] = []
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(sp["y"]), float(sp["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = rmesh
			mi.material_override = sp["mat"]
			holder.add_child(mi)
			_freeplay_backdrop.add_child(holder)
			tiles.append(holder)
			if float(sp["z"]) > -25.0:
				_fp_mid_ridge_tiles.append(holder)
		_fp_layers.append({"tiles": tiles, "width": tile_w, "speed": float(sp["speed"])})

	# Distinct Skyscraper Silhouette Parallax Layer (visible in Skyscraper Metropolitan biome)
	_fp_city_skyline = Node3D.new()
	_fp_city_skyline.name = "FreeplayCitySkyline"
	_fp_city_skyline.position = Vector3(0.0, -16.0, -20.5)
	_fp_city_skyline.visible = false
	_freeplay_backdrop.add_child(_fp_city_skyline)
	var city_mat_a := _make_unshaded_mat(Color(0.11, 0.16, 0.30))
	var city_mat_b := _make_unshaded_mat(Color(0.16, 0.23, 0.40))
	var win_warm := _make_unshaded_mat(Color(1.0, 0.86, 0.48, 0.90))
	var win_cyan := _make_unshaded_mat(Color(0.55, 0.92, 1.0, 0.80))
	for t_idx in range(2):
		var c_holder := Node3D.new()
		c_holder.position = Vector3((float(t_idx) - 0.5) * tile_w, 0.0, 0.0)
		for bi in range(18):
			var bw := _rng.randf_range(2.4, 5.0)
			var bh := _rng.randf_range(4.6, 13.6)
			var bx := -tile_w * 0.5 + (float(bi) + 0.5) * (tile_w / 18.0) + _rng.randf_range(-0.6, 0.6)
			var bz := -1.8 if (bi % 2 == 0) else 0.4
			var bldg := MeshInstance3D.new()
			bldg.mesh = _act2_mesh_cache["fp_box_unit"]
			bldg.scale = Vector3(bw, bh, 1.4)
			bldg.position = Vector3(bx, bh * 0.5, bz)
			bldg.material_override = city_mat_a if (bi % 2 == 0) else city_mat_b
			c_holder.add_child(bldg)

			if bh >= 9.5:
				var spire := MeshInstance3D.new()
				spire.mesh = _act2_mesh_cache["fp_box_unit"]
				spire.scale = Vector3(0.18, _rng.randf_range(1.6, 3.0), 0.18)
				spire.position = Vector3(bx, bh + spire.scale.y * 0.5, bz)
				spire.material_override = city_mat_b
				c_holder.add_child(spire)

			# Small warm / cyan lit window rectangles along building facade
			var rows := clampi(int(floor(bh / 2.2)), 2, 5)
			for wr in range(rows):
				var w_strip := MeshInstance3D.new()
				w_strip.mesh = _act2_mesh_cache["fp_box_unit"]
				w_strip.scale = Vector3(bw * 0.56, 0.24, 0.08)
				w_strip.position = Vector3(bx, 1.6 + float(wr) * 1.9, bz + 0.74)
				w_strip.material_override = win_warm if ((bi + wr) % 3 != 0) else win_cyan
				c_holder.add_child(w_strip)
		_fp_city_skyline.add_child(c_holder)
		_fp_city_tiles.append(c_holder)

	_fp_cloud_mat = _make_unshaded_mat(Color(1.0, 0.98, 0.92, 0.88))
	for i in range(8):
		var cnode := Node3D.new()
		cnode.position = Vector3(-36.0 + float(i) * 10.5, _rng.randf_range(2.6, 6.2), _rng.randf_range(-46.0, -28.0))
		var puff := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = _rng.randf_range(1.6, 2.4)
		sph.height = sph.radius * 1.1
		puff.mesh = sph
		puff.scale = Vector3(2.4, 0.55, 0.55)
		puff.material_override = _fp_cloud_mat
		cnode.add_child(puff)
		_freeplay_backdrop.add_child(cnode)
		_fp_clouds.append(cnode)

	# Soft Horizon Mist Plane (blends distant hills & skyscrapers during Morning Mist / Snowfall)
	_fp_mist_mat = _make_unshaded_mat(Color(0.88, 0.93, 0.96, 0.0))
	_fp_mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fp_mist_band = MeshInstance3D.new()
	var mist_quad := QuadMesh.new()
	mist_quad.size = Vector2(180.0, 18.0)
	_fp_mist_band.mesh = mist_quad
	_fp_mist_band.position = Vector3(0.0, -0.4, -14.5)
	_fp_mist_band.material_override = _fp_mist_mat
	_fp_mist_band.visible = false
	_freeplay_backdrop.add_child(_fp_mist_band)

	# 1. Coastal Rain Particles (slanted crisp flat-vector streaks)
	_fp_rain_particles = GPUParticles3D.new()
	_fp_rain_particles.amount = 96
	_fp_rain_particles.lifetime = 0.85
	_fp_rain_particles.position = Vector3(4.0, 8.8, 1.2)
	_fp_rain_particles.emitting = false
	var fp_rproc := ParticleProcessMaterial.new()
	fp_rproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fp_rproc.emission_box_extents = Vector3(20.0, 1.2, 6.5)
	fp_rproc.direction = Vector3(-0.42, -1.0, 0.0).normalized()
	fp_rproc.spread = 4.0
	fp_rproc.initial_velocity_min = 20.0
	fp_rproc.initial_velocity_max = 26.0
	fp_rproc.gravity = Vector3(-8.0, -16.0, 0.0)
	_fp_rain_particles.process_material = fp_rproc
	var fp_rbox := BoxMesh.new()
	fp_rbox.size = Vector3(0.036, 0.86, 0.036)
	fp_rbox.material = _make_unshaded_mat(Color(0.76, 0.92, 1.0, 0.56))
	_fp_rain_particles.draw_pass_1 = fp_rbox
	_fp_rain_particles.rotation.z = -0.38
	_freeplay_backdrop.add_child(_fp_rain_particles)

	# 2. Winter Snowfall Particles (multi-depth flat-vector snowflakes)
	_fp_snow_particles = GPUParticles3D.new()
	_fp_snow_particles.amount = 88
	_fp_snow_particles.lifetime = 3.2
	_fp_snow_particles.position = Vector3(4.0, 7.6, -1.0)
	_fp_snow_particles.emitting = false
	var fp_sproc := ParticleProcessMaterial.new()
	fp_sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fp_sproc.emission_box_extents = Vector3(22.0, 2.0, 8.5)
	fp_sproc.direction = Vector3(-0.35, -1.0, 0.0).normalized()
	fp_sproc.spread = 16.0
	fp_sproc.initial_velocity_min = 2.0
	fp_sproc.initial_velocity_max = 3.6
	fp_sproc.gravity = Vector3(-0.8, -1.2, 0.0)
	fp_sproc.angular_velocity_min = -90.0
	fp_sproc.angular_velocity_max = 90.0
	_fp_snow_particles.process_material = fp_sproc
	var fp_sbox := BoxMesh.new()
	fp_sbox.size = Vector3(0.14, 0.14, 0.04)
	fp_sbox.material = _make_unshaded_mat(Color(0.96, 0.99, 1.0, 0.88))
	_fp_snow_particles.draw_pass_1 = fp_sbox
	_freeplay_backdrop.add_child(_fp_snow_particles)

	# 3. Autumn Breeze Leaves (swirling amber & crimson flat-vector leaves)
	_fp_leaf_particles = GPUParticles3D.new()
	_fp_leaf_particles.amount = 54
	_fp_leaf_particles.lifetime = 2.6
	_fp_leaf_particles.position = Vector3(9.0, 4.6, 0.5)
	_fp_leaf_particles.emitting = false
	var fp_lproc := ParticleProcessMaterial.new()
	fp_lproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fp_lproc.emission_box_extents = Vector3(14.0, 4.2, 6.0)
	fp_lproc.direction = Vector3(-1.0, -0.25, 0.0).normalized()
	fp_lproc.spread = 22.0
	fp_lproc.initial_velocity_min = 5.5
	fp_lproc.initial_velocity_max = 9.0
	fp_lproc.gravity = Vector3(-2.5, -1.2, 0.0)
	fp_lproc.angular_velocity_min = -180.0
	fp_lproc.angular_velocity_max = 180.0
	var leaf_grad := Gradient.new()
	leaf_grad.colors = PackedColorArray([Color(0.96, 0.62, 0.16, 0.94), Color(0.86, 0.24, 0.16, 0.90)])
	var leaf_ramp := GradientTexture1D.new()
	leaf_ramp.gradient = leaf_grad
	fp_lproc.color_ramp = leaf_ramp
	_fp_leaf_particles.process_material = fp_lproc
	var fp_lbox := BoxMesh.new()
	fp_lbox.size = Vector3(0.24, 0.11, 0.04)
	var fp_lmat := _make_unshaded_mat(Color(1.0, 1.0, 1.0, 0.94))
	fp_lmat.vertex_color_use_as_albedo = true
	fp_lbox.material = fp_lmat
	_fp_leaf_particles.draw_pass_1 = fp_lbox
	_freeplay_backdrop.add_child(_fp_leaf_particles)


func _apply_freeplay_palette_immediate(idx: int) -> void:
	var b: Dictionary = FREEPLAY_BIOMES[idx % FREEPLAY_BIOMES.size()]
	_fp_sky_top = b["sky_top"]
	_fp_sky_mid = b["sky_mid"]
	_fp_sky_horizon = b["sky_horizon"]
	if _fp_bg_mat:
		_fp_bg_mat.albedo_color = b["bg_col"]
	if _fp_mid_mat:
		_fp_mid_mat.albedo_color = b["mid_col"]
	if _fp_floor_mat:
		_fp_floor_mat.albedo_color = b["floor_col"]
	if _fp_cloud_mat:
		_fp_cloud_mat.albedo_color = b["cloud_col"]
	_fp_city_blend = 1.0 if idx == 3 else 0.0
	if _fp_city_skyline:
		_fp_city_skyline.visible = (_fp_city_blend > 0.01)
		_fp_city_skyline.position.y = lerpf(-16.0, -6.2, _fp_city_blend)
	for mt in _fp_mid_ridge_tiles:
		if is_instance_valid(mt):
			mt.position.y = lerpf(-6.2, -13.5, _fp_city_blend)


func _reset_freeplay_weather_fx() -> void:
	if _fp_weather_tween and _fp_weather_tween.is_valid():
		_fp_weather_tween.kill()
	if _fp_rain_particles:
		_fp_rain_particles.emitting = false
		_fp_rain_particles.restart()
	if _fp_snow_particles:
		_fp_snow_particles.emitting = false
		_fp_snow_particles.restart()
	if _fp_leaf_particles:
		_fp_leaf_particles.emitting = false
		_fp_leaf_particles.restart()
	if _fp_mist_band:
		_fp_mist_band.visible = false
	_fp_w_mist = 0.0
	_fp_w_sun_mult = 1.0
	if world_env and world_env.environment and world_env.environment.sky and world_env.environment.sky.sky_material is ShaderMaterial:
		(world_env.environment.sky.sky_material as ShaderMaterial).set_shader_parameter("mist_strength", 0.0)


func _transition_freeplay_weather(next_idx: int, instant: bool = false, emit_notice: bool = true) -> void:
	_fp_weather_idx = next_idx % FREEPLAY_WEATHERS.size()
	var w: Dictionary = FREEPLAY_WEATHERS[_fp_weather_idx]
	_fp_weather_timer = _rng.randf_range(22.0, 32.0)
	_fp_weather_obs_count = 0
	_fp_weather_obs_target = _rng.randi_range(10, 14)

	if _fp_weather_tween and _fp_weather_tween.is_valid():
		_fp_weather_tween.kill()

	var t_top: Color = w["sky_top"]
	var t_mid: Color = w["sky_mid"]
	var t_hor: Color = w["sky_horizon"]
	var t_weight := float(w["tint_weight"])
	var t_mist := float(w["mist"])
	var t_mcol: Color = w["mist_color"]
	var t_sun := float(w["sun_mult"])

	if instant:
		_fp_w_sky_top = t_top
		_fp_w_sky_mid = t_mid
		_fp_w_sky_horizon = t_hor
		_fp_w_tint_weight = t_weight
		_fp_w_mist = t_mist
		_fp_w_mist_color = t_mcol
		_fp_w_sun_mult = t_sun
	else:
		_fp_weather_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_fp_weather_tween.tween_property(self, "_fp_w_sky_top", t_top, 3.5)
		_fp_weather_tween.tween_property(self, "_fp_w_sky_mid", t_mid, 3.5)
		_fp_weather_tween.tween_property(self, "_fp_w_sky_horizon", t_hor, 3.5)
		_fp_weather_tween.tween_property(self, "_fp_w_tint_weight", t_weight, 3.5)
		_fp_weather_tween.tween_property(self, "_fp_w_mist", t_mist, 3.5)
		_fp_weather_tween.tween_property(self, "_fp_w_mist_color", t_mcol, 3.5)
		_fp_weather_tween.tween_property(self, "_fp_w_sun_mult", t_sun, 3.5)

	if _fp_rain_particles:
		_fp_rain_particles.emitting = (_fp_weather_idx == FreeplayWeather.COASTAL_RAIN)
	if _fp_snow_particles:
		_fp_snow_particles.emitting = (_fp_weather_idx == FreeplayWeather.WINTER_SNOW)
	if _fp_leaf_particles:
		_fp_leaf_particles.emitting = (_fp_weather_idx == FreeplayWeather.AUTUMN_BREEZE)

	AudioDirector.set_rain_intensity(float(w["rain_audio"]))
	AudioDirector.set_wind_override(float(w["wind_audio"]))
	if emit_notice:
		freeplay_weather_changed.emit(str(w["label"]))


func set_freeplay_weather_immediate(weather_id: int, emit_notice: bool = true) -> void:
	_transition_freeplay_weather(weather_id, true, emit_notice)
	_blend_freeplay_sky(1.0)


func set_freeplay_biome_immediate(biome_idx: int) -> void:
	_freeplay_biome_idx = biome_idx % FREEPLAY_BIOMES.size()
	_freeplay_biomes_visited[_freeplay_biome_idx] = true
	_apply_freeplay_palette_immediate(_freeplay_biome_idx)
	_blend_freeplay_sky(1.0)
	freeplay_biome_changed.emit(_freeplay_biome_idx, str(FREEPLAY_BIOMES[_freeplay_biome_idx]["name"]), 0)


func _blend_freeplay_sky(delta: float) -> void:
	var b: Dictionary = FREEPLAY_BIOMES[_freeplay_biome_idx % FREEPLAY_BIOMES.size()]
	var k := clampf(delta * 1.4, 0.0, 1.0)
	var b_top: Color = b["sky_top"]
	var b_mid: Color = b["sky_mid"]
	var b_hor: Color = b["sky_horizon"]
	_fp_sky_top = _fp_sky_top.lerp(b_top.lerp(_fp_w_sky_top, _fp_w_tint_weight), k)
	_fp_sky_mid = _fp_sky_mid.lerp(b_mid.lerp(_fp_w_sky_mid, _fp_w_tint_weight), k)
	_fp_sky_horizon = _fp_sky_horizon.lerp(b_hor.lerp(_fp_w_sky_horizon, _fp_w_tint_weight), k)
	var mist_blend := clampf(_fp_w_mist * 0.45, 0.0, 0.45)
	if _fp_bg_mat:
		var bg_t: Color = b["bg_col"]
		_fp_bg_mat.albedo_color = _fp_bg_mat.albedo_color.lerp(bg_t.lerp(_fp_w_mist_color, mist_blend), k)
	if _fp_mid_mat:
		var mid_t: Color = b["mid_col"]
		_fp_mid_mat.albedo_color = _fp_mid_mat.albedo_color.lerp(mid_t.lerp(_fp_w_mist_color, mist_blend * 0.55), k)
	if _fp_floor_mat:
		_fp_floor_mat.albedo_color = _fp_floor_mat.albedo_color.lerp(b["floor_col"], k)
	if _fp_cloud_mat:
		_fp_cloud_mat.albedo_color = _fp_cloud_mat.albedo_color.lerp(b["cloud_col"], k)
	var target_city := 1.0 if (_freeplay_biome_idx == 3) else 0.0
	_fp_city_blend = lerpf(_fp_city_blend, target_city, clampf(delta * 1.6, 0.0, 1.0))
	if _fp_city_skyline:
		_fp_city_skyline.visible = (_fp_city_blend > 0.01)
		_fp_city_skyline.position.y = lerpf(-16.0, -6.2, _fp_city_blend)
	for mt in _fp_mid_ridge_tiles:
		if is_instance_valid(mt):
			mt.position.y = lerpf(-6.2, -13.5, _fp_city_blend)
	if _fp_mist_band and _fp_mist_mat:
		_fp_mist_band.visible = (_fp_w_mist > 0.02)
		_fp_mist_mat.albedo_color = Color(_fp_w_mist_color.r, _fp_w_mist_color.g, _fp_w_mist_color.b, clampf(_fp_w_mist * 0.44, 0.0, 0.44))
	if sun_light:
		sun_light.light_energy = 1.9 * _fp_w_sun_mult
	var env := world_env.environment
	if env and env.sky and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("zenith_color", _fp_sky_top)
		sm.set_shader_parameter("mid_sky_color", _fp_sky_mid)
		sm.set_shader_parameter("horizon_color", _fp_sky_horizon)
		sm.set_shader_parameter("ground_color", _fp_floor_mat.albedo_color if _fp_floor_mat else Color(0.2, 0.4, 0.2))
		sm.set_shader_parameter("mist_strength", _fp_w_mist)
		sm.set_shader_parameter("mist_color", _fp_w_mist_color)


func _update_freeplay_parallax(delta: float) -> void:
	var scroll := maxf(bird.velocity.x, 3.0) if is_running_stage else 2.2
	bird.effective_scroll_speed = scroll
	for layer in _fp_layers:
		_scroll_parallax_layer(layer, scroll, delta)
	if _fp_city_skyline and _fp_city_skyline.visible:
		_scroll_tile_chain(_fp_city_tiles, 96.0, scroll * 0.26, delta)
	for cn in _fp_clouds:
		cn.position.x -= scroll * 0.08 * delta
		if cn.position.x < -46.0:
			cn.position.x += 92.0


func _spawn_freeplay_obstacle(x_pos: float, biome_idx: int) -> void:
	var gap_h := 4.4
	var gap_y := _rng.randf_range(-1.8, 2.3)
	var half_gap := gap_h * 0.5
	var floor_y := -6.2
	var bot_h := maxf((gap_y - half_gap) - floor_y, 1.8)
	var top_bot_y := gap_y + half_gap
	var top_h := maxf(8.5 - top_bot_y, 1.8)

	var bot_root: Node3D
	var top_root: Node3D
	match biome_idx % 6:
		0:
			bot_root = _make_fp_rural_obstacle(bot_h, false)
			top_root = _make_fp_rural_obstacle(top_h, true)
		1:
			bot_root = _make_fp_coastal_obstacle(bot_h, false)
			top_root = _make_fp_coastal_obstacle(top_h, true)
		2:
			bot_root = _make_fp_suburban_obstacle(bot_h, false)
			top_root = _make_fp_suburban_obstacle(top_h, true)
		3:
			bot_root = _make_fp_metro_obstacle(bot_h, false)
			top_root = _make_fp_metro_obstacle(top_h, true)
		4:
			bot_root = _make_fp_forest_obstacle(bot_h, false)
			top_root = _make_fp_forest_obstacle(top_h, true)
		_:
			bot_root = _make_fp_desert_obstacle(bot_h, false)
			top_root = _make_fp_desert_obstacle(top_h, true)

	bot_root.position = Vector3(x_pos, floor_y + bot_h * 0.5, 0.0)
	add_child(bot_root)
	top_root.position = Vector3(x_pos, top_bot_y + top_h * 0.5, 0.0)
	add_child(top_root)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_root,
		"bot": bot_root,
		"guide": null,
		"scored": false,
	})


func _make_fp_rural_obstacle(height: float, inverted: bool) -> Node3D:
	## Biome 1: Red barn / hay bales / farm windmill tower
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _act2_mesh_cache["fp_box_unit"]
	body.scale = Vector3(1.55, height * 0.78, 1.35)
	body.position = Vector3(0.0, (height * 0.11) if inverted else (-height * 0.11), 0.0)
	body.material_override = _act2_mat_cache["fp_barn_red" if not inverted else "fp_hay_gold"]
	root.add_child(body)

	var cap := MeshInstance3D.new()
	cap.mesh = _act2_mesh_cache["fp_cone_6"]
	cap.scale = Vector3(1.5, height * 0.28, 1.4)
	cap.position = Vector3(0.0, (-height * 0.38) if inverted else (height * 0.38), 0.0)
	if inverted:
		cap.rotation.z = PI
	cap.material_override = _act2_mat_cache["fp_white"]
	root.add_child(cap)
	return root


func _make_fp_coastal_obstacle(height: float, inverted: bool) -> Node3D:
	## Biome 2: Sea cliff + white/red lighthouse or sailboat silhouette
	var root := Node3D.new()
	var cliff := MeshInstance3D.new()
	cliff.mesh = _act2_mesh_cache["fp_cyl_8"]
	cliff.scale = Vector3(1.65, height * 0.85, 1.5)
	cliff.material_override = _act2_mat_cache["fp_basalt" if not inverted else "fp_white"]
	root.add_child(cliff)

	var top_p := MeshInstance3D.new()
	top_p.mesh = _act2_mesh_cache["fp_sail_tri" if inverted else "fp_cone_6"]
	top_p.scale = Vector3(1.3, height * 0.25, 1.3)
	top_p.position = Vector3(0.0, (-height * 0.42) if inverted else (height * 0.42), 0.0)
	if inverted:
		top_p.rotation.z = PI
	top_p.material_override = _act2_mat_cache["fp_turf" if not inverted else "fp_barn_red"]
	root.add_child(top_p)
	return root


func _make_fp_suburban_obstacle(height: float, inverted: bool) -> Node3D:
	## Biome 3: Water tower / brick factory smokestack & industrial steel
	var root := Node3D.new()
	var stack := MeshInstance3D.new()
	stack.mesh = _act2_mesh_cache["fp_cyl_8"]
	stack.scale = Vector3(1.35, height * 0.72, 1.35)
	stack.position = Vector3(0.0, (height * 0.14) if inverted else (-height * 0.14), 0.0)
	stack.material_override = _act2_mat_cache["fp_brick" if not inverted else "fp_steel"]
	root.add_child(stack)

	var tank := MeshInstance3D.new()
	tank.mesh = _act2_mesh_cache["fp_cyl_8"]
	tank.scale = Vector3(1.95, height * 0.30, 1.95)
	tank.position = Vector3(0.0, (-height * 0.35) if inverted else (height * 0.35), 0.0)
	tank.material_override = _act2_mat_cache["fp_water_tower"]
	root.add_child(tank)
	return root


func _make_fp_metro_obstacle(height: float, inverted: bool) -> Node3D:
	## Biome 4: Glass skyscraper with glowing neon trim & crane jib
	var root := Node3D.new()
	var tower := MeshInstance3D.new()
	tower.mesh = _act2_mesh_cache["fp_box_unit"]
	tower.scale = Vector3(1.52, height, 1.42)
	tower.material_override = _act2_mat_cache["fp_glass"]
	root.add_child(tower)

	var neon := MeshInstance3D.new()
	neon.mesh = _act2_mesh_cache["fp_box_unit"]
	neon.scale = Vector3(1.62, 0.22, 1.50)
	neon.position = Vector3(0.0, (-height * 0.44) if inverted else (height * 0.44), 0.0)
	neon.material_override = _act2_mat_cache["fp_neon_cyan" if not inverted else "fp_crane_yellow"]
	root.add_child(neon)
	return root


func _make_fp_forest_obstacle(height: float, inverted: bool) -> Node3D:
	## Biome 5: Conifer pine tree spires & snow-capped alpine granite peaks
	var root := Node3D.new()
	var peak := MeshInstance3D.new()
	peak.mesh = _act2_mesh_cache["fp_cone_6"]
	peak.scale = Vector3(1.85, height, 1.75)
	if inverted:
		peak.rotation.z = PI
	peak.material_override = _act2_mat_cache["fp_pine" if not inverted else "fp_granite"]
	root.add_child(peak)

	var snow := MeshInstance3D.new()
	snow.mesh = _act2_mesh_cache["fp_cone_6"]
	snow.scale = Vector3(0.95, height * 0.32, 0.95)
	snow.position = Vector3(0.0, (-height * 0.34) if inverted else (height * 0.34), 0.0)
	if inverted:
		snow.rotation.z = PI
	snow.material_override = _act2_mat_cache["fp_snow"]
	root.add_child(snow)
	return root


func _make_fp_desert_obstacle(height: float, inverted: bool) -> Node3D:
	## Biome 6: Layered red-sandstone mesas & desert saguaro silhouettes
	var root := Node3D.new()
	var mesa := MeshInstance3D.new()
	mesa.mesh = _act2_mesh_cache["fp_spire_4"]
	mesa.scale = Vector3(1.65, height * 0.88, 1.55)
	if inverted:
		mesa.rotation.z = PI
	mesa.material_override = _act2_mat_cache["fp_mesa"]
	root.add_child(mesa)

	var cap := MeshInstance3D.new()
	cap.mesh = _act2_mesh_cache["fp_box_unit"]
	cap.scale = Vector3(1.42, 0.28, 1.32)
	cap.position = Vector3(0.0, (-height * 0.44) if inverted else (height * 0.44), 0.0)
	cap.material_override = _act2_mat_cache["fp_ochre" if not inverted else "fp_cactus"]
	root.add_child(cap)
	return root


func _make_flat_toon_mat(col: Color, rim_amt: float = 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 1.0
	m.metallic = 0.0
	m.rim_enabled = true
	m.rim = rim_amt
	m.rim_tint = 0.2
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.22
	return m


func _make_unshaded_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _clear_obstacles_only() -> void:
	for ob in _obstacles:
		for key in ["top", "bot", "guide"]:
			if ob[key] != null and is_instance_valid(ob[key]):
				ob[key].queue_free()
	_obstacles.clear()
	for gz in _gust_zones:
		var gnode: Node3D = gz.get("node")
		if gnode != null and is_instance_valid(gnode):
			gnode.queue_free()
	_gust_zones.clear()
	if bird:
		bird.set_external_gust(Vector2.ZERO, 0.0)
	critical_crosswind_changed.emit(false, 0.0)
	_blinking_beacons.clear()
	_turbine_rotors = _turbine_rotors.filter(func(r): return is_instance_valid(r) and r.is_inside_tree() and (_coastal_world.is_ancestor_of(r) or (_freeplay_backdrop != null and _freeplay_backdrop.is_ancestor_of(r))))


func _clear_dynamic_objects() -> void:
	_clear_obstacles_only()
	for pu in _powerups:
		if is_instance_valid(pu["node"]):
			pu["node"].queue_free()
	_powerups.clear()
	for fr in _finale_rings:
		if is_instance_valid(fr["node"]):
			fr["node"].queue_free()
	_finale_rings.clear()
