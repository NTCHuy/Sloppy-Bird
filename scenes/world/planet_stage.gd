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
signal score_changed(score: int)

const PlanetsData = preload("res://data/planets.gd")
const PLANET_SHADER = preload("res://shaders/stylized_planet.gdshader")
const ATMO_SHADER = preload("res://shaders/atmosphere.gdshader")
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
var _finale_spawned: bool = false
var _rng := RandomNumberGenerator.new()

# Coastal Cliffs / Stratospheric Gale (Earth Act I) flat-vector 3D backdrop
var _coastal_world: Node3D
var _sea_mat: StandardMaterial3D
var _horizon_mat: StandardMaterial3D
var _coastal_cloud_mat: StandardMaterial3D
var _hill_layers: Array[Dictionary] = []
var _coastal_clouds: Array[Node3D] = []
var _breeze_ribbons: Array[MeshInstance3D] = []
var _turbine_rotors: Array[Node3D] = []

# Chapter 2 Storm FX & IASA Facility Setpiece
var _storm_fx_root: Node3D
var _rain_particles: GPUParticles3D
var _gust_ribbons: Array[MeshInstance3D] = []
var _distant_iasa_silhouette: Node3D
var _iasa_facility: Node3D
var _iasa_refs: Dictionary = {}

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

# Gameplay entities
var _obstacles: Array[Dictionary] = []
var _powerups: Array[Dictionary] = []
var _finale_rings: Array[Dictionary] = []
var _ghost_dots: Array[MeshInstance3D] = []


func _ready() -> void:
	_rng.randomize()
	bird = BIRD_SCENE.instantiate() as SloppyBird
	bird.name = "SloppyBird"
	add_child(bird)

	boss = BossEntity.new()
	boss.name = "BossEntity"
	boss.visible = false
	add_child(boss)

	_build_coastal_cliffs_environment()
	_build_iasa_facility()
	_build_space_planetary_environment()
	_build_ghost_trajectory_arc()

	cinema.setup(camera, bird)
	cinema.cutscene_finished.connect(_on_cutscene_finished)
	bird.bird_defeated.connect(_on_bird_defeated)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.ring_resonated.connect(_on_boss_ring_resonated)
	boss.boss_calmed.connect(_on_boss_calmed)

	start_title_backdrop()


func start_title_backdrop() -> void:
	is_running_stage = false
	in_boss_phase = false
	_clear_dynamic_objects()
	boss.visible = false
	if _iasa_facility:
		_iasa_facility.visible = false
	apply_planet_environment("earth")
	bird.configure_for_planet(PlanetsData.get_planet("earth"), 0)
	AudioDirector.set_rain_intensity(0.0)
	AudioDirector.set_airspeed(0.0, true)
	cinema.set_title_orbit()


func launch_planet(planet_id: String, mode: GameState.LaunchMode) -> void:
	current_planet_id = planet_id
	current_planet = PlanetsData.get_planet(planet_id)
	is_running_stage = false
	in_boss_phase = false
	_finale_spawned = false
	GameState.checkpoint_at_boss = (mode == GameState.LaunchMode.BOSS_ENCOUNTER)
	score = 0
	score_changed.emit(score)
	_clear_dynamic_objects()
	boss.visible = false
	if _iasa_facility:
		_iasa_facility.visible = false

	apply_planet_environment(planet_id)
	var suit_tier := GameState.get_suit_tier_for_planet(planet_id)
	bird.configure_for_planet(current_planet, suit_tier)
	bird.global_position = Vector3(0.0, 1.0, 0.0)
	_stage_start_x = 0.0
	_next_obstacle_x = 18.0
	_next_powerup_x = 29.0

	GameState.unlock_logbook(planet_id)
	AudioDirector.set_planet_soundscape(planet_id)

	match mode:
		GameState.LaunchMode.STORY_PROLOGUE:
			_lunar_launchpad.visible = (planet_id == "moon")
			cinema.play_prologue(current_planet)
		GameState.LaunchMode.CINEMA_IASA_SEQUENCE:
			_lunar_launchpad.visible = false
			_start_iasa_window_slam_sequence(Vector3(11.5, 0.0, 0.0))
		GameState.LaunchMode.CINEMA_REENTRY:
			_lunar_launchpad.visible = false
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
			if GameState.is_act_one(planet_id) or planet_id == "moon":
				cinema.play_stage_intro(current_planet)
			else:
				cinema.play_reentry_burn(current_planet)


func retry_current_stage(from_boss_checkpoint: bool) -> void:
	if from_boss_checkpoint and bool(current_planet.get("has_boss", false)):
		launch_planet(current_planet_id, GameState.LaunchMode.BOSS_ENCOUNTER)
	else:
		launch_planet(current_planet_id, GameState.LaunchMode.PLAY_CHAPTER)


func apply_planet_environment(planet_id: String) -> void:
	current_planet_id = planet_id
	current_planet = PlanetsData.get_planet(planet_id)
	var is_coastal := planet_id in ["earth", "earth_gale"]
	var is_gale := (planet_id == "earth_gale")

	_coastal_world.visible = is_coastal
	_space_world.visible = not is_coastal

	if is_coastal:
		_apply_coastal_palette(is_gale)

	# Update Sky Gradient ShaderMaterial
	var env := world_env.environment
	if env and env.sky and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("zenith_color", current_planet.get("sky_top", Color(0.14, 0.42, 0.80)))
		sm.set_shader_parameter("mid_sky_color", current_planet.get("sky_mid", Color(0.42, 0.77, 0.90)))
		sm.set_shader_parameter("horizon_color", current_planet.get("sky_horizon", Color(1.0, 0.75, 0.48)))
		var gnd_col: Color = Color(0.04, 0.20, 0.28) if is_gale else (Color(0.11, 0.53, 0.74) if is_coastal else current_planet.get("planet_secondary", Color(0.08, 0.1, 0.16)))
		sm.set_shader_parameter("ground_color", gnd_col)
		sm.set_shader_parameter("sun_color", current_planet.get("sun_color", Color(1.0, 0.96, 0.82)))
		sm.set_shader_parameter("starfield_strength", 1.0 if bool(current_planet.get("airless", false)) else 0.0)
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
			_ring_mesh.visible = has_rings
			if has_rings:
				var tilt := deg_to_rad(float(current_planet.get("axial_tilt_deg", 26.7)))
				_ring_mesh.rotation = Vector3(0.32, 0.0, tilt * 0.45)
		if _distant_earth:
			_distant_earth.visible = (planet_id == "moon")
		if _lunar_launchpad:
			_lunar_launchpad.visible = (planet_id == "moon")

		var c_density := float(current_planet.get("cloud_density", 0.0))
		var c_col: Color = current_planet.get("cloud_color", Color(1.0, 0.94, 0.86, 0.8))
		for cn in _space_clouds:
			cn.visible = c_density > 0.05
			for child in cn.get_children():
				if child is MeshInstance3D and child.material_override is StandardMaterial3D:
					var cm := child.material_override as StandardMaterial3D
					cm.albedo_color = Color(c_col.r, c_col.g, c_col.b, clampf(c_col.a * c_density, 0.0, 0.92))
		var has_wind := not (current_planet.get("wind_shear_layers", []) as Array).is_empty()
		for wr in _wind_ribbons:
			wr.visible = has_wind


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
	# Rotate all minimalist white wind turbine blades cleanly
	var spin_spd := 4.2 if current_planet_id == "earth_gale" else 2.1
	for rotor in _turbine_rotors:
		if is_instance_valid(rotor):
			rotor.rotation.z -= delta * spin_spd

	if _coastal_world.visible:
		_coastal_world.global_position.x = bird.global_position.x
		_update_coastal_parallax(delta)
	if _space_world.visible:
		_space_world.global_position.x = bird.global_position.x
		_update_space_parallax(delta)

	if not is_running_stage:
		_set_ghost_arc_visible(false)
		AudioDirector.set_airspeed(0.0, true)
		if cinema.mode == CinemaDirector.Mode.IASA_SUITING_UP:
			if _rain_particles:
				_rain_particles.emitting = false
			var env := world_env.environment
			if env and env.sky and env.sky.sky_material is ShaderMaterial:
				var sm := env.sky.sky_material as ShaderMaterial
				var cur_h: Color = sm.get_shader_parameter("horizon_color")
				sm.set_shader_parameter("horizon_color", cur_h.lerp(Color(0.36, 0.72, 0.78), clampf(delta * 0.85, 0.0, 1.0)))
		return

	AudioDirector.set_airspeed(bird.velocity.length(), bool(current_planet.get("airless", false)))
	_update_ghost_trajectory_arc()

	if in_boss_phase:
		boss.step_boss(delta, bird)
		return

	var dist := maxf(bird.global_position.x - _stage_start_x, 0.0)
	var target_dist := float(current_planet.get("stage_distance", 165.0))
	var progress := clampf(dist / target_dist, 0.0, 1.0)
	stage_progress_changed.emit(progress, false, "", 0, 0.0)

	if dist < target_dist - 16.0:
		while _next_obstacle_x < bird.global_position.x + 30.0:
			_spawn_obstacle_pair(_next_obstacle_x)
			_next_obstacle_x += float(current_planet.get("obstacle_spacing", 12.2))
		# Act I has zero equipment / power-ups; Act II+ spawns physics power-ups
		if not GameState.is_act_one(current_planet_id) and _next_powerup_x < bird.global_position.x + 26.0:
			_spawn_powerup(_next_powerup_x)
			_next_powerup_x += _rng.randf_range(26.0, 38.0)

	_update_obstacles()
	_update_powerups(delta)

	if dist >= target_dist - 14.0 and not _finale_spawned:
		_finale_spawned = true
		if bool(current_planet.get("has_boss", false)):
			_begin_boss_encounter()
		elif str(current_planet.get("finale_type", "")) == "iasa_window_slam":
			_start_iasa_window_slam_sequence(Vector3(bird.global_position.x + 11.5, 0.0, 0.0))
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
	boss.global_position = Vector3(bird.global_position.x + 13.0, 0.4, 0.0)
	boss.configure(
		str(current_planet.get("boss_id", "dust_devil_colossus")),
		str(current_planet.get("boss_name", "Storm Boss"))
	)
	cinema.play_boss_intro(boss.boss_name, boss.global_position)


func _on_cutscene_finished(kind: String) -> void:
	match kind:
		"prologue", "stage_intro", "reentry_burn":
			cinema.enter_gameplay_lock()
			is_running_stage = true
		"boss_intro":
			cinema.enter_gameplay_lock()
			is_running_stage = true
			boss.start_encounter()
		"boss_defeat":
			boss.visible = false
			cinema.play_orbital_escape(current_planet)
		"iasa_window_slam":
			cinema.play_iasa_suiting_up(_iasa_facility.global_position, _iasa_refs)
		"iasa_suiting_up":
			GameState.mark_planet_completed("earth_gale", score)
			GameState.unlock_act_two()
			stage_cleared.emit("earth_gale", score, false)
		"orbital_escape":
			GameState.mark_planet_completed(current_planet_id, score)
			var next_id := PlanetsData.get_next_planet_id(current_planet_id)
			if next_id != "" and GameState.is_planet_unlocked(next_id):
				var next_p := PlanetsData.get_planet(next_id)
				apply_planet_environment(next_id)
				bird.configure_for_planet(next_p, GameState.get_suit_tier_for_planet(next_id))
				AudioDirector.set_planet_soundscape(next_id)
				cinema.play_interplanetary_transit(next_p)
			else:
				stage_cleared.emit(current_planet_id, score, false)
		"interplanetary_transit":
			launch_planet(current_planet_id, GameState.LaunchMode.CINEMA_REENTRY)


func _on_boss_phase_changed(phase: int, progress: float) -> void:
	stage_progress_changed.emit(1.0, true, boss.boss_name, phase, progress)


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
	cinema.trigger_shake(0.24)
	stage_failed.emit(current_planet_id, GameState.checkpoint_at_boss)


func _spawn_obstacle_pair(x_pos: float) -> void:
	var gap_h := float(current_planet.get("gap_height", 4.5))
	var gap_y := _rng.randf_range(-1.8, 2.4)
	var half_gap := gap_h * 0.5

	if current_planet_id in ["earth", "earth_gale"]:
		_spawn_earth_coastal_obstacle(x_pos, gap_y, half_gap)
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
	## Flat-vector Chapter 1 coastal landmarks: geometric sea stacks + rotating white wind turbines.
	var sea_y := -6.2
	var bot_top_y := gap_y - half_gap
	var stack_h := maxf(bot_top_y - sea_y, 1.4)
	var bot_root := _make_coastal_sea_stack(stack_h)
	bot_root.position = Vector3(x_pos, sea_y + stack_h * 0.5, 0.0)
	add_child(bot_root)

	# Upper obstacle: alternate between a high minimalist white wind turbine or geometric sky cliff arch
	var top_bot_y := gap_y + half_gap
	var top_root: Node3D
	if _rng.randf() < 0.6:
		top_root = _make_inverted_coastal_turbine(top_bot_y)
	else:
		var arch_h := maxf(8.5 - top_bot_y, 1.4)
		top_root = _make_coastal_arch_pillar(arch_h)
		top_root.position = Vector3(x_pos, top_bot_y + arch_h * 0.5, 0.0)
	if top_root.get_parent() == null:
		top_root.position.x = x_pos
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


func _make_coastal_sea_stack(height: float) -> Node3D:
	var is_gale := (current_planet_id == "earth_gale")
	var root := Node3D.new()
	var rock := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.88
	cyl.bottom_radius = 1.28
	cyl.height = height
	cyl.radial_segments = 6 # Crisp flat-vector hexagonal silhouette
	rock.mesh = cyl
	var rock_col := Color(0.18, 0.26, 0.40) if is_gale else Color(0.86, 0.62, 0.42)
	rock.material_override = _make_flat_toon_mat(rock_col, 0.35)
	root.add_child(rock)

	# Lush emerald grass cap (or stormy slate-teal cap on Gale)
	var cap := MeshInstance3D.new()
	var cap_c := CylinderMesh.new()
	cap_c.top_radius = 0.94
	cap_c.bottom_radius = 0.92
	cap_c.height = 0.32
	cap_c.radial_segments = 6
	cap.mesh = cap_c
	cap.position = Vector3(0.0, height * 0.5 - 0.14, 0.0)
	var cap_col := Color(0.14, 0.46, 0.52) if is_gale else Color(0.24, 0.72, 0.46)
	cap.material_override = _make_flat_toon_mat(cap_col, 0.45)
	root.add_child(cap)

	# Crisp white/teal sea-foam collar at ocean waterline
	var foam := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 1.38
	fc.bottom_radius = 1.44
	fc.height = 0.14
	fc.radial_segments = 10
	foam.mesh = fc
	foam.position = Vector3(0.0, -height * 0.5 + 0.08, 0.0)
	var foam_col := Color(0.55, 0.88, 0.94, 0.88) if is_gale else Color(0.95, 0.99, 1.0, 0.92)
	foam.material_override = _make_unshaded_mat(foam_col)
	root.add_child(foam)
	return root


func _make_coastal_arch_pillar(height: float) -> Node3D:
	var is_gale := (current_planet_id == "earth_gale")
	var root := Node3D.new()
	var rock := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.18
	cyl.bottom_radius = 0.82
	cyl.height = height
	cyl.radial_segments = 6
	rock.mesh = cyl
	var col := Color(0.15, 0.22, 0.36) if is_gale else Color(0.82, 0.56, 0.38)
	rock.material_override = _make_flat_toon_mat(col, 0.35)
	root.add_child(rock)
	if is_gale:
		# Blinking red aerospace perimeter beacon on upper cliff arch
		var beacon := MeshInstance3D.new()
		var bsph := SphereMesh.new()
		bsph.radius = 0.16
		bsph.height = 0.32
		beacon.mesh = bsph
		beacon.position = Vector3(0.0, -height * 0.5 + 0.16, 0.0)
		beacon.material_override = _make_unshaded_mat(Color(1.0, 0.28, 0.28))
		root.add_child(beacon)
	return root


func _make_inverted_coastal_turbine(hub_y: float) -> Node3D:
	var root := Node3D.new()
	var mast_h := maxf(8.5 - hub_y, 2.0)
	root.position = Vector3(0.0, hub_y, 0.0)

	var white_mat := _make_flat_toon_mat(Color(0.96, 0.98, 1.0), 0.45)
	var mast := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 0.28
	mcyl.bottom_radius = 0.18
	mcyl.height = mast_h
	mcyl.radial_segments = 10
	mast.mesh = mcyl
	mast.position = Vector3(0.0, mast_h * 0.5, 0.0)
	mast.material_override = white_mat
	root.add_child(mast)

	var hub := _make_wind_turbine_rotor(1.45, white_mat)
	hub.position = Vector3(0.0, 0.25, 0.24)
	root.add_child(hub)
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


func _spawn_powerup(x_pos: float) -> void:
	var kinds := ["aerogel_shield", "nanobot_patch", "gyro_stabilizer", "ion_boost"]
	var kind: String = kinds[_rng.randi_range(0, kinds.size() - 1)]
	if bird.current_hull < bird.max_hull and _rng.randf() < 0.45:
		kind = "nanobot_patch"

	var col := Color(0.45, 0.92, 1.0)
	match kind:
		"aerogel_shield":
			col = Color(0.42, 0.92, 1.0)
		"nanobot_patch":
			col = Color(0.45, 1.0, 0.62)
		"gyro_stabilizer":
			col = Color(1.0, 0.86, 0.34)
		"ion_boost":
			col = Color(0.84, 0.56, 1.0)

	var node := MeshInstance3D.new()
	var oct := SphereMesh.new()
	oct.radius = 0.44
	oct.height = 0.88
	oct.radial_segments = 8
	oct.rings = 4
	node.mesh = oct
	node.material_override = _make_unshaded_mat(col)
	var y_pos := _rng.randf_range(-2.4, 3.2)
	node.position = Vector3(x_pos, y_pos, 0.0)
	add_child(node)

	_powerups.append({
		"node": node,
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


func _update_obstacles() -> void:
	var bx := bird.global_position.x
	var by := bird.global_position.y
	var bird_r := 0.42
	var idx := _obstacles.size() - 1
	while idx >= 0:
		var ob: Dictionary = _obstacles[idx]
		var ox: float = ob["x"]
		var gy: float = ob["gap_y"]
		var hg: float = ob["half_gap"]

		if not bool(ob["scored"]) and bx > ox + 0.5:
			ob["scored"] = true
			score += 10
			score_changed.emit(score)
			AudioDirector.play_chime()

		if absf(bx - ox) < 0.80 + bird_r:
			if by + bird_r > gy + hg:
				if bird.take_damage(-1.0, false):
					cinema.trigger_shake(0.18)
			elif by - bird_r < gy - hg:
				if bird.take_damage(1.0, false):
					cinema.trigger_shake(0.18)

		if ox < bx - 16.0:
			for key in ["top", "bot", "guide"]:
				if ob[key] != null and is_instance_valid(ob[key]):
					ob[key].queue_free()
			_obstacles.remove_at(idx)
		idx -= 1


func _update_powerups(delta: float) -> void:
	var idx := _powerups.size() - 1
	while idx >= 0:
		var pu: Dictionary = _powerups[idx]
		var n: MeshInstance3D = pu["node"]
		if not is_instance_valid(n):
			_powerups.remove_at(idx)
			idx -= 1
			continue
		pu["phase"] = float(pu["phase"]) + delta * 3.0
		n.position.y = float(pu["base_y"]) + sin(float(pu["phase"])) * 0.35
		n.rotation.y += delta * 2.2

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
	_coastal_world = Node3D.new()
	_coastal_world.name = "CoastalCliffsBackdrop"
	add_child(_coastal_world)

	# 1. Flat-Shaded Ocean Plane + Distant Horizon Shimmer
	var sea := MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(220.0, 110.0)
	sea.mesh = splane
	sea.position = Vector3(0.0, -6.2, -32.0)
	_sea_mat = _make_unshaded_mat(Color(0.11, 0.53, 0.74))
	sea.material_override = _sea_mat
	_coastal_world.add_child(sea)

	var horizon_bar := MeshInstance3D.new()
	var hplane := PlaneMesh.new()
	hplane.size = Vector2(220.0, 12.0)
	horizon_bar.mesh = hplane
	horizon_bar.position = Vector3(0.0, -6.16, -68.0)
	_horizon_mat = _make_unshaded_mat(Color(0.56, 0.85, 0.90))
	horizon_bar.material_override = _horizon_mat
	_coastal_world.add_child(horizon_bar)

	# 2. Three Layered Flat-Shaded Parallax Hill Ridges (no noisy textures)
	var ridge_specs := [
		{"z": -44.0, "y": -6.2, "col": Color(0.46, 0.64, 0.84), "amp": 7.5, "freq": 0.08, "speed": 0.08, "turbines": false},
		{"z": -28.0, "y": -6.2, "col": Color(0.22, 0.60, 0.56), "amp": 5.4, "freq": 0.12, "speed": 0.20, "turbines": false},
		{"z": -15.0, "y": -6.2, "col": Color(0.17, 0.54, 0.42), "amp": 3.8, "freq": 0.16, "speed": 0.38, "turbines": true},
	]
	var tile_w := 96.0
	var turbine_mat := _make_flat_toon_mat(Color(0.97, 0.98, 1.0), 0.45)

	for spec in ridge_specs:
		var tiles: Array[Node3D] = []
		var rmesh := _build_ridge_mesh(tile_w, float(spec["amp"]), float(spec["freq"]))
		var rmat := _make_unshaded_mat(spec["col"])
		for t_idx in range(2):
			var holder := Node3D.new()
			holder.position = Vector3((float(t_idx) - 0.5) * tile_w, float(spec["y"]), float(spec["z"]))
			var mi := MeshInstance3D.new()
			mi.mesh = rmesh
			mi.material_override = rmat
			holder.add_child(mi)

			if bool(spec["turbines"]):
				for tx in [-28.0, -4.0, 22.0]:
					var ty := _sample_ridge_height(tx, float(spec["amp"]), float(spec["freq"]))
					var turb := _make_background_wind_turbine(turbine_mat)
					turb.position = Vector3(tx, ty - 0.15, 0.2)
					holder.add_child(turb)

			_coastal_world.add_child(holder)
			tiles.append(holder)
		_hill_layers.append({"tiles": tiles, "width": tile_w, "speed": float(spec["speed"]), "mat": rmat})

	# 3. Crisp Flat-Vector Coastal / Storm Cloud Banks
	_coastal_cloud_mat = _make_unshaded_mat(Color(1.0, 0.97, 0.92, 0.94))
	for i in range(10):
		var cnode := Node3D.new()
		cnode.position = Vector3(
			-34.0 + float(i) * 7.6,
			_rng.randf_range(2.2, 6.2),
			_rng.randf_range(-24.0, -10.0)
		)
		for p in range(3):
			var puff := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = _rng.randf_range(1.1, 1.9)
			sph.height = sph.radius * 1.15
			puff.mesh = sph
			puff.position = Vector3(float(p - 1) * 1.35, 0.15 if p == 1 else -0.1, 0.0)
			puff.scale = Vector3(1.45, 0.68, 0.55)
			puff.material_override = _coastal_cloud_mat
			cnode.add_child(puff)
		_coastal_world.add_child(cnode)
		_coastal_clouds.append(cnode)

	# 4. Soft Translucent Sea Breeze Streaks
	var breeze_mat := _make_unshaded_mat(Color(1.0, 0.98, 0.92, 0.28))
	for i in range(6):
		var b := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(4.5, 0.045, 0.04)
		b.mesh = box
		b.material_override = breeze_mat
		b.position = Vector3(_rng.randf_range(-16.0, 22.0), -2.2 + float(i) * 1.3, -2.5)
		_coastal_world.add_child(b)
		_breeze_ribbons.append(b)

	# 5. Chapter 2 Storm FX Root (Rain Streaks, Wind Gust Ribbons, Restricted IASA Silhouette)
	_storm_fx_root = Node3D.new()
	_storm_fx_root.name = "StormFX"
	_storm_fx_root.visible = false
	_coastal_world.add_child(_storm_fx_root)

	_rain_particles = GPUParticles3D.new()
	_rain_particles.amount = 140
	_rain_particles.lifetime = 0.85
	_rain_particles.position = Vector3(6.0, 9.5, -1.0)
	var rproc := ParticleProcessMaterial.new()
	rproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rproc.emission_box_extents = Vector3(18.0, 1.0, 6.0)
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
		g.position = Vector3(_rng.randf_range(-18.0, 26.0), _rng.randf_range(-3.6, 5.2), _rng.randf_range(-3.0, 1.0))
		_storm_fx_root.add_child(g)
		_gust_ribbons.append(g)

	# Distant restricted aerospace dome silhouette on the far horizon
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


func _make_background_wind_turbine(mat: Material) -> Node3D:
	var root := Node3D.new()
	var mast := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.14
	cyl.height = 3.2
	cyl.radial_segments = 8
	mast.mesh = cyl
	mast.position = Vector3(0.0, 1.6, 0.0)
	mast.material_override = mat
	root.add_child(mast)

	var rotor := _make_wind_turbine_rotor(1.25, mat)
	rotor.position = Vector3(0.0, 3.18, 0.12)
	root.add_child(rotor)
	return root


func _sample_ridge_height(x: float, amp: float, freq: float) -> float:
	return maxf(0.6, amp * (0.55 + 0.45 * sin(x * freq) * cos(x * freq * 0.42)))


func _build_ridge_mesh(width: float, amp: float, freq: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 28
	var half_w := width * 0.5
	for i in range(steps):
		var x0 := lerpf(-half_w, half_w, float(i) / float(steps))
		var x1 := lerpf(-half_w, half_w, float(i + 1) / float(steps))
		var y0 := _sample_ridge_height(x0, amp, freq)
		var y1 := _sample_ridge_height(x1, amp, freq)
		var b0 := Vector3(x0, -0.5, 0.0)
		var b1 := Vector3(x1, -0.5, 0.0)
		var t0 := Vector3(x0, y0, 0.0)
		var t1 := Vector3(x1, y1, 0.0)
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.add_vertex(b0)
		st.add_vertex(t1)
		st.add_vertex(t0)
		st.add_vertex(b0)
		st.add_vertex(b1)
		st.add_vertex(t1)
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
	psph.radial_segments = 48
	psph.rings = 32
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
	asph.radial_segments = 48
	asph.rings = 32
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
	esph.radius = 6.4
	esph.height = 12.8
	_distant_earth.mesh = esph
	_distant_earth.position = Vector3(22.0, 12.5, -48.0)
	var emat := ShaderMaterial.new()
	emat.shader = PLANET_SHADER
	emat.set_shader_parameter("primary_color", Color(0.16, 0.48, 0.82))
	emat.set_shader_parameter("secondary_color", Color(0.28, 0.62, 0.42))
	emat.set_shader_parameter("accent_color", Color(0.98, 0.96, 0.90))
	emat.set_shader_parameter("atmosphere_tint", Color(0.42, 0.78, 1.0))
	emat.set_shader_parameter("cloud_cover", 0.65)
	_distant_earth.material_override = emat
	_space_world.add_child(_distant_earth)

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
	var holder := Node3D.new()
	holder.name = "GhostTrajectoryArc"
	add_child(holder)
	for i in range(18):
		var dot := MeshInstance3D.new()
		var sph := SphereMesh.new()
		var rad := lerpf(0.11, 0.045, float(i) / 17.0)
		sph.radius = rad
		sph.height = rad * 2.0
		dot.mesh = sph
		dot.material_override = _make_unshaded_mat(Color(1.0, 0.96, 0.82, lerpf(0.72, 0.14, float(i) / 17.0)))
		dot.visible = false
		holder.add_child(dot)
		_ghost_dots.append(dot)


func _update_ghost_trajectory_arc() -> void:
	# Strictly hidden throughout Act I (zero equipment / zero HUD)
	if GameState.is_act_one(current_planet_id):
		_set_ghost_arc_visible(false)
		return
	var enabled := GameState.ghost_arc_enabled and is_running_stage and bird.is_gameplay_active
	if not enabled:
		_set_ghost_arc_visible(false)
		return
	var pts := bird.predict_trajectory_points(_ghost_dots.size(), 0.055)
	for i in range(mini(pts.size(), _ghost_dots.size())):
		_ghost_dots[i].visible = (i >= 1)
		_ghost_dots[i].global_position = pts[i]


func _set_ghost_arc_visible(vis: bool) -> void:
	for dot in _ghost_dots:
		dot.visible = vis


func _update_coastal_parallax(delta: float) -> void:
	var scroll_base := maxf(bird.velocity.x, 3.0) if is_running_stage else 2.2
	for layer in _hill_layers:
		var tiles: Array = layer["tiles"]
		var w: float = float(layer["width"])
		var spd: float = float(layer["speed"])
		for tile in tiles:
			tile.position.x -= scroll_base * spd * delta
			if tile.position.x < -w:
				tile.position.x += w * 2.0
	for cn in _coastal_clouds:
		cn.position.x -= scroll_base * (0.28 if current_planet_id == "earth_gale" else 0.15) * delta
		if cn.position.x < -42.0:
			cn.position.x = 42.0
	for br in _breeze_ribbons:
		br.position.x -= (scroll_base * 0.85 + 3.0) * delta
		if br.position.x < -24.0:
			br.position.x = 26.0
	if _storm_fx_root and _storm_fx_root.visible:
		for g in _gust_ribbons:
			g.position.x -= 22.0 * delta
			if g.position.x < -24.0:
				g.position.x = 28.0


func _apply_coastal_palette(is_gale: bool) -> void:
	if _sea_mat:
		_sea_mat.albedo_color = Color(0.04, 0.20, 0.28) if is_gale else Color(0.11, 0.53, 0.74)
	if _horizon_mat:
		_horizon_mat.albedo_color = Color(0.18, 0.42, 0.50) if is_gale else Color(0.56, 0.85, 0.90)
	if _coastal_cloud_mat:
		_coastal_cloud_mat.albedo_color = Color(0.14, 0.28, 0.44, 0.94) if is_gale else Color(1.0, 0.97, 0.92, 0.94)
	var gale_hills := [Color(0.09, 0.15, 0.28), Color(0.08, 0.23, 0.31), Color(0.07, 0.28, 0.32)]
	var sun_hills := [Color(0.46, 0.64, 0.84), Color(0.22, 0.60, 0.56), Color(0.17, 0.54, 0.42)]
	for i in range(_hill_layers.size()):
		var rmat := _hill_layers[i].get("mat") as StandardMaterial3D
		if rmat:
			rmat.albedo_color = gale_hills[i] if is_gale else sun_hills[i]
	if _storm_fx_root:
		_storm_fx_root.visible = is_gale
	if _rain_particles:
		_rain_particles.emitting = is_gale


func _start_iasa_window_slam_sequence(fac_pos: Vector3) -> void:
	is_running_stage = false
	_clear_obstacles_only()
	if _iasa_facility:
		_iasa_facility.global_position = fac_pos
		_iasa_facility.visible = true
	_reset_iasa_facility_state()
	cinema.play_iasa_window_slam(fac_pos, _iasa_refs)


func _reset_iasa_facility_state() -> void:
	var keys: Array = _iasa_refs.get("console_keys", [])
	for k in keys:
		if is_instance_valid(k) and k.material_override is StandardMaterial3D:
			(k.material_override as StandardMaterial3D).albedo_color = Color(0.22, 0.45, 0.58)
	var status_ring := _iasa_refs.get("holo_status_ring") as MeshInstance3D
	if is_instance_valid(status_ring) and status_ring.material_override is StandardMaterial3D:
		(status_ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.34, 0.34, 0.85)
	var probe := _iasa_refs.get("holo_probe") as Node3D
	if is_instance_valid(probe):
		probe.rotation = Vector3.ZERO
	var engs: Array = _iasa_refs.get("engineers", [])
	var base_xs := [2.2, 4.6]
	for i in range(mini(engs.size(), 2)):
		var e: Node3D = engs[i]
		if is_instance_valid(e):
			e.position = Vector3(base_xs[i], -2.15, -1.6 if i == 0 else -1.9)
			var arms: Array = e.get_meta("arms", [])
			for a in arms:
				if is_instance_valid(a):
					a.rotation.z = 0.25


func _build_iasa_facility() -> void:
	_iasa_facility = Node3D.new()
	_iasa_facility.name = "IASAFacility"
	_iasa_facility.visible = false
	add_child(_iasa_facility)

	var wall_mat := _make_flat_toon_mat(Color(0.92, 0.95, 0.98), 0.35)
	var trim_mat := _make_flat_toon_mat(Color(0.14, 0.26, 0.48), 0.45)
	var gold_mat := _make_flat_toon_mat(Color(0.98, 0.76, 0.24), 0.5)
	var floor_mat := _make_flat_toon_mat(Color(0.18, 0.24, 0.36), 0.2)

	# 1. Sea-cliff foundation & Open Observation Ledge (-X exterior)
	var cliff := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(11.0, 4.4, 9.0)
	cliff.mesh = cbox
	cliff.position = Vector3(3.2, -4.4, -1.5)
	cliff.material_override = _make_flat_toon_mat(Color(0.16, 0.25, 0.38), 0.3)
	_iasa_facility.add_child(cliff)

	var ledge := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = Vector3(2.2, 0.32, 3.6)
	ledge.mesh = lbox
	ledge.position = Vector3(-0.9, -2.1, 0.0)
	ledge.material_override = trim_mat
	_iasa_facility.add_child(ledge)

	# 2. Exterior Console Pad with 3 glowing vector keys
	var pedestal := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(0.7, 0.55, 1.1)
	pedestal.mesh = pbox
	pedestal.position = Vector3(-0.55, -1.7, 0.0)
	pedestal.material_override = trim_mat
	_iasa_facility.add_child(pedestal)

	var console_keys: Array[MeshInstance3D] = []
	for i in range(3):
		var key := MeshInstance3D.new()
		var kbox := BoxMesh.new()
		kbox.size = Vector3(0.18, 0.08, 0.22)
		key.mesh = kbox
		key.position = Vector3(-0.58, -1.39, -0.30 + float(i) * 0.30)
		key.material_override = _make_unshaded_mat(Color(0.22, 0.45, 0.58))
		_iasa_facility.add_child(key)
		console_keys.append(key)

	# 3. Geometric Lab Shell (Floor, Back Wall, Roof, Gold Trim, Panoramic Glass Wall)
	var lab_floor := MeshInstance3D.new()
	var lfbox := BoxMesh.new()
	lfbox.size = Vector3(8.0, 0.3, 8.0)
	lab_floor.mesh = lfbox
	lab_floor.position = Vector3(4.0, -2.15, -2.0)
	lab_floor.material_override = floor_mat
	_iasa_facility.add_child(lab_floor)

	var back_wall := MeshInstance3D.new()
	var bwbox := BoxMesh.new()
	bwbox.size = Vector3(8.0, 6.2, 0.4)
	back_wall.mesh = bwbox
	back_wall.position = Vector3(4.0, 0.9, -5.8)
	back_wall.material_override = wall_mat
	_iasa_facility.add_child(back_wall)

	var roof := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(9.4, 0.55, 8.6)
	roof.mesh = rbox
	roof.position = Vector3(4.1, 4.1, -2.0)
	roof.rotation.z = -0.05
	roof.material_override = wall_mat
	_iasa_facility.add_child(roof)

	var fascia := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.32, 0.36, 8.6)
	fascia.mesh = fbox
	fascia.position = Vector3(-0.45, 3.88, -2.0)
	fascia.material_override = gold_mat
	_iasa_facility.add_child(fascia)

	# Panoramic Glass Wall at local X = 0.0
	var glass := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.08, 5.8, 7.2)
	glass.mesh = gbox
	glass.position = Vector3(0.0, 0.85, -1.6)
	glass.material_override = _make_unshaded_mat(Color(0.42, 0.86, 0.98, 0.24))
	_iasa_facility.add_child(glass)

	# 4. Glowing Cyan 3D Holographic Wind-Tunnel Simulation inside the Lab
	var holo_root := Node3D.new()
	holo_root.position = Vector3(3.2, 0.35, -0.4)
	_iasa_facility.add_child(holo_root)

	var holo_rings: Array[MeshInstance3D] = []
	var holo_ring_mat := _make_unshaded_mat(Color(0.28, 0.92, 1.0, 0.55))
	for i in range(4):
		var hr := MeshInstance3D.new()
		var htor := TorusMesh.new()
		htor.inner_radius = 0.92
		htor.outer_radius = 0.99
		hr.mesh = htor
		hr.rotation = Vector3(0.0, 0.0, PI * 0.5)
		hr.position = Vector3(-1.5 + float(i) * 1.0, 0.0, 0.0)
		hr.material_override = holo_ring_mat
		holo_root.add_child(hr)
		holo_rings.append(hr)

	var holo_status_ring := MeshInstance3D.new()
	var stor := TorusMesh.new()
	stor.inner_radius = 1.18
	stor.outer_radius = 1.28
	holo_status_ring.mesh = stor
	holo_status_ring.rotation = Vector3(0.0, 0.0, PI * 0.5)
	holo_status_ring.material_override = _make_unshaded_mat(Color(1.0, 0.34, 0.34, 0.85))
	holo_root.add_child(holo_status_ring)

	var holo_probe := Node3D.new()
	holo_root.add_child(holo_probe)
	var pbody := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.04
	pcyl.bottom_radius = 0.34
	pcyl.height = 0.95
	pcyl.radial_segments = 12
	pbody.mesh = pcyl
	pbody.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	pbody.material_override = _make_unshaded_mat(Color(0.65, 0.98, 1.0, 0.92))
	holo_probe.add_child(pbody)

	# 5. Two Stylized Flat-Vector IASA Engineers
	var engineers: Array[Node3D] = []
	var eng_positions := [Vector3(2.2, -2.15, -1.6), Vector3(4.6, -2.15, -1.9)]
	for i in range(2):
		var eng := _make_flat_vector_engineer(wall_mat, trim_mat, i == 0)
		eng.position = eng_positions[i]
		_iasa_facility.add_child(eng)
		engineers.append(eng)

	# 6. Warm Assembly Bay Perch (for Suiting Up cutscene)
	var perch := MeshInstance3D.new()
	var perch_cyl := CylinderMesh.new()
	perch_cyl.top_radius = 0.52
	perch_cyl.bottom_radius = 0.65
	perch_cyl.height = 0.9
	perch.mesh = perch_cyl
	perch.position = Vector3(4.2, -1.55, -3.8)
	perch.material_override = gold_mat
	_iasa_facility.add_child(perch)

	var spot_cone := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.45
	sc.bottom_radius = 1.65
	sc.height = 4.6
	spot_cone.mesh = sc
	spot_cone.position = Vector3(4.2, 0.8, -3.8)
	spot_cone.material_override = _make_unshaded_mat(Color(1.0, 0.92, 0.65, 0.16))
	_iasa_facility.add_child(spot_cone)

	_iasa_refs = {
		"console_keys": console_keys,
		"holo_root": holo_root,
		"holo_rings": holo_rings,
		"holo_probe": holo_probe,
		"holo_status_ring": holo_status_ring,
		"engineers": engineers,
		"perch_local": Vector3(4.2, -0.78, -3.8),
	}


func _make_flat_vector_engineer(coat_mat: Material, accent_mat: Material, with_cap: bool) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.24
	cyl.bottom_radius = 0.32
	cyl.height = 1.05
	cyl.radial_segments = 12
	body.mesh = cyl
	body.position = Vector3(0.0, 0.55, 0.0)
	body.material_override = coat_mat
	root.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	head.mesh = sph
	head.position = Vector3(0.0, 1.28, 0.0)
	head.material_override = _make_flat_toon_mat(Color(0.95, 0.78, 0.65), 0.3)
	root.add_child(head)

	var glasses := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.32, 0.08, 0.32)
	glasses.mesh = gbox
	glasses.position = Vector3(-0.08, 1.30, 0.0)
	glasses.material_override = accent_mat
	root.add_child(glasses)

	if with_cap:
		var badge := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(0.28, 0.10, 0.28)
		badge.mesh = bbox
		badge.position = Vector3(0.0, 1.48, 0.0)
		badge.material_override = accent_mat
		root.add_child(badge)

	var arms: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 0.96, s * 0.30)
		pivot.rotation.z = 0.25
		root.add_child(pivot)
		var arm := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(0.14, 0.52, 0.14)
		arm.mesh = abox
		arm.position = Vector3(0.0, -0.22, 0.0)
		arm.material_override = coat_mat
		pivot.add_child(arm)
		arms.append(pivot)
	root.set_meta("arms", arms)
	return root


func _update_space_parallax(delta: float) -> void:
	var scroll := maxf(bird.velocity.x, 3.0) * 0.25 if is_running_stage else 1.2
	for cn in _space_clouds:
		if not cn.visible:
			continue
		cn.position.x -= scroll * delta
		if cn.position.x < -36.0:
			cn.position.x = 38.0
	for wr in _wind_ribbons:
		if not wr.visible:
			continue
		wr.position.x -= (scroll * 4.5 + 8.0) * delta
		if wr.position.x < -22.0:
			wr.position.x = 24.0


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
	_turbine_rotors = _turbine_rotors.filter(func(r): return is_instance_valid(r) and r.is_inside_tree() and _coastal_world.is_ancestor_of(r))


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
