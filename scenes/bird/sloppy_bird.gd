class_name SloppyBird
extends Node3D
## Procedural Sky-inspired 3D Sloppy Bird rig with diegetic suit upgrades,
## true planetary physics (gravity, scale-height density, quadratic drag, wind shear,
## airless Moon RCS momentum conservation), power-ups, and re-entry plasma shell.

signal hull_changed(current_hull: int, max_hull: int)
signal powerup_changed(active_timers: Dictionary)
signal telemetry_updated(telemetry: Dictionary)
signal bird_defeated
signal rcs_or_flap_triggered(is_rcs: bool)

const PlanetsData = preload("res://data/planets.gd")
const PLASMA_SHADER = preload("res://shaders/reentry_plasma.gdshader")

var planet: Dictionary = {}
var velocity: Vector2 = Vector2.ZERO
var is_gameplay_active: bool = false
var is_cinematic: bool = true

# Hull & Forgiveness
var max_hull: int = 3
var current_hull: int = 3
var invuln_timer: float = 0.0
var heat_level: float = 0.0 # 0..1 thermal gauge
var drag_force_n: float = 0.0
var current_density: float = 0.0
var current_pressure: float = 0.0
var current_wind: Vector2 = Vector2.ZERO

# Physics Power-Up timers (seconds remaining)
var shield_timer: float = 0.0      # Aerogel Heat Shield
var gyro_timer: float = 0.0        # Gyroscope Stabilizer
var ion_boost_timer: float = 0.0   # Variable-Pitch Wing / Ion Boost

# Visual animation state
var _flap_anim: float = 0.0
var _reentry_heat_override: float = 0.0
var _scarf_points: Array[Vector3] = []
var _scarf_nodes: Array[MeshInstance3D] = []
var _suit_tier: int = 0
var _time: float = 0.0

# Procedural rig references
var _rig_root: Node3D
var _body_mesh: MeshInstance3D
var _left_wing_pivot: Node3D
var _right_wing_pivot: Node3D
var _visor_mesh: MeshInstance3D
var _rcs_pack: Node3D
var _ceramic_plates: Node3D
var _exo_halo: Node3D
var _ion_rings: Node3D
var _shield_bubble: MeshInstance3D
var _gyro_ring: MeshInstance3D
var _plasma_shell: MeshInstance3D
var _plasma_mat: ShaderMaterial

# Particle emitters
var _rcs_up_particles: GPUParticles3D
var _rcs_brake_particles: GPUParticles3D
var _ember_particles: GPUParticles3D
var _booster_particles: GPUParticles3D


func _ready() -> void:
	_build_procedural_rig()
	_build_particles()
	configure_for_planet(PlanetsData.get_planet("moon"), 0)


func configure_for_planet(planet_data: Dictionary, suit_tier: int) -> void:
	planet = planet_data
	_suit_tier = suit_tier
	velocity = Vector2(float(planet.get("cruise_speed", 7.0)), 0.0)
	heat_level = float(planet.get("ambient_heat", 0.0)) * 0.25
	invuln_timer = 0.0
	shield_timer = 0.0
	gyro_timer = 0.0
	ion_boost_timer = 0.0
	max_hull = GameState.max_hull
	current_hull = max_hull
	GameState.active_hull = current_hull

	apply_suit_tier(suit_tier)
	if _plasma_mat:
		_plasma_mat.set_shader_parameter("core_color", planet.get("plasma_core", Color(1.0, 0.92, 0.7)))
		_plasma_mat.set_shader_parameter("edge_color", planet.get("plasma_edge", Color(1.0, 0.42, 0.12)))
		_plasma_mat.set_shader_parameter("heat_intensity", 0.0)

	_reset_scarf()
	hull_changed.emit(current_hull, max_hull)
	_emit_powerups()


func set_cinematic_mode(cinematic: bool) -> void:
	is_cinematic = cinematic
	is_gameplay_active = not cinematic
	if not cinematic:
		global_position.z = 0.0
		rotation = Vector3.ZERO
		velocity = Vector2(float(planet.get("cruise_speed", 7.5)), 1.5)


func set_reentry_burn(intensity: float) -> void:
	_reentry_heat_override = clampf(intensity, 0.0, 1.4)
	if _plasma_mat:
		_plasma_mat.set_shader_parameter("heat_intensity", _reentry_heat_override)
	if _ember_particles:
		_ember_particles.emitting = _reentry_heat_override > 0.12


func set_orbital_boost(active: bool) -> void:
	if _booster_particles:
		_booster_particles.emitting = active


func trigger_flap_or_rcs_up() -> void:
	if not is_gameplay_active:
		return
	var is_airless: bool = bool(planet.get("airless", false))
	var impulse: float = float(planet.get("flap_impulse", 8.0))
	if ion_boost_timer > 0.0:
		impulse *= 1.16

	if is_airless:
		# Cold-gas RCS upward + gentle forward kick; conserves horizontal velocity!
		velocity.y = clampf(velocity.y + impulse, -6.5, 7.2)
		velocity.x = clampf(velocity.x + float(planet.get("rcs_horizontal_impulse", 4.6)) * 0.28, 2.2, 11.5)
		_emit_rcs_puff(_rcs_up_particles)
		AudioDirector.play_rcs_puff()
		rcs_or_flap_triggered.emit(true)
	else:
		# Aerodynamic wingbeat scales gently with local density so thin Mars air feels distinct
		var rho := PlanetsData.compute_air_density(planet, global_position.y)
		var rho0 := maxf(float(planet.get("base_density_kg_m3", 1.0)), 0.001)
		var density_factor := clampf(0.86 + 0.18 * (rho / rho0), 0.80, 1.12)
		velocity.y = impulse * density_factor
		var target_vx := float(planet.get("cruise_speed", 8.0)) * (1.28 if ion_boost_timer > 0.0 else 1.0)
		velocity.x = lerpf(velocity.x, target_vx, 0.35)
		_flap_anim = 1.0
		AudioDirector.play_flap(clampf(1.2 - float(planet.get("gravity_m_s2", 9.81)) * 0.015, 0.72, 1.25))
		rcs_or_flap_triggered.emit(false)


func trigger_rcs_counter_thrust() -> void:
	## Moon vacuum counter-thrust (left screen half / A / Left Arrow) to slow conserved momentum.
	if not is_gameplay_active:
		return
	if bool(planet.get("airless", false)):
		var rcs_x: float = float(planet.get("rcs_horizontal_impulse", 4.6))
		velocity.x = clampf(velocity.x - rcs_x * 0.52, 2.2, 11.5)
		velocity.y = clampf(velocity.y + 1.2, -6.0, 6.5)
		_emit_rcs_puff(_rcs_brake_particles)
		AudioDirector.play_rcs_puff()
		rcs_or_flap_triggered.emit(true)
	else:
		# On atmospheric worlds, tapping left also performs a standard flap so kids never misfire
		trigger_flap_or_rcs_up()


func apply_powerup(kind: String) -> void:
	match kind:
		"aerogel_shield":
			shield_timer = 11.0
			heat_level = maxf(heat_level - 0.55, 0.0)
		"nanobot_patch":
			current_hull = mini(current_hull + 1, max_hull)
			GameState.active_hull = current_hull
			hull_changed.emit(current_hull, max_hull)
		"gyro_stabilizer":
			gyro_timer = 10.0
		"ion_boost":
			ion_boost_timer = 8.5
	AudioDirector.play_powerup()
	_emit_powerups()


func take_damage(bounce_dir_y: float = 0.0, from_heat: bool = false) -> bool:
	## Returns true if damage was actually applied to hull.
	if not is_gameplay_active or invuln_timer > 0.0:
		return false

	# Aerogel Heat Shield absorbs obstacle hits and thermal overloads cleanly!
	if shield_timer > 0.0:
		shield_timer = 0.0 if not from_heat else maxf(shield_timer - 4.0, 0.0)
		invuln_timer = 1.0
		if not from_heat:
			velocity.y = clampf(bounce_dir_y * 4.5, -5.0, 5.5)
		AudioDirector.play_chime(2, 523.25)
		_emit_powerups()
		return false

	current_hull = maxi(current_hull - 1, 0)
	GameState.active_hull = current_hull
	invuln_timer = 1.55
	if not from_heat:
		velocity.y = clampf(bounce_dir_y * 5.2, -5.5, 6.2)
	AudioDirector.play_hull_hit()
	hull_changed.emit(current_hull, max_hull)

	if current_hull <= 0:
		is_gameplay_active = false
		bird_defeated.emit()
	return true


func predict_trajectory_points(num_steps: int = 18, step_dt: float = 0.055) -> PackedVector3Array:
	## Integrates the exact same planetary physics forward for the Ghost Trajectory Arc.
	var pts := PackedVector3Array()
	var sim_pos := Vector2(global_position.x, global_position.y)
	var sim_vel := velocity
	var g_world := float(planet.get("gravity_m_s2", 9.81)) * PlanetsData.WORLD_GRAVITY_SCALE
	var is_airless := bool(planet.get("airless", false))
	var max_fall := float(planet.get("max_fall_speed", 14.0))
	var cruise := float(planet.get("cruise_speed", 8.0)) * (1.28 if ion_boost_timer > 0.0 else 1.0)
	var cd_mult := 0.72 if ion_boost_timer > 0.0 else 1.0
	var wind_damp := 0.35 if gyro_timer > 0.0 else 1.0

	for _i in range(num_steps):
		pts.append(Vector3(sim_pos.x, sim_pos.y, 0.0))
		sim_vel.y -= g_world * step_dt
		if not is_airless:
			var drag := PlanetsData.compute_quadratic_drag(planet, sim_vel, sim_pos.y, cd_mult)
			var wind := PlanetsData.sample_wind_shear(planet, sim_pos.y) * wind_damp
			sim_vel += (drag + wind) * step_dt
			sim_vel.x = lerpf(sim_vel.x, cruise + wind.x * 0.45, step_dt * 1.4)
		sim_vel.y = maxf(sim_vel.y, -max_fall)
		sim_pos += sim_vel * step_dt
		sim_pos.y = clampf(sim_pos.y, PlanetsData.FLIGHT_FLOOR_Y, PlanetsData.FLIGHT_CEILING_Y)
	return pts


func _physics_process(delta: float) -> void:
	_time += delta
	_update_timers(delta)

	if is_gameplay_active:
		_step_planetary_physics(delta)
	_update_visual_rig(delta)
	_update_scarf(delta)


func _update_timers(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(invuln_timer - delta, 0.0)
	var power_changed := false
	if shield_timer > 0.0:
		shield_timer = maxf(shield_timer - delta, 0.0)
		power_changed = true
	if gyro_timer > 0.0:
		gyro_timer = maxf(gyro_timer - delta, 0.0)
		power_changed = true
	if ion_boost_timer > 0.0:
		ion_boost_timer = maxf(ion_boost_timer - delta, 0.0)
		power_changed = true
	if power_changed:
		_emit_powerups()


func _step_planetary_physics(delta: float) -> void:
	var g_real := float(planet.get("gravity_m_s2", 9.81))
	var g_world := g_real * PlanetsData.WORLD_GRAVITY_SCALE
	var is_airless := bool(planet.get("airless", false))
	var max_fall := float(planet.get("max_fall_speed", 14.0))
	var cruise := float(planet.get("cruise_speed", 8.0)) * (1.28 if ion_boost_timer > 0.0 else 1.0)

	# 1. Gravity
	velocity.y -= g_world * delta

	# 2. Scale-height atmosphere density, quadratic aerodynamic drag & wind shear
	current_density = PlanetsData.compute_air_density(planet, global_position.y)
	current_pressure = PlanetsData.compute_pressure_atm(planet, global_position.y)

	if not is_airless:
		var cd_mult := 0.72 if ion_boost_timer > 0.0 else 1.0
		var drag_accel := PlanetsData.compute_quadratic_drag(planet, velocity, global_position.y, cd_mult)
		drag_force_n = drag_accel.length() * GameState.BIRD_MASS_KG
		var wind_damp := 0.35 if gyro_timer > 0.0 else 1.0
		current_wind = PlanetsData.sample_wind_shear(planet, global_position.y) * wind_damp
		velocity += (drag_accel + current_wind) * delta
		# Smooth aerodynamic forward cruise restoration
		velocity.x = lerpf(velocity.x, cruise + current_wind.x * 0.45, delta * 1.4)
		# Gyroscope gently damps extreme vertical oscillation
		if gyro_timer > 0.0:
			velocity.y = lerpf(velocity.y, clampf(velocity.y, -4.5, 5.0), delta * 2.2)
	else:
		# Airless Moon: zero drag, zero wind — momentum is strictly conserved!
		drag_force_n = 0.0
		current_wind = Vector2.ZERO
		velocity.x = clampf(velocity.x, 2.2, 11.5)

	velocity.y = clampf(velocity.y, -max_fall, 15.0)

	# Advance strictly on Z = 0 flight lane
	global_position.x += velocity.x * delta
	global_position.y += velocity.y * delta
	global_position.z = 0.0

	# Soft atmospheric ceiling / floor safety bounds
	if global_position.y > PlanetsData.FLIGHT_CEILING_Y:
		global_position.y = PlanetsData.FLIGHT_CEILING_Y
		velocity.y = minf(velocity.y, -0.8)
	elif global_position.y < PlanetsData.FLIGHT_FLOOR_Y:
		global_position.y = PlanetsData.FLIGHT_FLOOR_Y
		take_damage(1.0, false)
		velocity.y = maxf(velocity.y, float(planet.get("flap_impulse", 7.0)) * 0.65)

	# Thermal & Drag Heating (prominent on Venus lower deck & high-speed Jupiter dives)
	var ambient_h := float(planet.get("ambient_heat", 0.0))
	var altitude_heat := clampf((0.0 - global_position.y) / 6.0, 0.0, 1.0) * ambient_h * 0.72
	var drag_heat := clampf(drag_force_n / 135.0, 0.0, 0.45)
	var target_heat := clampf(ambient_h * 0.32 + altitude_heat + drag_heat, 0.0, 1.0)
	if shield_timer > 0.0:
		target_heat *= 0.25
	heat_level = move_toward(heat_level, target_heat, delta * (0.28 if target_heat > heat_level else 0.36))
	if heat_level >= 0.96 and shield_timer <= 0.0:
		if take_damage(0.6, true):
			heat_level = 0.55

	# Subtle live plasma shimmer if flying hot in Venus/Jupiter
	var live_plasma := maxf(_reentry_heat_override, clampf((heat_level - 0.58) * 1.4, 0.0, 0.75))
	if _plasma_mat:
		_plasma_mat.set_shader_parameter("heat_intensity", live_plasma)

	telemetry_updated.emit({
		"planet_name": str(planet.get("name", "Moon")),
		"gravity": g_real,
		"weight_kg": GameState.get_bird_weight_kg(g_real),
		"pressure_atm": current_pressure,
		"density": current_density,
		"drag_n": drag_force_n,
		"heat": maxf(heat_level, clampf(_reentry_heat_override, 0.0, 1.0)),
		"speed": velocity.length(),
		"wind": current_wind,
		"airless": is_airless,
	})


func _update_visual_rig(delta: float) -> void:
	if _rig_root == null:
		return

	# Pitch & bank expressively from flight velocity during gameplay
	if is_gameplay_active:
		var target_pitch := clampf(atan2(velocity.y, maxf(velocity.x, 3.0)), -0.58, 0.52)
		_rig_root.rotation.z = lerpf(_rig_root.rotation.z, target_pitch, delta * 9.0)
		_rig_root.rotation.x = lerpf(_rig_root.rotation.x, sin(_time * 2.4) * 0.06, delta * 5.0)
	else:
		_rig_root.rotation.z = lerpf(_rig_root.rotation.z, 0.0, delta * 5.0)

	# Wing animation: crisp Sky-like downstroke on flap, swept tuck during re-entry burn
	_flap_anim = maxf(_flap_anim - delta * 3.8, 0.0)
	var glide_angle := sin(_time * 4.5) * 0.14
	var flap_stroke := sin(_flap_anim * PI) * 1.05
	var tuck_angle := -0.55 * clampf(_reentry_heat_override, 0.0, 1.0)
	var wing_rot := glide_angle - flap_stroke + tuck_angle
	if _left_wing_pivot:
		_left_wing_pivot.rotation.x = wing_rot
		_left_wing_pivot.rotation.y = -0.35 * clampf(_reentry_heat_override, 0.0, 1.0)
	if _right_wing_pivot:
		_right_wing_pivot.rotation.x = -wing_rot
		_right_wing_pivot.rotation.y = 0.35 * clampf(_reentry_heat_override, 0.0, 1.0)

	# Invulnerability blink feedback
	_rig_root.visible = (invuln_timer <= 0.0) or (int(invuln_timer * 16.0) % 2 == 0)

	# Diegetic suit & power-up animations
	if _exo_halo and _exo_halo.visible:
		_exo_halo.rotation.x += delta * 1.1
	if _ion_rings and _ion_rings.visible:
		_ion_rings.rotation.x -= delta * 2.4
	if _shield_bubble:
		_shield_bubble.visible = shield_timer > 0.0
		if _shield_bubble.visible:
			var pulse := 1.0 + sin(_time * 6.0) * 0.03
			_shield_bubble.scale = Vector3.ONE * pulse
	if _gyro_ring:
		_gyro_ring.visible = gyro_timer > 0.0
		if _gyro_ring.visible:
			_gyro_ring.rotation.y += delta * 4.2
			_gyro_ring.rotation.x += delta * 2.1
	if _booster_particles and is_gameplay_active:
		_booster_particles.emitting = ion_boost_timer > 0.0


func apply_suit_tier(tier: int) -> void:
	if _rcs_pack:
		_rcs_pack.visible = true # Always mounted; iconic silhouette
	if _ceramic_plates:
		_ceramic_plates.visible = tier >= 2
	if _exo_halo:
		_exo_halo.visible = tier >= 3
	if _ion_rings:
		_ion_rings.visible = tier >= 4

	# Update visor & scarf emission color to reflect journey progression
	var visor_col := Color(0.75, 0.88, 1.0)
	var scarf_col := Color(1.0, 0.78, 0.42)
	match tier:
		0:
			visor_col = Color(0.72, 0.86, 1.0)
			scarf_col = Color(0.95, 0.85, 0.62)
		1:
			visor_col = Color(1.0, 0.82, 0.44)
			scarf_col = Color(1.0, 0.70, 0.34)
		2:
			visor_col = Color(1.0, 0.64, 0.22)
			scarf_col = Color(1.0, 0.86, 0.56)
		3:
			visor_col = Color(1.0, 0.86, 0.48)
			scarf_col = Color(1.0, 0.60, 0.32)
		_:
			visor_col = Color(0.45, 0.96, 1.0)
			scarf_col = Color(0.48, 0.90, 1.0)

	if _visor_mesh and _visor_mesh.material_override is StandardMaterial3D:
		var vmat := _visor_mesh.material_override as StandardMaterial3D
		vmat.albedo_color = visor_col
		vmat.emission = visor_col
	for seg in _scarf_nodes:
		if seg.material_override is StandardMaterial3D:
			var smat := seg.material_override as StandardMaterial3D
			smat.albedo_color = scarf_col
			smat.emission = scarf_col


func _build_procedural_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	# 1. Warm ivory-gold plump cosmic bird body
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.99, 0.95, 0.88)
	body_mat.roughness = 0.42
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.98, 0.86, 0.64)
	body_mat.emission_energy_multiplier = 0.22

	_body_mesh = MeshInstance3D.new()
	var body_sphere := SphereMesh.new()
	body_sphere.radius = 0.42
	body_sphere.height = 0.84
	_body_mesh.mesh = body_sphere
	_body_mesh.scale = Vector3(1.24, 0.92, 0.90)
	_body_mesh.material_override = body_mat
	_rig_root.add_child(_body_mesh)

	# Golden chest crest
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.98, 0.74, 0.32)
	gold_mat.metallic = 0.35
	gold_mat.roughness = 0.32
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.72, 0.28)
	gold_mat.emission_energy_multiplier = 0.35

	# Beak pointing along +X (CylinderMesh tapered to a tip for Godot 4 compatibility)
	var beak := MeshInstance3D.new()
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.01
	beak_mesh.bottom_radius = 0.14
	beak_mesh.height = 0.38
	beak_mesh.radial_segments = 12
	beak.mesh = beak_mesh
	beak.position = Vector3(0.62, 0.02, 0.0)
	beak.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	beak.material_override = gold_mat
	_rig_root.add_child(beak)

	# Expressive Eyes (both sides for 3D cutscene angles!)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.06, 0.08, 0.14)
	eye_mat.roughness = 0.1
	var glint_mat := StandardMaterial3D.new()
	glint_mat.albedo_color = Color(1.0, 1.0, 1.0)
	glint_mat.emission_enabled = true
	glint_mat.emission = Color(1.0, 1.0, 1.0)
	glint_mat.emission_energy_multiplier = 1.2

	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.085
		es.height = 0.17
		eye.mesh = es
		eye.position = Vector3(0.32, 0.14, side * 0.24)
		eye.material_override = eye_mat
		_rig_root.add_child(eye)

		var glint := MeshInstance3D.new()
		var gs := SphereMesh.new()
		gs.radius = 0.03
		gs.height = 0.06
		glint.mesh = gs
		glint.position = Vector3(0.38, 0.17, side * 0.27)
		glint.material_override = glint_mat
		_rig_root.add_child(glint)

	# Sky-style explorer goggles / visor across brow
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.75, 0.90, 1.0)
	visor_mat.metallic = 0.55
	visor_mat.roughness = 0.15
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.65, 0.85, 1.0)
	visor_mat.emission_energy_multiplier = 0.55

	_visor_mesh = MeshInstance3D.new()
	var visor_box := SphereMesh.new()
	visor_box.radius = 0.28
	visor_box.height = 0.30
	_visor_mesh.mesh = visor_box
	_visor_mesh.position = Vector3(0.24, 0.22, 0.0)
	_visor_mesh.scale = Vector3(0.85, 0.52, 1.12)
	_visor_mesh.material_override = visor_mat
	_rig_root.add_child(_visor_mesh)

	# Articulated Wings
	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = Color(1.0, 0.86, 0.62)
	wing_mat.roughness = 0.45
	wing_mat.emission_enabled = true
	wing_mat.emission = Color(1.0, 0.78, 0.45)
	wing_mat.emission_energy_multiplier = 0.26

	_left_wing_pivot = Node3D.new()
	_left_wing_pivot.position = Vector3(-0.02, 0.04, 0.34)
	_rig_root.add_child(_left_wing_pivot)
	var lwing := MeshInstance3D.new()
	var wmesh := BoxMesh.new()
	wmesh.size = Vector3(0.58, 0.07, 0.66)
	lwing.mesh = wmesh
	lwing.position = Vector3(-0.08, 0.0, 0.28)
	lwing.rotation = Vector3(0.0, -0.22, 0.0)
	lwing.material_override = wing_mat
	_left_wing_pivot.add_child(lwing)

	_right_wing_pivot = Node3D.new()
	_right_wing_pivot.position = Vector3(-0.02, 0.04, -0.34)
	_rig_root.add_child(_right_wing_pivot)
	var rwing := MeshInstance3D.new()
	rwing.mesh = wmesh
	rwing.position = Vector3(-0.08, 0.0, -0.28)
	rwing.rotation = Vector3(0.0, 0.22, 0.0)
	rwing.material_override = wing_mat
	_right_wing_pivot.add_child(rwing)

	# Tail feathers
	var tail := MeshInstance3D.new()
	var tmesh := PrismMesh.new()
	tmesh.size = Vector3(0.36, 0.26, 0.14)
	tail.mesh = tmesh
	tail.position = Vector3(-0.58, 0.05, 0.0)
	tail.rotation = Vector3(0.0, 0.0, PI * 0.5)
	tail.material_override = gold_mat
	_rig_root.add_child(tail)

	# Diegetic Suit Tier 0+: Twin RCS Thruster Backpack
	_rcs_pack = Node3D.new()
	_rig_root.add_child(_rcs_pack)
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.76, 0.80, 0.86)
	metal_mat.metallic = 0.65
	metal_mat.roughness = 0.3
	for s in [-0.15, 0.15]:
		var tank := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.09
		cyl.height = 0.36
		tank.mesh = cyl
		tank.position = Vector3(-0.34, 0.18, s)
		tank.rotation = Vector3(0.0, 0.0, 0.45)
		tank.material_override = metal_mat
		_rcs_pack.add_child(tank)

	# Diegetic Suit Tier 2+: Ceramic Aerogel Belly Plates
	_ceramic_plates = Node3D.new()
	_ceramic_plates.visible = false
	_rig_root.add_child(_ceramic_plates)
	var ceramic_mat := StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.95, 0.94, 0.90)
	ceramic_mat.roughness = 0.25
	var belly := MeshInstance3D.new()
	var bplate := SphereMesh.new()
	bplate.radius = 0.36
	bplate.height = 0.34
	belly.mesh = bplate
	belly.position = Vector3(0.06, -0.24, 0.0)
	belly.scale = Vector3(1.3, 0.45, 0.95)
	belly.material_override = ceramic_mat
	_ceramic_plates.add_child(belly)

	# Diegetic Suit Tier 3+: Heavy-G Golden Exo-Halo
	_exo_halo = Node3D.new()
	_exo_halo.visible = false
	_exo_halo.position = Vector3(-0.44, 0.16, 0.0)
	_rig_root.add_child(_exo_halo)
	var halo_mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.40
	halo_mesh.mesh = torus
	halo_mesh.rotation = Vector3(0.0, 0.0, PI * 0.5)
	halo_mesh.material_override = gold_mat
	_exo_halo.add_child(halo_mesh)

	# Diegetic Suit Tier 4: Deep-Space Ion Stabilizer Rings
	_ion_rings = Node3D.new()
	_ion_rings.visible = false
	_ion_rings.position = Vector3(-0.48, 0.16, 0.0)
	_rig_root.add_child(_ion_rings)
	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.albedo_color = Color(0.45, 0.95, 1.0)
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color(0.35, 0.92, 1.0)
	cyan_mat.emission_energy_multiplier = 1.6
	var ion_m := MeshInstance3D.new()
	var itorus := TorusMesh.new()
	itorus.inner_radius = 0.48
	itorus.outer_radius = 0.52
	ion_m.mesh = itorus
	ion_m.rotation = Vector3(0.0, 0.0, PI * 0.5)
	ion_m.material_override = cyan_mat
	_ion_rings.add_child(ion_m)

	# Power-up Visuals: Aerogel Heat Shield Bubble
	_shield_bubble = MeshInstance3D.new()
	_shield_bubble.visible = false
	var smesh := SphereMesh.new()
	smesh.radius = 0.88
	smesh.height = 1.76
	_shield_bubble.mesh = smesh
	var shield_mat := StandardMaterial3D.new()
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.albedo_color = Color(0.45, 0.92, 1.0, 0.24)
	shield_mat.emission_enabled = true
	shield_mat.emission = Color(0.45, 0.90, 1.0)
	shield_mat.emission_energy_multiplier = 0.8
	shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_bubble.material_override = shield_mat
	_rig_root.add_child(_shield_bubble)

	# Power-up Visuals: Gyroscope Stabilizer Ring
	_gyro_ring = MeshInstance3D.new()
	_gyro_ring.visible = false
	var gtorus := TorusMesh.new()
	gtorus.inner_radius = 0.72
	gtorus.outer_radius = 0.78
	_gyro_ring.mesh = gtorus
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.95, 0.85, 0.35)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.86, 0.32)
	gmat.emission_energy_multiplier = 1.2
	_gyro_ring.material_override = gmat
	_rig_root.add_child(_gyro_ring)

	# Custom GLSL Hypersonic Re-Entry Plasma Bow-Shock Shell
	_plasma_shell = MeshInstance3D.new()
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.70
	pmesh.height = 1.40
	_plasma_shell.mesh = pmesh
	_plasma_shell.scale = Vector3(1.36, 0.98, 1.08)
	_plasma_shell.position = Vector3(0.14, 0.0, 0.0)
	_plasma_mat = ShaderMaterial.new()
	_plasma_mat.shader = PLASMA_SHADER
	_plasma_mat.set_shader_parameter("heat_intensity", 0.0)
	_plasma_shell.material_override = _plasma_mat
	_rig_root.add_child(_plasma_shell)

	# Sky-inspired Flowing Luminescent Scarf Ribbon (6 trailing segments in world space)
	var scarf_container := Node3D.new()
	scarf_container.name = "ScarfTrail"
	scarf_container.top_level = true
	add_child(scarf_container)
	for i in range(6):
		var seg := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		var taper := lerpf(0.24, 0.07, float(i) / 5.0)
		sbox.size = Vector3(0.32, 0.04, taper)
		seg.mesh = sbox
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(1.0, 0.80, 0.45)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.76, 0.38)
		smat.emission_energy_multiplier = lerpf(1.1, 0.35, float(i) / 5.0)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color.a = lerpf(0.95, 0.35, float(i) / 5.0)
		seg.material_override = smat
		scarf_container.add_child(seg)
		_scarf_nodes.append(seg)
		_scarf_points.append(Vector3.ZERO)


func _build_particles() -> void:
	# 1. Cold-gas RCS Upward Thruster Puff (Moon)
	_rcs_up_particles = _make_particle_emitter(
		Color(0.84, 0.94, 1.0, 0.85),
		Vector3(-0.35, -1.0, 0.0),
		3.8, 0.32, 0.10, 14, true
	)
	_rcs_up_particles.position = Vector3(-0.28, -0.22, 0.0)
	_rig_root.add_child(_rcs_up_particles)

	# 2. Cold-gas RCS Retro-Brake Puff (Moon)
	_rcs_brake_particles = _make_particle_emitter(
		Color(0.84, 0.94, 1.0, 0.85),
		Vector3(1.0, -0.15, 0.0),
		4.2, 0.28, 0.09, 14, true
	)
	_rcs_brake_particles.position = Vector3(0.45, -0.05, 0.0)
	_rig_root.add_child(_rcs_brake_particles)

	# 3. Hypersonic Re-Entry Embers
	_ember_particles = _make_particle_emitter(
		Color(1.0, 0.74, 0.30, 0.95),
		Vector3(-1.0, 0.12, 0.0),
		7.5, 0.55, 0.08, 36, false
	)
	_ember_particles.position = Vector3(0.1, 0.0, 0.0)
	_rig_root.add_child(_ember_particles)

	# 4. Orbital / Ion Booster Plume
	_booster_particles = _make_particle_emitter(
		Color(0.55, 0.90, 1.0, 0.92),
		Vector3(-1.0, 0.0, 0.0),
		6.2, 0.42, 0.12, 28, false
	)
	_booster_particles.position = Vector3(-0.55, 0.06, 0.0)
	_rig_root.add_child(_booster_particles)


func _make_particle_emitter(
	col: Color,
	dir: Vector3,
	speed: float,
	lifetime: float,
	radius: float,
	amount: int,
	one_shot: bool
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 0.85 if one_shot else 0.05
	p.emitting = false
	p.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.direction = dir.normalized()
	proc.spread = 24.0
	proc.initial_velocity_min = speed * 0.75
	proc.initial_velocity_max = speed * 1.25
	proc.gravity = Vector3.ZERO
	proc.scale_min = 0.65
	proc.scale_max = 1.25
	proc.color = col
	p.process_material = proc

	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p


func _emit_rcs_puff(emitter: GPUParticles3D) -> void:
	if emitter:
		emitter.restart()
		emitter.emitting = true


func _reset_scarf() -> void:
	for i in range(_scarf_points.size()):
		_scarf_points[i] = global_position + Vector3(-0.35 * float(i + 1), 0.0, 0.0)


func _update_scarf(delta: float) -> void:
	if _scarf_nodes.is_empty():
		return
	var anchor := global_position + Vector3(-0.36, 0.12, 0.0)
	for i in range(_scarf_points.size()):
		var target := anchor if i == 0 else _scarf_points[i - 1]
		var drift := Vector3(-0.26, sin(_time * 7.0 - float(i) * 0.9) * 0.05, cos(_time * 4.2 - float(i)) * 0.03)
		var desired := target + drift
		_scarf_points[i] = _scarf_points[i].lerp(desired, clampf(delta * 20.0, 0.0, 1.0))
		_scarf_nodes[i].global_position = _scarf_points[i]
		var to_prev := target - _scarf_points[i]
		if to_prev.length_squared() > 0.0001:
			_scarf_nodes[i].rotation.z = atan2(to_prev.y, maxf(absf(to_prev.x), 0.05))


func _emit_powerups() -> void:
	powerup_changed.emit({
		"aerogel_shield": shield_timer,
		"gyro_stabilizer": gyro_timer,
		"ion_boost": ion_boost_timer,
	})
