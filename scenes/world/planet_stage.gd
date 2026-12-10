class_name PlanetStage
extends Node3D
## Unified Single-3D-Scene Planetary World for Sloppy Bird.
## Gameplay (Z=0 plane) and 3D cutscenes share the exact same curved planet horizon,
## atmospheric scattering halo, volumetric cloud layers, rings, starfield, lighting, and character rig.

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
var current_planet_id: String = "moon"
var is_running_stage: bool = false
var in_boss_phase: bool = false
var score: int = 0
var _stage_start_x: float = 0.0
var _next_obstacle_x: float = 16.0
var _next_powerup_x: float = 28.0
var _finale_spawned: bool = false
var _rng := RandomNumberGenerator.new()

# Seamless 3D world scenery
var _world_backdrop: Node3D
var _planet_mesh: MeshInstance3D
var _planet_mat: ShaderMaterial
var _atmo_mesh: MeshInstance3D
var _atmo_mat: ShaderMaterial
var _ring_mesh: MeshInstance3D
var _distant_earth: MeshInstance3D
var _lunar_launchpad: Node3D
var _cloud_nodes: Array[Node3D] = []
var _wind_ribbons: Array[MeshInstance3D] = []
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

	_build_3d_planetary_environment()
	_build_ghost_trajectory_arc()

	cinema.setup(camera, bird)
	cinema.cutscene_finished.connect(_on_cutscene_finished)
	bird.bird_defeated.connect(_on_bird_defeated)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.ring_resonated.connect(_on_boss_ring_resonated)
	boss.boss_calmed.connect(_on_boss_calmed)

	apply_planet_environment("moon")
	cinema.set_title_orbit()


func start_title_backdrop() -> void:
	is_running_stage = false
	in_boss_phase = false
	_clear_dynamic_objects()
	boss.visible = false
	apply_planet_environment("moon")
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

	apply_planet_environment(planet_id)
	var suit_tier := GameState.get_suit_tier_for_planet(planet_id)
	bird.configure_for_planet(current_planet, suit_tier)
	bird.global_position = Vector3(0.0, 0.8, 0.0)
	_stage_start_x = 0.0
	_next_obstacle_x = 18.0
	_next_powerup_x = 29.0

	GameState.unlock_logbook(planet_id)
	AudioDirector.set_planet_soundscape(planet_id)

	match mode:
		GameState.LaunchMode.STORY_PROLOGUE:
			_lunar_launchpad.visible = (planet_id == "moon")
			cinema.play_prologue(current_planet)
		GameState.LaunchMode.CINEMA_REENTRY:
			_lunar_launchpad.visible = false
			cinema.play_reentry_burn(current_planet)
		GameState.LaunchMode.BOSS_ENCOUNTER:
			_lunar_launchpad.visible = false
			if bool(current_planet.get("has_boss", false)):
				_begin_boss_encounter()
			else:
				# Non-boss chapters jump directly to their set-piece finale!
				bird.global_position = Vector3(float(current_planet.get("stage_distance", 140.0)) - 22.0, 0.8, 0.0)
				_stage_start_x = 0.0
				_next_obstacle_x = bird.global_position.x + 999.0
				cinema.play_stage_intro(current_planet)
		_:
			_lunar_launchpad.visible = (planet_id == "moon")
			if planet_id == "moon":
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

	# 1. Sky & Volumetric Glow (Sky: Children of the Light palette)
	var env := world_env.environment
	if env and env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		sm.sky_top_color = current_planet.get("sky_top", Color(0.05, 0.1, 0.25))
		sm.sky_horizon_color = current_planet.get("sky_horizon", Color(0.95, 0.65, 0.4))
		sm.ground_bottom_color = current_planet.get("planet_secondary", Color(0.1, 0.1, 0.15))
		sm.ground_horizon_color = current_planet.get("sky_horizon", Color(0.95, 0.65, 0.4))
		sm.sky_curve = 0.22
	if env:
		env.ambient_light_color = current_planet.get("ambient_color", Color(0.4, 0.5, 0.7))
		env.ambient_light_energy = 0.75 if not bool(current_planet.get("airless", false)) else 0.35

	sun_light.light_color = current_planet.get("sun_color", Color(1.0, 0.92, 0.78))
	sun_light.light_energy = float(current_planet.get("sun_energy", 2.4))

	# 2. Stylized Curved Planet Horizon Shader & Atmosphere Limb Shader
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

	# 3. Rings (Saturn / Uranus) & Sunlit Distant Earth (Moon Prologue)
	if _ring_mesh:
		var has_rings := bool(current_planet.get("has_rings", false))
		_ring_mesh.visible = has_rings
		if has_rings:
			var tilt := deg_to_rad(float(current_planet.get("axial_tilt_deg", 26.7)))
			_ring_mesh.rotation = Vector3(0.32, 0.0, tilt * 0.45)
			if _ring_mesh.material_override is StandardMaterial3D:
				var rm := _ring_mesh.material_override as StandardMaterial3D
				var rc: Color = current_planet.get("ring_color_inner", Color(0.95, 0.88, 0.72, 0.65))
				rm.albedo_color = rc
				rm.emission = Color(rc.r, rc.g, rc.b)

	if _distant_earth:
		_distant_earth.visible = (planet_id == "moon")
	if _lunar_launchpad:
		_lunar_launchpad.visible = (planet_id == "moon")

	# 4. Update Volumetric Cloud Layers & Wind-Shear Ribbons
	var c_density := float(current_planet.get("cloud_density", 0.0))
	var c_col: Color = current_planet.get("cloud_color", Color(1.0, 0.94, 0.86, 0.8))
	for cn in _cloud_nodes:
		cn.visible = c_density > 0.05
		for child in cn.get_children():
			if child is MeshInstance3D and child.material_override is StandardMaterial3D:
				var cm := child.material_override as StandardMaterial3D
				cm.albedo_color = Color(c_col.r, c_col.g, c_col.b, clampf(c_col.a * c_density, 0.0, 0.92))
				cm.emission = Color(c_col.r, c_col.g, c_col.b)

	var has_wind := not (current_planet.get("wind_shear_layers", []) as Array).is_empty()
	for wr in _wind_ribbons:
		wr.visible = has_wind


func _unhandled_input(event: InputEvent) -> void:
	# Hold-to-Skip during cinematics (any touch or skip action)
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

	# Adaptive Touch Zones:
	# - Atmospheric worlds: tap anywhere to flap
	# - Airless Moon: right half = RCS upward/forward, left half = RCS counter-thrust/brake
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
	# Keep curved planetary horizon and distant sky anchored smoothly under Sloppy Bird
	if _world_backdrop:
		_world_backdrop.global_position.x = bird.global_position.x
	_update_parallax_clouds(delta)

	if not is_running_stage:
		_set_ghost_arc_visible(false)
		return

	_update_ghost_trajectory_arc()

	if in_boss_phase:
		boss.step_boss(delta, bird)
		return

	# Normal stage progression along Z=0 flight lane
	var dist := maxf(bird.global_position.x - _stage_start_x, 0.0)
	var target_dist := float(current_planet.get("stage_distance", 150.0))
	var progress := clampf(dist / target_dist, 0.0, 1.0)
	stage_progress_changed.emit(progress, false, "", 0, 0.0)

	# Stream calibrated obstacles & physics power-ups ahead of the bird
	if dist < target_dist - 16.0:
		while _next_obstacle_x < bird.global_position.x + 30.0:
			_spawn_obstacle_pair(_next_obstacle_x)
			_next_obstacle_x += float(current_planet.get("obstacle_spacing", 11.0))
		if _next_powerup_x < bird.global_position.x + 26.0:
			_spawn_powerup(_next_powerup_x)
			_next_powerup_x += _rng.randf_range(26.0, 38.0)

	_update_obstacles()
	_update_powerups(delta)

	# Trigger Boss or Set-Piece Finale when stage distance is reached!
	if dist >= target_dist - 14.0 and not _finale_spawned:
		_finale_spawned = true
		if bool(current_planet.get("has_boss", false)):
			_begin_boss_encounter()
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
		"orbital_escape":
			var next_id := PlanetsData.get_next_planet_id(current_planet_id)
			GameState.mark_planet_completed(current_planet_id, score)
			if next_id != "":
				# Seamless interplanetary transit into next world!
				var next_p := PlanetsData.get_planet(next_id)
				apply_planet_environment(next_id)
				bird.configure_for_planet(next_p, GameState.get_suit_tier_for_planet(next_id))
				AudioDirector.set_planet_soundscape(next_id)
				cinema.play_interplanetary_transit(next_p)
			else:
				# Act III Finale completed (Neptune cleared) -> show Act IV / Final Act Coming Soon roadmap!
				stage_cleared.emit(current_planet_id, score, false)
		"interplanetary_transit":
			# Launch straight into the hypersonic atmospheric re-entry burn of the next planet!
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
	cinema.trigger_shake(0.28)
	stage_failed.emit(current_planet_id, GameState.checkpoint_at_boss)


func _spawn_obstacle_pair(x_pos: float) -> void:
	var gap_h := float(current_planet.get("gap_height", 4.1))
	var gap_y := _rng.randf_range(-2.2, 2.7)
	var half_gap := gap_h * 0.5
	var pillar_h := 11.0
	var top_y := gap_y + half_gap + pillar_h * 0.5
	var bot_y := gap_y - half_gap - pillar_h * 0.5

	var col_primary: Color = current_planet.get("planet_primary", Color(0.5, 0.5, 0.6))
	var col_accent: Color = current_planet.get("planet_accent", Color(0.95, 0.85, 0.7))

	var top_mesh := _make_obstacle_pillar(pillar_h, col_primary, col_accent)
	top_mesh.position = Vector3(x_pos, top_y, 0.0)
	add_child(top_mesh)

	var bot_mesh := _make_obstacle_pillar(pillar_h, col_primary, col_accent)
	bot_mesh.position = Vector3(x_pos, bot_y, 0.0)
	add_child(bot_mesh)

	# Subtle Sky-inspired golden chime mote suspended in the safe gap
	var guide := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.22
	gs.height = 0.44
	guide.mesh = gs
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.94, 0.68)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.86, 0.45)
	gmat.emission_energy_multiplier = 1.9
	guide.material_override = gmat
	guide.position = Vector3(x_pos, gap_y, 0.0)
	add_child(guide)

	_obstacles.append({
		"x": x_pos,
		"gap_y": gap_y,
		"half_gap": half_gap,
		"top": top_mesh,
		"bot": bot_mesh,
		"guide": guide,
		"scored": false,
	})


func _make_obstacle_pillar(height: float, primary: Color, accent: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.78
	cyl.bottom_radius = 0.92
	cyl.height = height
	cyl.radial_segments = 12
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = primary.darkened(0.18)
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission = accent * 0.25
	mat.emission_energy_multiplier = 0.45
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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	node.material_override = mat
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
	## Set-piece finales for Moon (Orbital Launch Ring), Earth (Thermal Ascent), Uranus (Tilted Crosswind Slalom).
	var ftype := str(current_planet.get("finale_type", "lunar_launch_ring"))
	var ring_count := 1 if ftype == "lunar_launch_ring" else 3
	for i in range(ring_count):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.65
		torus.outer_radius = 1.92
		ring.mesh = torus
		ring.rotation = Vector3(0.0, PI * 0.5, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.92, 0.62)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.84, 0.40)
		mat.emission_energy_multiplier = 2.4
		ring.material_override = mat
		var ry := 0.5
		if ftype == "thermal_ascent":
			ry = -1.6 + float(i) * 1.9
		elif ftype == "tilted_crosswind_slalom":
			ry = 2.4 if i % 2 == 0 else -1.8
		ring.position = Vector3(start_x + float(i) * 9.5, ry, 0.0)
		add_child(ring)
		_finale_rings.append({"node": ring, "passed": false})


func _update_obstacles() -> void:
	var bx := bird.global_position.x
	var by := bird.global_position.y
	var bird_r := 0.44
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
			if is_instance_valid(ob["guide"]):
				ob["guide"].visible = false

		# Generous kid-friendly collision check against top/bottom pillars
		if absf(bx - ox) < 0.82 + bird_r:
			if by + bird_r > gy + hg:
				if bird.take_damage(-1.0, false):
					cinema.trigger_shake(0.18)
			elif by - bird_r < gy - hg:
				if bird.take_damage(1.0, false):
					cinema.trigger_shake(0.18)

		if ox < bx - 16.0:
			for key in ["top", "bot", "guide"]:
				if is_instance_valid(ob[key]):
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


func _build_3d_planetary_environment() -> void:
	_world_backdrop = Node3D.new()
	_world_backdrop.name = "PlanetaryBackdrop"
	add_child(_world_backdrop)

	# 1. Giant curved planetary horizon sphere beneath the flight lane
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
	_world_backdrop.add_child(_planet_mesh)

	# 2. Outer Atmospheric Limb Glow Shell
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
	_world_backdrop.add_child(_atmo_mesh)

	# 3. Shimmering Planetary Ring Plane (Saturn / Uranus)
	_ring_mesh = MeshInstance3D.new()
	var rtorus := TorusMesh.new()
	rtorus.inner_radius = 74.0
	rtorus.outer_radius = 104.0
	rtorus.rings = 64
	_ring_mesh.mesh = rtorus
	_ring_mesh.scale = Vector3(1.0, 0.04, 1.0)
	_ring_mesh.position = _planet_mesh.position
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.95, 0.88, 0.70, 0.65)
	rmat.emission_enabled = true
	rmat.emission = Color(0.95, 0.88, 0.70)
	rmat.emission_energy_multiplier = 0.65
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mesh.material_override = rmat
	_ring_mesh.visible = false
	_world_backdrop.add_child(_ring_mesh)

	# 4. Sunlit Distant Earth (visible in the deep-space Moon Prologue & Moon sky!)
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
	_world_backdrop.add_child(_distant_earth)

	# 5. Starfield Backdrop (crisp twinkling star sprites)
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(0.96, 0.98, 1.0)
	var star_sphere := SphereMesh.new()
	star_sphere.radius = 0.16
	star_sphere.height = 0.32
	for _i in range(72):
		var s := MeshInstance3D.new()
		s.mesh = star_sphere
		s.material_override = star_mat
		s.position = Vector3(
			_rng.randf_range(-65.0, 75.0),
			_rng.randf_range(-4.0, 42.0),
			_rng.randf_range(-72.0, -42.0)
		)
		var sc := _rng.randf_range(0.45, 1.4)
		s.scale = Vector3.ONE * sc
		_world_backdrop.add_child(s)

	# 6. Volumetric Sky-Style Parallax Cloud Clusters
	for i in range(14):
		var cluster := Node3D.new()
		cluster.position = Vector3(
			-32.0 + float(i) * 5.8,
			_rng.randf_range(-4.8, 5.4),
			_rng.randf_range(-20.0, -7.5)
		)
		var cmat := StandardMaterial3D.new()
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.albedo_color = Color(1.0, 0.92, 0.82, 0.72)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.88, 0.74)
		cmat.emission_energy_multiplier = 0.35
		cmat.roughness = 0.9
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
		_world_backdrop.add_child(cluster)
		_cloud_nodes.append(cluster)

	# 7. Wind-Shear Visual Stream Ribbons
	for i in range(6):
		var rib := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(6.5, 0.06, 0.06)
		rib.mesh = box
		var wmat := StandardMaterial3D.new()
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.albedo_color = Color(1.0, 1.0, 1.0, 0.22)
		rib.material_override = wmat
		rib.position = Vector3(_rng.randf_range(-16.0, 22.0), -3.2 + float(i) * 1.4, -2.5)
		_world_backdrop.add_child(rib)
		_wind_ribbons.append(rib)

	# 8. Tiny 3D Lunar Launchpad (Prologue takeoff site at X=0)
	_lunar_launchpad = Node3D.new()
	_lunar_launchpad.position = Vector3(0.0, -3.0, 0.0)
	add_child(_lunar_launchpad)
	var pad := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 1.6
	pcyl.bottom_radius = 2.0
	pcyl.height = 0.35
	pad.mesh = pcyl
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.55, 0.58, 0.64)
	pad_mat.metallic = 0.45
	pad.material_override = pad_mat
	_lunar_launchpad.add_child(pad)

	var beacon := MeshInstance3D.new()
	var btor := TorusMesh.new()
	btor.inner_radius = 1.35
	btor.outer_radius = 1.52
	beacon.mesh = btor
	beacon.position = Vector3(0.0, 0.22, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.84, 0.42)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.80, 0.35)
	bmat.emission_energy_multiplier = 1.8
	beacon.material_override = bmat
	_lunar_launchpad.add_child(beacon)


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
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.96, 0.82, lerpf(0.72, 0.14, float(i) / 17.0))
		dot.material_override = mat
		dot.visible = false
		holder.add_child(dot)
		_ghost_dots.append(dot)


func _update_ghost_trajectory_arc() -> void:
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


func _update_parallax_clouds(delta: float) -> void:
	var scroll := maxf(bird.velocity.x, 3.0) * 0.25 if is_running_stage else 1.2
	for cn in _cloud_nodes:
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


func _clear_obstacles_only() -> void:
	for ob in _obstacles:
		for key in ["top", "bot", "guide"]:
			if is_instance_valid(ob[key]):
				ob[key].queue_free()
	_obstacles.clear()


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
