class_name SloppyBird
extends Node3D
## Flat-Vector Geometric 3D Sloppy Bird rig (Kurzgesagt / Sky cel-toon aesthetic)
## with smooth teardrop body, distinct round head, two-tone triangular beak,
## expressive eyes + white specular circles, articulated flat-wedge wings,
## continuous ribbon trail, and bare vs iasa_suited visual states.

signal hull_changed(current_hull: int, max_hull: int)
signal powerup_changed(active_timers: Dictionary)
signal powerup_collected(kind: String)
signal gyro_wind_deflected
signal thermal_saturation_pulse(is_cryo: bool)
signal critical_crosswind_alert(active: bool, strength: float)
signal sonic_boom_triggered
signal supersonic_state_changed(active: bool)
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
var heat_level: float = 0.0
var drag_force_n: float = 0.0
var current_density: float = 0.0
var current_pressure: float = 0.0
var current_wind: Vector2 = Vector2.ZERO

# Physics Power-Up timers & Thermal State (Act II+ only)
const SHIELD_MAX_DURATION := 12.0
const GYRO_MAX_DURATION := 10.0
const ION_MAX_DURATION := 8.5
const SUPERSONIC_MAX_DURATION := 8.0
const THERMAL_DRAIN_INTERVAL := 3.5
var shield_timer: float = 0.0
var gyro_timer: float = 0.0
var ion_boost_timer: float = 0.0
var supersonic_timer: float = 0.0
var _supersonic_morph: float = 0.0
var _sonic_boom_fired: bool = false
var _sonic_boom_anim: float = 0.0
var _pre_supersonic_suit_state: int = 0
var in_vortex_zone: bool = false
var thermal_mode: String = "none"
var _thermal_drain_timer: float = 0.0
var _was_thermally_saturated: bool = false
var _gyro_deflect_pulse: float = 0.0
var _gyro_deflect_cooldown: float = 0.0
var _powerup_emit_accum: float = 0.0
var _external_gust: Vector2 = Vector2.ZERO
var _gust_strength: float = 0.0
var _was_in_critical_gust: bool = false

# Visual animation state
var _flap_anim: float = 0.0
var _reentry_heat_override: float = 0.0
var _suit_state: int = 0 # GameState.SuitState.BARE
var _time: float = 0.0
var _squish_amount: float = 0.0
var _wing_splay_override: float = -1.0
var _peck_tilt: float = 0.0
var _growth_stage: float = 1.0
var _head_look_yaw: float = 0.0
var _head_look_pitch: float = 0.0
var _squash_vec: Vector3 = Vector3.ONE
var _prev_phys_pos: Vector3 = Vector3.ZERO
var _curr_phys_pos: Vector3 = Vector3.ZERO
var _visual_pos: Vector3 = Vector3.ZERO

# Physically Accurate Dual Wingtip Vortex Wake (atmospheres) + Vacuum Plumes
const WAKE_SAMPLES := 16
var _left_wake: Array[Dictionary] = []
var _right_wake: Array[Dictionary] = []
var _left_wake_mm_inst: MultiMeshInstance3D
var _left_wake_mm: MultiMesh
var _right_wake_mm_inst: MultiMeshInstance3D
var _right_wake_mm: MultiMesh
var _wake_emit_accum: float = 0.0
var _wake_downwash: float = 0.0
var _in_vacuum_override: bool = false
var _trail_enabled: bool = true
var _trail_fade: float = 1.0
var _prev_world_pos: Vector3 = Vector3.ZERO
var effective_scroll_speed: float = 0.0
var _last_powerup_sig: String = ""

# Procedural flat-vector rig references
var _rig_root: Node3D
var _body_mesh: MeshInstance3D
var _mantle_mesh: MeshInstance3D
var _head_group: Node3D
var _tail_group: Node3D
var _left_wing_pivot: Node3D
var _right_wing_pivot: Node3D
var _suit_root: Node3D
var _eva_armor_root: Node3D
var _eva_metal_mat: StandardMaterial3D
var _eva_gold_mat: StandardMaterial3D
var _left_wing_guard: MeshInstance3D
var _right_wing_guard: MeshInstance3D
var _visor_mesh: MeshInstance3D
var _poncho_mesh: MeshInstance3D
var _thruster_pack: Node3D
var _shield_bubble: MeshInstance3D
var _gyro_gimbal_root: Node3D
var _gyro_outer_ring: MeshInstance3D
var _gyro_inner_ring: MeshInstance3D
var _gyro_ring_mat: StandardMaterial3D
var _plasma_shell: MeshInstance3D
var _plasma_mat: ShaderMaterial
var _main_rocket_nozzle: Node3D
var _sonic_boom_cone: MeshInstance3D
var _sonic_boom_cone_mat: StandardMaterial3D
var _sonic_boom_ring: MeshInstance3D
var _sonic_boom_ring_mat: StandardMaterial3D

# Particle emitters (Act II+ / RCS / Supersonic)
var _rcs_up_particles: GPUParticles3D
var _rcs_brake_particles: GPUParticles3D
var _ember_particles: GPUParticles3D
var _booster_particles: GPUParticles3D
var _vortex_rip_particles: GPUParticles3D
var _supersonic_flame_particles: GPUParticles3D


func _ready() -> void:
	_build_procedural_rig()
	_build_particles()
	configure_for_planet(PlanetsData.get_planet("earth"), 0)


func configure_for_planet(planet_data: Dictionary, _suit_tier: int = 0) -> void:
	planet = planet_data
	velocity = Vector2(float(planet.get("cruise_speed", 7.8)), 0.0)
	thermal_mode = str(planet.get("thermal_mode", "none"))
	heat_level = 0.0
	_thermal_drain_timer = 0.0
	_was_thermally_saturated = false
	invuln_timer = 0.0
	shield_timer = 0.0
	gyro_timer = 0.0
	ion_boost_timer = 0.0
	supersonic_timer = 0.0
	_supersonic_morph = 0.0
	_sonic_boom_fired = false
	_sonic_boom_anim = 0.0
	if _main_rocket_nozzle:
		_main_rocket_nozzle.visible = false
	if _sonic_boom_cone:
		_sonic_boom_cone.visible = false
	if _sonic_boom_ring:
		_sonic_boom_ring.visible = false
	if _supersonic_flame_particles:
		_supersonic_flame_particles.emitting = false
	AudioDirector.set_supersonic_roar(0.0)
	_external_gust = Vector2.ZERO
	_gust_strength = 0.0
	_was_in_critical_gust = false
	if _vortex_rip_particles:
		_vortex_rip_particles.emitting = false
	_reentry_heat_override = 0.0
	max_hull = GameState.max_hull
	current_hull = max_hull
	GameState.active_hull = current_hull

	var pid := str(planet.get("id", "earth"))
	set_growth_stage(1.0)
	apply_suit_state(GameState.get_suit_state_for_planet(pid))
	set_armor_scorch_wear(0.75 if int(planet.get("act", 1)) >= 3 else 0.0)

	if _plasma_mat:
		_plasma_mat.set_shader_parameter("core_color", planet.get("plasma_core", Color(1.0, 0.92, 0.7)))
		_plasma_mat.set_shader_parameter("edge_color", planet.get("plasma_edge", Color(1.0, 0.42, 0.12)))
		_plasma_mat.set_shader_parameter("heat_intensity", 0.0)
	if _ember_particles:
		var ecol: Color = planet.get("plasma_edge", Color(1.0, 0.62, 0.24))
		if _ember_particles.draw_pass_1 and _ember_particles.draw_pass_1.material is StandardMaterial3D:
			(_ember_particles.draw_pass_1.material as StandardMaterial3D).albedo_color = Color(ecol.r, ecol.g, ecol.b, 0.95)
		if _ember_particles.process_material is ParticleProcessMaterial:
			(_ember_particles.process_material as ParticleProcessMaterial).color = Color(ecol.r, ecol.g, ecol.b, 0.95)

	_reset_ribbon()
	sync_visual_interpolation()
	hull_changed.emit(current_hull, max_hull)
	_emit_powerups()


func apply_suit_state(state: int) -> void:
	_suit_state = state
	GameState.equipment_tier = GameState.suit_state_to_tier(state as GameState.SuitState)
	var is_suited := (state != GameState.SuitState.BARE)
	var is_eva := (state == GameState.SuitState.ARMORED_EVA)
	if _suit_root:
		_suit_root.visible = is_suited
	if _poncho_mesh:
		_poncho_mesh.visible = is_suited
	if _thruster_pack:
		_thruster_pack.visible = is_suited
	if _visor_mesh:
		_visor_mesh.visible = is_suited
	if _eva_armor_root:
		_eva_armor_root.visible = is_eva
	if _left_wing_guard:
		_left_wing_guard.visible = is_eva
	if _right_wing_guard:
		_right_wing_guard.visible = is_eva
	if not is_suited:
		clear_cutscene_pose()
		if _shield_bubble:
			_shield_bubble.visible = false
		if _gyro_gimbal_root:
			_gyro_gimbal_root.visible = false
		if _plasma_shell:
			_plasma_shell.visible = false
		if _main_rocket_nozzle:
			_main_rocket_nozzle.visible = false
		if _sonic_boom_cone:
			_sonic_boom_cone.visible = false
		if _sonic_boom_ring:
			_sonic_boom_ring.visible = false
		if _supersonic_flame_particles:
			_supersonic_flame_particles.emitting = false
		if _booster_particles:
			_booster_particles.emitting = false
		if _ember_particles:
			_ember_particles.emitting = false
		if _rcs_up_particles:
			_rcs_up_particles.emitting = false
		if _rcs_brake_particles:
			_rcs_brake_particles.emitting = false
		_reentry_heat_override = 0.0
		if _plasma_mat:
			_plasma_mat.set_shader_parameter("heat_intensity", 0.0)
	else:
		if _plasma_shell:
			_plasma_shell.visible = true


func set_vacuum_trail_mode(in_vacuum: bool) -> void:
	_in_vacuum_override = in_vacuum
	if in_vacuum:
		if _left_wake_mm_inst:
			_left_wake_mm_inst.visible = false
		if _right_wake_mm_inst:
			_right_wake_mm_inst.visible = false


func set_trail_enabled(enabled: bool) -> void:
	if enabled and not _trail_enabled and _trail_fade <= 0.01:
		_reset_ribbon()
	_trail_enabled = enabled


func set_external_gust(gust_vec: Vector2, strength: float) -> void:
	_external_gust = gust_vec
	_gust_strength = clampf(strength, 0.0, 1.8)


func set_armor_scorch_wear(amount: float) -> void:
	var w := clampf(amount, 0.0, 1.0)
	if _eva_metal_mat:
		_eva_metal_mat.albedo_color = Color(0.76, 0.80, 0.86).lerp(Color(0.58, 0.52, 0.48), w)
		_eva_metal_mat.roughness = lerpf(0.32, 0.46, w)
	if _eva_gold_mat:
		_eva_gold_mat.albedo_color = Color(0.96, 0.78, 0.30).lerp(Color(0.84, 0.60, 0.24), w)


func set_iasa_piece_visibility(poncho: bool, pack: bool, visor: bool) -> void:
	var any_piece := poncho or pack or visor
	_suit_state = GameState.SuitState.IASA_SUITED if any_piece else GameState.SuitState.BARE
	GameState.equipment_tier = "iasa_suited" if any_piece else "bare"
	if _suit_root:
		_suit_root.visible = any_piece
	if _poncho_mesh:
		_poncho_mesh.visible = poncho
	if _thruster_pack:
		_thruster_pack.visible = pack
	if _visor_mesh:
		_visor_mesh.visible = visor
	if _eva_armor_root:
		_eva_armor_root.visible = false
	if _left_wing_guard:
		_left_wing_guard.visible = false
	if _right_wing_guard:
		_right_wing_guard.visible = false
	if _booster_particles:
		_booster_particles.emitting = false
	if _ember_particles:
		_ember_particles.emitting = false
	if _rcs_up_particles:
		_rcs_up_particles.emitting = false
	if _rcs_brake_particles:
		_rcs_brake_particles.emitting = false


func set_cutscene_pose(squish: float, peck: float, wing_splay: float = -1.0) -> void:
	_squish_amount = clampf(squish, 0.0, 1.0)
	_peck_tilt = clampf(peck, 0.0, 1.0)
	_wing_splay_override = wing_splay


func clear_cutscene_pose() -> void:
	_squish_amount = 0.0
	_peck_tilt = 0.0
	_wing_splay_override = -1.0
	_head_look_yaw = 0.0
	_head_look_pitch = 0.0
	_squash_vec = Vector3.ONE
	if _head_group:
		_head_group.rotation = Vector3.ZERO
	if _rig_root:
		_rig_root.scale = Vector3(0.56, 0.66, 0.66).lerp(Vector3.ONE, _growth_stage)


func set_head_look(yaw: float, pitch: float) -> void:
	_head_look_yaw = clampf(yaw, -0.75, 0.75)
	_head_look_pitch = clampf(pitch, -0.55, 0.55)


func set_squash_stretch(s: Vector3) -> void:
	_squash_vec = Vector3(clampf(s.x, 0.45, 1.55), clampf(s.y, 0.45, 1.55), clampf(s.z, 0.45, 1.55))


func set_growth_stage(t: float) -> void:
	_growth_stage = clampf(t, 0.0, 1.0)
	if _rig_root:
		_rig_root.scale = Vector3(0.56, 0.66, 0.66).lerp(Vector3.ONE, _growth_stage)
	if _body_mesh:
		_body_mesh.scale = Vector3(0.84, 1.16, 1.18).lerp(Vector3.ONE, _growth_stage)
	if _mantle_mesh:
		_mantle_mesh.scale = Vector3(0.76, 0.86, 0.96).lerp(Vector3(0.92, 0.76, 0.88), _growth_stage)
	if _head_group:
		_head_group.scale = Vector3(1.42, 1.42, 1.42).lerp(Vector3.ONE, _growth_stage)
		_head_group.position = Vector3(0.24, 0.28, 0.0).lerp(Vector3(0.34, 0.24, 0.0), _growth_stage)
	if _left_wing_pivot:
		_left_wing_pivot.scale = Vector3(0.42, 0.68, 0.36).lerp(Vector3.ONE, _growth_stage)
	if _right_wing_pivot:
		_right_wing_pivot.scale = Vector3(0.42, 0.68, 0.36).lerp(Vector3.ONE, _growth_stage)
	if _tail_group:
		_tail_group.scale = Vector3(0.26, 0.42, 0.48).lerp(Vector3.ONE, _growth_stage)


func get_growth_stage() -> float:
	return _growth_stage


func trigger_visual_flap(with_sound: bool = true) -> void:
	_flap_anim = 1.0
	_wake_downwash = 1.0
	if with_sound:
		AudioDirector.play_flap(lerpf(1.22, 1.0, _growth_stage))


func set_cinematic_mode(cinematic: bool) -> void:
	is_cinematic = cinematic
	is_gameplay_active = not cinematic
	if not cinematic:
		global_position.z = 0.0
		rotation = Vector3.ZERO
		velocity = Vector2(float(planet.get("cruise_speed", 7.8)), 1.6)
	sync_visual_interpolation()


func set_reentry_burn(intensity: float) -> void:
	if _suit_state == GameState.SuitState.BARE:
		_reentry_heat_override = 0.0
		if _ember_particles:
			_ember_particles.emitting = false
		return
	_reentry_heat_override = clampf(intensity, 0.0, 1.4)
	if _plasma_mat:
		_plasma_mat.set_shader_parameter("heat_intensity", _reentry_heat_override)
	if _ember_particles:
		_ember_particles.emitting = _reentry_heat_override > 0.12


func set_orbital_boost(active: bool) -> void:
	if _suit_state == GameState.SuitState.BARE:
		if _booster_particles:
			_booster_particles.emitting = false
		return
	if _booster_particles:
		_booster_particles.emitting = active


func trigger_flap_or_rcs_up() -> void:
	if not is_gameplay_active:
		return
	var is_airless: bool = bool(planet.get("airless", false))
	var impulse: float = float(planet.get("flap_impulse", 7.6))
	if ion_boost_timer > 0.0:
		impulse *= 1.16

	if is_airless:
		velocity.y = clampf(velocity.y + impulse, -6.5, 7.2)
		velocity.x = clampf(velocity.x + float(planet.get("rcs_horizontal_impulse", 4.6)) * 0.28, 2.2, 11.5)
		_squash_vec = Vector3(1.08, 0.90, 1.06)
		_emit_rcs_puff(_rcs_up_particles)
		AudioDirector.play_rcs_puff()
		rcs_or_flap_triggered.emit(true)
	else:
		var rho := PlanetsData.compute_air_density(planet, global_position.y)
		var rho0 := maxf(float(planet.get("base_density_kg_m3", 1.0)), 0.001)
		var density_factor := clampf(0.88 + 0.14 * (rho / rho0), 0.82, 1.10)
		velocity.y = impulse * density_factor
		var target_vx := float(planet.get("cruise_speed", 7.8)) * (1.28 if ion_boost_timer > 0.0 else 1.0) * GameState.get_effective_pace_multiplier()
		if _gust_strength > 0.15 and gyro_timer <= 0.0:
			velocity.x = minf(velocity.x + 1.15, target_vx * 1.05)
		else:
			velocity.x = lerpf(velocity.x, target_vx, 0.35)
		_flap_anim = 1.0
		_wake_downwash = 1.0
		_squash_vec = Vector3(1.10, 0.88, 1.06)
		AudioDirector.play_flap(clampf(1.18 - PlanetsData.compute_effective_gravity(planet, global_position.y) * 0.015, 0.72, 1.25))
		rcs_or_flap_triggered.emit(false)


func trigger_rcs_counter_thrust() -> void:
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
		trigger_flap_or_rcs_up()


func fire_retro_rcs_puff() -> void:
	_emit_rcs_puff(_rcs_up_particles)
	_emit_rcs_puff(_rcs_brake_particles)


func apply_powerup(kind: String) -> void:
	match kind:
		"aerogel_shield":
			shield_timer = SHIELD_MAX_DURATION
			heat_level = 0.0
			_thermal_drain_timer = 0.0
			_was_thermally_saturated = false
		"nanobot_patch":
			current_hull = mini(current_hull + 1, max_hull)
			GameState.active_hull = current_hull
			hull_changed.emit(current_hull, max_hull)
		"gyro_stabilizer":
			gyro_timer = GYRO_MAX_DURATION
		"ion_boost":
			ion_boost_timer = ION_MAX_DURATION
		"iasa_full_suit":
			if supersonic_timer <= 0.0:
				_pre_supersonic_suit_state = _suit_state
			supersonic_timer = SUPERSONIC_MAX_DURATION
			_sonic_boom_fired = false
			_sonic_boom_anim = 0.0
			apply_suit_state(GameState.SuitState.ARMORED_EVA)
			if _main_rocket_nozzle:
				_main_rocket_nozzle.visible = true
			if _supersonic_flame_particles:
				_supersonic_flame_particles.emitting = true
			AudioDirector.play_orbital_ignition()
			supersonic_state_changed.emit(true)
	AudioDirector.play_powerup()
	_powerup_emit_accum = 0.0
	powerup_collected.emit(kind)
	_emit_powerups()


func is_supersonic() -> bool:
	return supersonic_timer > 0.0


func _get_supersonic_speed_ratio() -> float:
	if supersonic_timer <= 0.0:
		return 0.0
	var elapsed := SUPERSONIC_MAX_DURATION - supersonic_timer
	var ramp_up := clampf(elapsed / 0.72, 0.0, 1.0)
	var ramp_dn := clampf(supersonic_timer / 0.80, 0.0, 1.0)
	return minf(ramp_up, ramp_dn)


func _end_supersonic_suit() -> void:
	supersonic_timer = 0.0
	_sonic_boom_fired = false
	_sonic_boom_anim = 0.0
	if _main_rocket_nozzle:
		_main_rocket_nozzle.visible = false
	if _sonic_boom_cone:
		_sonic_boom_cone.visible = false
	if _sonic_boom_ring:
		_sonic_boom_ring.visible = false
	if _supersonic_flame_particles:
		_supersonic_flame_particles.emitting = false
	AudioDirector.set_supersonic_roar(0.0)
	invuln_timer = maxf(invuln_timer, 1.25)
	apply_suit_state(_pre_supersonic_suit_state)
	supersonic_state_changed.emit(false)
	_emit_powerups()


func take_damage(bounce_dir_y: float = 0.0, from_heat: bool = false) -> bool:
	if not is_gameplay_active or invuln_timer > 0.0 or supersonic_timer > 0.0:
		return false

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
	_squash_vec = Vector3(0.84, 1.18, 1.10)
	if not from_heat:
		velocity.y = clampf(bounce_dir_y * 5.2, -5.5, 6.2)
	AudioDirector.play_hull_hit()
	hull_changed.emit(current_hull, max_hull)

	if current_hull <= 0:
		is_gameplay_active = false
		bird_defeated.emit()
	return true


func predict_trajectory_points(num_steps: int = 18, step_dt: float = 0.055) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var sim_pos := Vector2(global_position.x, global_position.y)
	var sim_vel := velocity
	var g_world := float(planet.get("gravity_m_s2", 9.81)) * PlanetsData.WORLD_GRAVITY_SCALE
	var is_airless := bool(planet.get("airless", false))
	var max_fall := float(planet.get("max_fall_speed", 11.2))
	var pace := GameState.get_effective_pace_multiplier()
	var super_ratio := _get_supersonic_speed_ratio()
	var speed_mult := lerpf(1.28 if ion_boost_timer > 0.0 else 1.0, 2.20, super_ratio)
	var cruise := float(planet.get("cruise_speed", 7.8)) * speed_mult * pace
	var cd_mult := 0.72 if ion_boost_timer > 0.0 else 1.0
	var wind_damp := 0.0 if gyro_timer > 0.0 else 1.0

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
	_update_timers(delta)
	if is_gameplay_active:
		_prev_phys_pos = global_position
		_step_planetary_physics(delta)
		_curr_phys_pos = global_position
	else:
		_prev_phys_pos = global_position
		_curr_phys_pos = global_position


func _process(delta: float) -> void:
	_time += delta
	if is_gameplay_active:
		var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		_visual_pos = _prev_phys_pos.lerp(_curr_phys_pos, frac)
		if _rig_root:
			_rig_root.position = _visual_pos - global_position
	else:
		_visual_pos = global_position
		if _rig_root:
			_rig_root.position = Vector3.ZERO
	_update_visual_rig(delta)
	_update_ribbon(delta)


func sync_visual_interpolation() -> void:
	_prev_phys_pos = global_position
	_curr_phys_pos = global_position
	_visual_pos = global_position
	if _rig_root:
		_rig_root.position = Vector3.ZERO


func get_visual_position() -> Vector3:
	return _visual_pos if is_gameplay_active else global_position


func _update_timers(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(invuln_timer - delta, 0.0)
	_gyro_deflect_pulse = maxf(_gyro_deflect_pulse - delta * 2.2, 0.0)
	_gyro_deflect_cooldown = maxf(_gyro_deflect_cooldown - delta, 0.0)
	if shield_timer > 0.0:
		shield_timer = maxf(shield_timer - delta, 0.0)
	if gyro_timer > 0.0:
		gyro_timer = maxf(gyro_timer - delta, 0.0)
	if ion_boost_timer > 0.0:
		ion_boost_timer = maxf(ion_boost_timer - delta, 0.0)
	if supersonic_timer > 0.0:
		supersonic_timer = maxf(supersonic_timer - delta, 0.0)
		if supersonic_timer <= 0.0:
			_end_supersonic_suit()
	if _sonic_boom_anim > 0.0:
		_sonic_boom_anim = maxf(_sonic_boom_anim - delta * 1.45, 0.0)
	var any_active := (shield_timer > 0.0) or (gyro_timer > 0.0) or (ion_boost_timer > 0.0) or (supersonic_timer > 0.0)
	var sig := "%d|%d|%d|%d" % [ceili(shield_timer), ceili(gyro_timer), ceili(ion_boost_timer), ceili(supersonic_timer)]
	if any_active:
		_powerup_emit_accum += delta
		if _powerup_emit_accum >= 0.10 or sig != _last_powerup_sig:
			_powerup_emit_accum = 0.0
			_last_powerup_sig = sig
			_emit_powerups()
	elif sig != _last_powerup_sig:
		_last_powerup_sig = sig
		_powerup_emit_accum = 0.0
		_emit_powerups()


func _step_planetary_physics(delta: float) -> void:
	var g_real := PlanetsData.compute_effective_gravity(planet, global_position.y)
	var g_world := g_real * PlanetsData.WORLD_GRAVITY_SCALE
	var is_airless := bool(planet.get("airless", false))
	var max_fall := float(planet.get("max_fall_speed", 11.2))
	var pace := GameState.get_effective_pace_multiplier()
	var super_ratio := _get_supersonic_speed_ratio()
	var speed_mult := lerpf(1.28 if ion_boost_timer > 0.0 else 1.0, 2.20, super_ratio)
	var cruise := float(planet.get("cruise_speed", 7.8)) * speed_mult * pace

	velocity.y -= g_world * delta
	if is_airless and g_real < 0.05:
		# Gentle microgravity RCS stabilizer damping for Heliopause playability
		velocity.y = lerpf(velocity.y, 0.0, clampf(delta * 0.65, 0.0, 1.0))

	current_density = PlanetsData.compute_air_density(planet, global_position.y)
	current_pressure = PlanetsData.compute_pressure_atm(planet, global_position.y)

	if not is_airless:
		var cd_mult := 0.72 if ion_boost_timer > 0.0 else 1.0
		var drag_accel := PlanetsData.compute_quadratic_drag(planet, velocity, global_position.y, cd_mult)
		drag_force_n = drag_accel.length() * GameState.BIRD_MASS_KG
		var raw_wind := PlanetsData.sample_wind_shear(planet, global_position.y)
		var pid_phys := str(planet.get("id", ""))
		if pid_phys == "earth_gale":
			# Dynamic gale gust surge so players feel the storm pushing against wings
			var gust := sin(_time * 1.9) * 1.15
			raw_wind += Vector2(-0.8 + gust * 0.65, gust * 0.85)
		elif pid_phys == "mars":
			# Thin-CO2 canyon dust-gust eddies
			var mgust := sin(_time * 1.5) * 0.75
			raw_wind += Vector2(-0.55 + mgust * 0.5, cos(_time * 1.2) * 0.45)
		elif pid_phys == "neptune":
			# Scaled 2,100 km/h supersonic methane jet-stream surges (nullified by GYRO)
			var ngust := sin(_time * 2.3) * 1.35
			raw_wind += Vector2(-1.1 + ngust * 0.75, cos(_time * 1.6) * 0.65)

		var gust_active_unshielded := (_gust_strength > 0.05 and gyro_timer <= 0.0)
		if gust_active_unshielded:
			raw_wind += Vector2(_external_gust.x, _external_gust.y + sin(_time * 15.0) * 3.8 * _gust_strength)

		if gyro_timer > 0.0 or supersonic_timer > 0.0:
			# 100% nullification of crosswind gusts, turbulence jitter, & boss vortex suction
			current_wind = Vector2.ZERO
			if _vortex_rip_particles:
				_vortex_rip_particles.emitting = false
			if _was_in_critical_gust:
				_was_in_critical_gust = false
				critical_crosswind_alert.emit(false, 0.0)
			if (raw_wind.length() > 0.65 or _gust_strength > 0.05 or in_vortex_zone) and _gyro_deflect_cooldown <= 0.0:
				_gyro_deflect_pulse = 1.0
				_gyro_deflect_cooldown = 1.6
				gyro_wind_deflected.emit()
		else:
			current_wind = raw_wind
			if _vortex_rip_particles:
				_vortex_rip_particles.emitting = gust_active_unshielded
			if gust_active_unshielded and not _was_in_critical_gust:
				_was_in_critical_gust = true
				critical_crosswind_alert.emit(true, _gust_strength)
			elif not gust_active_unshielded and _was_in_critical_gust:
				_was_in_critical_gust = false
				critical_crosswind_alert.emit(false, 0.0)

		velocity += (drag_accel + current_wind) * delta
		if gust_active_unshielded:
			var decel_target := maxf(cruise * (1.0 - 0.48 * clampf(_gust_strength, 0.0, 1.2)), 3.0)
			velocity.x = lerpf(velocity.x, decel_target, delta * 4.5)
		else:
			velocity.x = lerpf(velocity.x, cruise + current_wind.x * 0.45, delta * 1.4)
		if gyro_timer > 0.0:
			velocity.y = lerpf(velocity.y, clampf(velocity.y, -4.2, 4.6), delta * 2.8)
	else:
		drag_force_n = 0.0
		current_wind = Vector2.ZERO
		velocity.x = clampf(velocity.x, 2.2, 11.5)

	velocity.y = clampf(velocity.y, -max_fall, 15.0)

	var move_x := velocity.x * (pace if is_airless else 1.0)
	global_position.x += move_x * delta
	global_position.y += velocity.y * delta
	global_position.z = 0.0

	if global_position.y > PlanetsData.FLIGHT_CEILING_Y:
		global_position.y = PlanetsData.FLIGHT_CEILING_Y
		velocity.y = minf(velocity.y, -0.8)
	elif global_position.y < PlanetsData.FLIGHT_FLOOR_Y:
		global_position.y = PlanetsData.FLIGHT_FLOOR_Y
		take_damage(1.0, false)
		velocity.y = maxf(velocity.y, float(planet.get("flap_impulse", 7.6)) * 0.65)

	if thermal_mode == "none":
		heat_level = 0.0
		_thermal_drain_timer = 0.0
		_was_thermally_saturated = false
	elif shield_timer > 0.0:
		# Bi-directional Aerogel Insulation locks thermal stress at 0% for 12s
		heat_level = 0.0
		_thermal_drain_timer = 0.0
		_was_thermally_saturated = false
	else:
		var base_rate := 1.0 / maxf(float(planet.get("thermal_fill_seconds", 20.0)), 1.0)
		var alt_mult := 1.0
		if thermal_mode == "heat":
			if global_position.y < -1.0:
				alt_mult = lerpf(1.0, 1.24, clampf((-1.0 - global_position.y) / 4.0, 0.0, 1.0))
			elif global_position.y > 1.5:
				alt_mult = lerpf(1.0, 0.72, clampf((global_position.y - 1.5) / 4.0, 0.0, 1.0))
		heat_level = clampf(heat_level + base_rate * alt_mult * delta, 0.0, 1.0)
		if heat_level >= 0.999:
			if not _was_thermally_saturated:
				_was_thermally_saturated = true
				_thermal_drain_timer = 0.0
				AudioDirector.play_chime(0, 660.0)
				thermal_saturation_pulse.emit(thermal_mode == "cryo")
			_thermal_drain_timer += delta
			if _thermal_drain_timer >= THERMAL_DRAIN_INTERVAL:
				_thermal_drain_timer = 0.0
				take_damage(0.0, true)
				thermal_saturation_pulse.emit(thermal_mode == "cryo")
		else:
			_was_thermally_saturated = false
			_thermal_drain_timer = 0.0

	# Reserve hypersonic plasma shader strictly for 3D atmospheric re-entry cutscenes (no false subsonic burn)
	if _suit_state != GameState.SuitState.BARE and _plasma_mat:
		_plasma_mat.set_shader_parameter("heat_intensity", _reentry_heat_override)

	var disp_spd: Dictionary = PlanetsData.compute_display_airspeed_kmh(
		planet, velocity, current_wind, ion_boost_timer > 0.0, _gust_strength > 0.15 and gyro_timer <= 0.0 and supersonic_timer <= 0.0, super_ratio
	)
	var disp_kmh := float(disp_spd["kmh"])
	AudioDirector.set_supersonic_roar(super_ratio * 0.95)
	if supersonic_timer > 0.0 and disp_kmh >= 1235.0 and not _sonic_boom_fired:
		_sonic_boom_fired = true
		_sonic_boom_anim = 1.0
		AudioDirector.play_sonic_boom()
		sonic_boom_triggered.emit()
	telemetry_updated.emit({
		"planet_name": str(planet.get("name", "Earth")),
		"gravity": g_real,
		"weight_kg": GameState.get_bird_weight_kg(g_real),
		"pressure_atm": current_pressure,
		"density": current_density,
		"drag_n": drag_force_n,
		"heat": maxf(heat_level, clampf(_reentry_heat_override, 0.0, 1.0)),
		"thermal_mode": thermal_mode,
		"thermal_saturated": (heat_level >= 0.999 and shield_timer <= 0.0),
		"speed": velocity.length(),
		"speed_kmh": disp_kmh,
		"speed_max_kmh": float(disp_spd["max_scale"]),
		"supersonic": supersonic_timer > 0.0,
		"mach": disp_kmh / 1234.8,
		"altitude_km": clampf((global_position.y - PlanetsData.FLIGHT_FLOOR_Y) * 1.9, 0.0, 26.0),
		"in_gust": (_gust_strength > 0.15 and gyro_timer <= 0.0 and supersonic_timer <= 0.0),
		"wind": current_wind,
		"airless": is_airless,
	})


func _update_visual_rig(delta: float) -> void:
	if _rig_root == null:
		return

	var target_morph := 1.0 if supersonic_timer > 0.0 else 0.0
	_supersonic_morph = lerpf(_supersonic_morph, target_morph, clampf(delta * 7.5, 0.0, 1.0))
	if not is_cinematic:
		_squash_vec = _squash_vec.lerp(Vector3.ONE, clampf(delta * 12.0, 0.0, 1.0))

	var growth_scale := Vector3(0.56, 0.66, 0.66).lerp(Vector3.ONE, _growth_stage)
	var sleek_scale := Vector3.ONE.lerp(Vector3(1.26, 0.80, 0.82), _supersonic_morph)
	if _squish_amount > 0.001:
		var sq := Vector3(lerpf(1.0, 0.52, _squish_amount), lerpf(1.0, 1.24, _squish_amount), lerpf(1.0, 1.28, _squish_amount))
		_rig_root.scale = _rig_root.scale.lerp(growth_scale * sleek_scale * _squash_vec * sq, clampf(delta * 18.0, 0.0, 1.0))
	else:
		_rig_root.scale = _rig_root.scale.lerp(growth_scale * sleek_scale * _squash_vec, clampf(delta * 12.0, 0.0, 1.0))

	if _head_group:
		if _growth_stage > 0.98:
			_head_group.position = Vector3(0.34, 0.24, 0.0).lerp(Vector3(0.42, 0.16, 0.0), _supersonic_morph)
		_head_group.rotation.y = lerpf(_head_group.rotation.y, _head_look_yaw, clampf(delta * 10.0, 0.0, 1.0))
		_head_group.rotation.z = lerpf(_head_group.rotation.z, _head_look_pitch, clampf(delta * 10.0, 0.0, 1.0))

	if is_gameplay_active:
		var target_pitch := clampf(atan2(velocity.y, maxf(velocity.x, 3.0)), -0.54, 0.48)
		var bank := sin(_time * 2.6) * 0.06
		if gyro_timer > 0.0:
			# Gimbal stabilizer damps pitch oscillation & locks roll level
			target_pitch = clampf(target_pitch * 0.45, -0.22, 0.22)
			bank = 0.0
		elif _gust_strength > 0.05:
			# Violent 3D pitch & roll tumble torque wobble during physical wind gusts
			target_pitch = clampf(target_pitch + sin(_time * 24.0) * 0.42 * _gust_strength, -0.92, 0.85)
			bank += cos(_time * 29.0) * 0.65 * _gust_strength
		elif str(planet.get("id", "")) == "earth_gale":
			bank += clampf(-current_wind.x * 0.09, -0.32, 0.32) + sin(_time * 5.2) * 0.08
		var pitch_rate := 16.0 if (_gust_strength > 0.05 and gyro_timer <= 0.0) else (12.0 if velocity.y > 0.0 else 7.5)
		_rig_root.rotation.z = lerpf(_rig_root.rotation.z, target_pitch, clampf(delta * pitch_rate, 0.0, 1.0))
		_rig_root.rotation.x = lerpf(_rig_root.rotation.x, bank, clampf(delta * (14.0 if _gust_strength > 0.05 else 6.0), 0.0, 1.0))
	else:
		var cine_pitch := -_peck_tilt * 0.58 if _peck_tilt > 0.001 else 0.04 * sin(_time * 1.4)
		_rig_root.rotation.z = lerpf(_rig_root.rotation.z, cine_pitch, clampf(delta * 14.0, 0.0, 1.0))
		_rig_root.rotation.x = lerpf(_rig_root.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	# Snappy flat-vector wing downstroke + natural coastal glide dihedral (tucked steady in vacuum)
	_flap_anim = maxf(_flap_anim - delta * 4.0, 0.0)
	var is_airless_world := bool(planet.get("airless", false))
	var wing_rot := 0.0
	if is_airless_world and _wing_splay_override < 0.0:
		wing_rot = -0.22 + sin(_time * 1.4) * 0.02
	else:
		var glide_angle := 0.16 + sin(_time * 3.8) * 0.10
		if str(planet.get("id", "")) == "earth_gale" and is_gameplay_active:
			glide_angle += sin(_time * 8.0) * 0.09
		var flap_stroke := pow(sin(_flap_anim * PI), 0.75) * 1.18 if _flap_anim > 0.0 else 0.0
		var tuck_angle := -0.52 * clampf(_reentry_heat_override, 0.0, 1.0)
		wing_rot = glide_angle - flap_stroke + tuck_angle
	if _wing_splay_override >= 0.0:
		if _left_wing_pivot:
			_left_wing_pivot.rotation.x = lerpf(_left_wing_pivot.rotation.x, 0.12, clampf(delta * 16.0, 0.0, 1.0))
			_left_wing_pivot.rotation.y = lerpf(_left_wing_pivot.rotation.y, _wing_splay_override, clampf(delta * 16.0, 0.0, 1.0))
		if _right_wing_pivot:
			_right_wing_pivot.rotation.x = lerpf(_right_wing_pivot.rotation.x, -0.12, clampf(delta * 16.0, 0.0, 1.0))
			_right_wing_pivot.rotation.y = lerpf(_right_wing_pivot.rotation.y, -_wing_splay_override, clampf(delta * 16.0, 0.0, 1.0))
	else:
		var delta_sweep := -0.30 * clampf(_reentry_heat_override, 0.0, 1.0) - 0.68 * _supersonic_morph
		var eff_wing_rot := lerpf(wing_rot, -0.08 + sin(_time * 28.0) * 0.02, _supersonic_morph)
		if _left_wing_pivot:
			_left_wing_pivot.rotation.x = eff_wing_rot
			_left_wing_pivot.rotation.y = lerpf(_left_wing_pivot.rotation.y, delta_sweep, clampf(delta * 12.0, 0.0, 1.0))
		if _right_wing_pivot:
			_right_wing_pivot.rotation.x = -eff_wing_rot
			_right_wing_pivot.rotation.y = lerpf(_right_wing_pivot.rotation.y, -delta_sweep, clampf(delta * 12.0, 0.0, 1.0))

	_rig_root.visible = (invuln_timer <= 0.0) or (supersonic_timer > 0.0) or (int(invuln_timer * 16.0) % 2 == 0)

	# Supersonic Prandtl-Glauert Vapor Cone & Shockwave Ring animation
	if _main_rocket_nozzle:
		_main_rocket_nozzle.visible = (supersonic_timer > 0.0)
	if _supersonic_flame_particles:
		_supersonic_flame_particles.emitting = (supersonic_timer > 0.0)
	if _sonic_boom_cone and _sonic_boom_cone_mat:
		var super_ratio_v := _get_supersonic_speed_ratio()
		var show_cone := (_sonic_boom_fired and supersonic_timer > 0.0 and super_ratio_v > 0.62) or (_sonic_boom_anim > 0.02)
		_sonic_boom_cone.visible = show_cone
		if show_cone:
			var snap_t := 1.0 - _sonic_boom_anim
			var shimmer := 0.85 + 0.15 * sin(_time * 36.0)
			var cone_alpha := clampf((0.26 * super_ratio_v + 0.48 * _sonic_boom_anim) * shimmer, 0.0, 0.72)
			_sonic_boom_cone_mat.albedo_color = Color(0.84, 0.96, 1.0, cone_alpha)
			var cone_sc := lerpf(0.75, 1.18, snap_t) if _sonic_boom_anim > 0.01 else (0.98 + 0.05 * sin(_time * 24.0))
			_sonic_boom_cone.scale = Vector3(cone_sc, 1.0, cone_sc)
	if _sonic_boom_ring and _sonic_boom_ring_mat:
		_sonic_boom_ring.visible = (_sonic_boom_anim > 0.01)
		if _sonic_boom_ring.visible:
			var expand := 1.0 - _sonic_boom_anim
			var r_sc := lerpf(0.65, 2.95, expand)
			_sonic_boom_ring.scale = Vector3(r_sc, r_sc, r_sc)
			_sonic_boom_ring.position.x = lerpf(0.28, -1.65, expand)
			_sonic_boom_ring_mat.albedo_color = Color(0.92, 0.98, 1.0, clampf(_sonic_boom_anim * 0.88, 0.0, 0.88))

	if _suit_state != GameState.SuitState.BARE:
		if _shield_bubble:
			_shield_bubble.visible = shield_timer > 0.0
			if _shield_bubble.visible:
				_shield_bubble.scale = Vector3.ONE * (1.0 + sin(_time * 6.0) * 0.03)
		if _gyro_gimbal_root:
			_gyro_gimbal_root.visible = gyro_timer > 0.0
			if _gyro_gimbal_root.visible:
				# Outer gimbal remains locked to true horizontal horizon
				_gyro_gimbal_root.rotation.z = -_rig_root.rotation.z
				_gyro_gimbal_root.scale = Vector3.ONE * (1.0 + _gyro_deflect_pulse * 0.14)
				if _gyro_inner_ring:
					_gyro_inner_ring.rotation.y += delta * 2.6
				if _gyro_ring_mat:
					var base_c := Color(0.298, 0.910, 1.0)
					_gyro_ring_mat.albedo_color = Color(base_c.lerp(Color.WHITE, _gyro_deflect_pulse * 0.75), lerpf(0.50, 0.85, _gyro_deflect_pulse))
		if _booster_particles and is_gameplay_active:
			_booster_particles.emitting = ion_boost_timer > 0.0


func _make_toon_mat(albedo: Color, rim_amount: float = 0.55, self_lit: float = 0.24) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.rim_enabled = true
	mat.rim = rim_amount
	mat.rim_tint = 0.25
	mat.emission_enabled = true
	mat.emission = albedo
	mat.emission_energy_multiplier = self_lit
	return mat


func _make_unshaded_mat(albedo: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	if alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _build_procedural_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	var mat_cream := _make_toon_mat(Color(0.99, 0.96, 0.89), 0.50, 0.28)
	var mat_cobalt := _make_toon_mat(Color(0.20, 0.50, 0.88), 0.65, 0.24)
	var mat_wing_tip := _make_toon_mat(Color(1.0, 0.64, 0.26), 0.60, 0.28)
	var mat_beak_top := _make_toon_mat(Color(1.0, 0.72, 0.22), 0.50, 0.30)
	var mat_beak_bot := _make_toon_mat(Color(0.92, 0.45, 0.16), 0.45, 0.24)
	var mat_eye_dark := _make_unshaded_mat(Color(0.07, 0.10, 0.18))
	var mat_eye_spec := _make_unshaded_mat(Color(1.0, 1.0, 1.0))

	# 1. Smooth Teardrop Body (streamlined along X: plump chest +X, tapered tail -X)
	_body_mesh = MeshInstance3D.new()
	_body_mesh.mesh = _build_teardrop_mesh(0.38, 1.08)
	_body_mesh.material_override = mat_cream
	_rig_root.add_child(_body_mesh)

	# Sleek dorsal cobalt mantle cap along the upper back
	_mantle_mesh = MeshInstance3D.new()
	_mantle_mesh.mesh = _build_teardrop_mesh(0.32, 0.96)
	_mantle_mesh.position = Vector3(-0.04, 0.10, 0.0)
	_mantle_mesh.scale = Vector3(0.92, 0.76, 0.88)
	_mantle_mesh.material_override = mat_cobalt
	_rig_root.add_child(_mantle_mesh)

	# 2. Distinct Round Head + Minimalist Crest Tuft + Beak + Eyes (grouped for chick-to-adult morphing)
	_head_group = Node3D.new()
	_head_group.name = "HeadGroup"
	_head_group.position = Vector3(0.34, 0.24, 0.0)
	_rig_root.add_child(_head_group)

	var head := MeshInstance3D.new()
	var head_sph := SphereMesh.new()
	head_sph.radius = 0.29
	head_sph.height = 0.58
	head_sph.radial_segments = 24
	head_sph.rings = 16
	head.mesh = head_sph
	head.position = Vector3.ZERO
	head.material_override = mat_cobalt
	_head_group.add_child(head)

	var crest := MeshInstance3D.new()
	crest.mesh = _build_wedge_fin_mesh(Vector3(-0.18, 0.0, 0.0), Vector3(0.06, 0.15, 0.0), Vector3(0.10, 0.0, 0.0), 0.05)
	crest.position = Vector3(-0.04, 0.26, 0.0)
	crest.material_override = mat_wing_tip
	_head_group.add_child(crest)

	# 3. Sharp Triangular Two-Tone Beak
	var beak_top := MeshInstance3D.new()
	beak_top.mesh = _build_beak_half_mesh(0.36, 0.11, true)
	beak_top.position = Vector3(0.24, 0.0, 0.0)
	beak_top.material_override = mat_beak_top
	_head_group.add_child(beak_top)

	var beak_bot := MeshInstance3D.new()
	beak_bot.mesh = _build_beak_half_mesh(0.28, 0.07, false)
	beak_bot.position = Vector3(0.24, -0.005, 0.0)
	beak_bot.material_override = mat_beak_bot
	_head_group.add_child(beak_bot)

	# 4. Large Expressive Dark Eyes with Clean White Specular Circles
	var eye_sph := SphereMesh.new()
	eye_sph.radius = 0.095
	eye_sph.height = 0.19
	eye_sph.radial_segments = 16
	eye_sph.rings = 10

	var spec_big := SphereMesh.new()
	spec_big.radius = 0.036
	spec_big.height = 0.072

	var spec_small := SphereMesh.new()
	spec_small.radius = 0.015
	spec_small.height = 0.030

	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_sph
		eye.scale = Vector3(0.92, 1.05, 0.55)
		eye.position = Vector3(0.09, 0.05, side * 0.225)
		eye.material_override = mat_eye_dark
		_head_group.add_child(eye)

		var gl1 := MeshInstance3D.new()
		gl1.mesh = spec_big
		gl1.scale = Vector3(0.9, 0.9, 0.45)
		gl1.position = Vector3(0.125, 0.085, side * 0.268)
		gl1.material_override = mat_eye_spec
		_head_group.add_child(gl1)

		var gl2 := MeshInstance3D.new()
		gl2.mesh = spec_small
		gl2.scale = Vector3(0.9, 0.9, 0.45)
		gl2.position = Vector3(0.07, 0.015, side * 0.270)
		gl2.material_override = mat_eye_spec
		_head_group.add_child(gl2)

	# 5. Articulated Flat-Wedge Wings (vibrant sky-blue + amber-coral tip)
	_left_wing_pivot = Node3D.new()
	_left_wing_pivot.position = Vector3(0.06, 0.08, 0.26)
	_rig_root.add_child(_left_wing_pivot)
	_attach_flat_wedge_wing(_left_wing_pivot, 1.0, mat_cobalt, mat_wing_tip)

	_right_wing_pivot = Node3D.new()
	_right_wing_pivot.position = Vector3(0.06, 0.08, -0.26)
	_rig_root.add_child(_right_wing_pivot)
	_attach_flat_wedge_wing(_right_wing_pivot, -1.0, mat_cobalt, mat_wing_tip)

	# 6. Crisp Geometric Tail Wedge
	_tail_group = Node3D.new()
	_tail_group.name = "TailGroup"
	_tail_group.position = Vector3(-0.54, 0.02, 0.0)
	_rig_root.add_child(_tail_group)

	var tail := MeshInstance3D.new()
	tail.mesh = _build_wedge_fin_mesh(Vector3(0.0, 0.0, 0.0), Vector3(-0.34, 0.14, 0.0), Vector3(-0.28, -0.04, 0.0), 0.07)
	tail.position = Vector3.ZERO
	tail.material_override = mat_wing_tip
	_tail_group.add_child(tail)

	# 7. Physically Accurate Dual Wingtip Vortex Wake Ribbons (pooled MultiMeshInstance3D)
	var wake_mat := StandardMaterial3D.new()
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.vertex_color_use_as_albedo = true
	wake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wquad := QuadMesh.new()
	wquad.size = Vector2(0.26, 0.085)

	_left_wake_mm = MultiMesh.new()
	_left_wake_mm.transform_format = MultiMesh.TRANSFORM_3D
	_left_wake_mm.use_colors = true
	_left_wake_mm.instance_count = WAKE_SAMPLES
	_left_wake_mm.mesh = wquad
	_left_wake_mm_inst = MultiMeshInstance3D.new()
	_left_wake_mm_inst.top_level = true
	_left_wake_mm_inst.multimesh = _left_wake_mm
	_left_wake_mm_inst.material_override = wake_mat
	add_child(_left_wake_mm_inst)

	_right_wake_mm = MultiMesh.new()
	_right_wake_mm.transform_format = MultiMesh.TRANSFORM_3D
	_right_wake_mm.use_colors = true
	_right_wake_mm.instance_count = WAKE_SAMPLES
	_right_wake_mm.mesh = wquad
	_right_wake_mm_inst = MultiMeshInstance3D.new()
	_right_wake_mm_inst.top_level = true
	_right_wake_mm_inst.multimesh = _right_wake_mm
	_right_wake_mm_inst.material_override = wake_mat
	add_child(_right_wake_mm_inst)

	# 8. IASA Equipment Root (hidden completely in Act I BARE state)
	_suit_root = Node3D.new()
	_suit_root.name = "IASASuitRoot"
	_suit_root.visible = false
	_rig_root.add_child(_suit_root)

	# Sleek Gold-Foil Poncho
	var poncho_mat := _make_toon_mat(Color(0.96, 0.74, 0.22), 0.55, 0.10)
	_poncho_mesh = MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.25
	pcyl.bottom_radius = 0.43
	pcyl.height = 0.44
	pcyl.radial_segments = 18
	_poncho_mesh.mesh = pcyl
	_poncho_mesh.position = Vector3(0.02, 0.04, 0.0)
	_poncho_mesh.rotation = Vector3(0.0, 0.0, 1.32)
	_poncho_mesh.material_override = poncho_mat
	_suit_root.add_child(_poncho_mesh)

	# Curved Tinted Flight Visor
	_visor_mesh = MeshInstance3D.new()
	var vsph := SphereMesh.new()
	vsph.radius = 0.31
	vsph.height = 0.28
	_visor_mesh.mesh = vsph
	_visor_mesh.position = Vector3(0.38, 0.28, 0.0)
	_visor_mesh.scale = Vector3(0.95, 0.56, 1.04)
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.32, 0.88, 1.0, 0.48)
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.emission_enabled = true
	vmat.emission = Color(0.45, 0.92, 1.0)
	vmat.emission_energy_multiplier = 0.55
	_visor_mesh.material_override = vmat
	_suit_root.add_child(_visor_mesh)

	# Compact Micro-Thruster Pack
	_thruster_pack = Node3D.new()
	_suit_root.add_child(_thruster_pack)
	var pod_mat := _make_toon_mat(Color(0.94, 0.96, 0.99), 0.5, 0.25)
	for s in [-0.12, 0.12]:
		var pod := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.065
		pc.bottom_radius = 0.075
		pc.height = 0.28
		pc.radial_segments = 12
		pod.mesh = pc
		pod.position = Vector3(-0.24, 0.18, s)
		pod.rotation = Vector3(0.0, 0.0, 1.35)
		pod.material_override = pod_mat
		_thruster_pack.add_child(pod)

	# Supersonic Main Rocket Thruster Nozzle + Prandtl-Glauert Vapor Cone & Sonic Boom Ring
	_main_rocket_nozzle = Node3D.new()
	_main_rocket_nozzle.name = "MainRocketNozzle"
	_main_rocket_nozzle.visible = false
	_suit_root.add_child(_main_rocket_nozzle)

	var noz_mat := _make_toon_mat(Color(0.24, 0.28, 0.36), 0.60, 0.16)
	var noz_ring_mat := _make_toon_mat(Color(0.98, 0.78, 0.26), 0.70, 0.30)
	var noz_core_mat := _make_unshaded_mat(Color(1.0, 0.88, 0.42), 0.98)

	var bell := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.14
	bc.bottom_radius = 0.24
	bc.height = 0.46
	bc.radial_segments = 16
	bell.mesh = bc
	bell.position = Vector3(-0.66, 0.02, 0.0)
	bell.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	bell.material_override = noz_mat
	_main_rocket_nozzle.add_child(bell)

	var noz_collar := MeshInstance3D.new()
	var col_c := CylinderMesh.new()
	col_c.top_radius = 0.19
	col_c.bottom_radius = 0.19
	col_c.height = 0.12
	col_c.radial_segments = 16
	noz_collar.mesh = col_c
	noz_collar.position = Vector3(-0.46, 0.02, 0.0)
	noz_collar.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	noz_collar.material_override = noz_ring_mat
	_main_rocket_nozzle.add_child(noz_collar)

	var core_glow := MeshInstance3D.new()
	var cg_s := SphereMesh.new()
	cg_s.radius = 0.16
	cg_s.height = 0.32
	core_glow.mesh = cg_s
	core_glow.position = Vector3(-0.88, 0.02, 0.0)
	core_glow.scale = Vector3(1.5, 0.85, 0.85)
	core_glow.material_override = noz_core_mat
	_main_rocket_nozzle.add_child(core_glow)

	_sonic_boom_cone = MeshInstance3D.new()
	_sonic_boom_cone.name = "PrandtlGlauertCone"
	_sonic_boom_cone.visible = false
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.08
	cone_mesh.bottom_radius = 1.62
	cone_mesh.height = 1.90
	cone_mesh.radial_segments = 24
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	_sonic_boom_cone.mesh = cone_mesh
	_sonic_boom_cone.position = Vector3(-0.22, 0.04, 0.0)
	_sonic_boom_cone.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	_sonic_boom_cone_mat = _make_unshaded_mat(Color(0.84, 0.96, 1.0), 0.38)
	_sonic_boom_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sonic_boom_cone.material_override = _sonic_boom_cone_mat
	_suit_root.add_child(_sonic_boom_cone)

	_sonic_boom_ring = MeshInstance3D.new()
	_sonic_boom_ring.name = "SonicBoomRing"
	_sonic_boom_ring.visible = false
	var sb_torus := TorusMesh.new()
	sb_torus.inner_radius = 0.92
	sb_torus.outer_radius = 1.08
	sb_torus.rings = 28
	sb_torus.ring_segments = 8
	_sonic_boom_ring.mesh = sb_torus
	_sonic_boom_ring.position = Vector3(0.20, 0.04, 0.0)
	_sonic_boom_ring.rotation = Vector3(0.0, 0.0, PI * 0.5)
	_sonic_boom_ring_mat = _make_unshaded_mat(Color(0.92, 0.98, 1.0), 0.78)
	_sonic_boom_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sonic_boom_ring.material_override = _sonic_boom_ring_mat
	_suit_root.add_child(_sonic_boom_ring)

	# Act II+ Power-Up Visuals & Plasma Bow-Shock Shell
	_shield_bubble = MeshInstance3D.new()
	_shield_bubble.visible = false
	var smesh := SphereMesh.new()
	smesh.radius = 0.88
	smesh.height = 1.76
	_shield_bubble.mesh = smesh
	var shield_mat := _make_unshaded_mat(Color(0.45, 0.92, 1.0), 0.24)
	shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_bubble.material_override = shield_mat
	_suit_root.add_child(_shield_bubble)

	# Translucent Cyan Holographic Gimbal / Artificial-Horizon Ring
	_gyro_gimbal_root = Node3D.new()
	_gyro_gimbal_root.visible = false
	_suit_root.add_child(_gyro_gimbal_root)

	_gyro_ring_mat = _make_unshaded_mat(Color(0.298, 0.910, 1.0), 0.50)
	_gyro_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_gyro_outer_ring = MeshInstance3D.new()
	var gtorus := TorusMesh.new()
	gtorus.inner_radius = 0.78
	gtorus.outer_radius = 0.82
	gtorus.rings = 28
	gtorus.ring_segments = 8
	_gyro_outer_ring.mesh = gtorus
	_gyro_outer_ring.material_override = _gyro_ring_mat
	_gyro_gimbal_root.add_child(_gyro_outer_ring)

	var hbar_mesh := BoxMesh.new()
	hbar_mesh.size = Vector3(0.20, 0.03, 0.03)
	for side_x in [-0.90, 0.90]:
		var htick := MeshInstance3D.new()
		htick.mesh = hbar_mesh
		htick.position = Vector3(side_x, 0.0, 0.0)
		htick.material_override = _gyro_ring_mat
		_gyro_gimbal_root.add_child(htick)

	_gyro_inner_ring = MeshInstance3D.new()
	var ginner := TorusMesh.new()
	ginner.inner_radius = 0.68
	ginner.outer_radius = 0.71
	ginner.rings = 24
	ginner.ring_segments = 6
	_gyro_inner_ring.mesh = ginner
	_gyro_inner_ring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	_gyro_inner_ring.material_override = _gyro_ring_mat
	_gyro_gimbal_root.add_child(_gyro_inner_ring)

	# 9. Thin Metal Exosuit Armor (ARMORED_EVA: Moon, Venus, Space Transits, Outer Giants)
	_eva_armor_root = Node3D.new()
	_eva_armor_root.name = "EVAMetalArmor"
	_eva_armor_root.visible = false
	_suit_root.add_child(_eva_armor_root)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.76, 0.80, 0.86)
	metal_mat.metallic = 0.72
	metal_mat.roughness = 0.32
	metal_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	metal_mat.rim_enabled = true
	metal_mat.rim = 0.45
	_eva_metal_mat = metal_mat

	var gold_trim_mat := StandardMaterial3D.new()
	gold_trim_mat.albedo_color = Color(0.96, 0.78, 0.30)
	gold_trim_mat.metallic = 0.80
	gold_trim_mat.roughness = 0.28
	gold_trim_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	gold_trim_mat.rim_enabled = true
	gold_trim_mat.rim = 0.55
	_eva_gold_mat = gold_trim_mat

	# Form-fitting curved dorsal & ventral titanium plates
	var dorsal_plate := MeshInstance3D.new()
	var d_cyl := CylinderMesh.new()
	d_cyl.top_radius = 0.28
	d_cyl.bottom_radius = 0.37
	d_cyl.height = 0.52
	d_cyl.radial_segments = 16
	dorsal_plate.mesh = d_cyl
	dorsal_plate.position = Vector3(-0.02, 0.08, 0.0)
	dorsal_plate.rotation = Vector3(0.0, 0.0, 1.38)
	dorsal_plate.scale = Vector3(0.84, 1.0, 0.94)
	dorsal_plate.material_override = metal_mat
	_eva_armor_root.add_child(dorsal_plate)

	var spine_trim := MeshInstance3D.new()
	var sp_box := BoxMesh.new()
	sp_box.size = Vector3(0.50, 0.05, 0.11)
	spine_trim.mesh = sp_box
	spine_trim.position = Vector3(-0.04, 0.31, 0.0)
	spine_trim.rotation = Vector3(0.0, 0.0, 0.18)
	spine_trim.material_override = gold_trim_mat
	_eva_armor_root.add_child(spine_trim)

	# Sealed gold-alloy helmet collar
	var collar := MeshInstance3D.new()
	var c_torus := TorusMesh.new()
	c_torus.inner_radius = 0.22
	c_torus.outer_radius = 0.265
	c_torus.rings = 20
	c_torus.ring_segments = 8
	collar.mesh = c_torus
	collar.position = Vector3(0.28, 0.17, 0.0)
	collar.rotation = Vector3(0.0, 0.0, -0.45)
	collar.material_override = gold_trim_mat
	_eva_armor_root.add_child(collar)

	# Thin metallic wing-edge guards attached to articulated wing pivots
	var wg_box := BoxMesh.new()
	wg_box.size = Vector3(0.14, 0.045, 0.52)
	_left_wing_guard = MeshInstance3D.new()
	_left_wing_guard.mesh = wg_box
	_left_wing_guard.position = Vector3(0.06, 0.01, 0.28)
	_left_wing_guard.material_override = metal_mat
	_left_wing_guard.visible = false
	_left_wing_pivot.add_child(_left_wing_guard)

	_right_wing_guard = MeshInstance3D.new()
	_right_wing_guard.mesh = wg_box
	_right_wing_guard.position = Vector3(0.06, 0.01, -0.28)
	_right_wing_guard.material_override = metal_mat
	_right_wing_guard.visible = false
	_right_wing_pivot.add_child(_right_wing_guard)

	_plasma_shell = MeshInstance3D.new()
	_plasma_shell.visible = false
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 0.06
	pmesh.bottom_radius = 0.86
	pmesh.height = 1.95
	pmesh.radial_segments = 20
	pmesh.rings = 8
	_plasma_shell.mesh = pmesh
	_plasma_shell.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	_plasma_shell.position = Vector3(0.18, 0.0, 0.0)
	_plasma_mat = ShaderMaterial.new()
	_plasma_mat.shader = PLASMA_SHADER
	_plasma_mat.set_shader_parameter("heat_intensity", 0.0)
	_plasma_shell.material_override = _plasma_mat
	_suit_root.add_child(_plasma_shell)


func _attach_flat_wedge_wing(pivot: Node3D, z_sign: float, main_mat: Material, tip_mat: Material) -> void:
	var root_w := MeshInstance3D.new()
	root_w.mesh = _build_wing_wedge_mesh(0.44, 0.56 * z_sign, 0.05)
	root_w.material_override = main_mat
	pivot.add_child(root_w)

	var tip_w := MeshInstance3D.new()
	tip_w.mesh = _build_wing_wedge_mesh(0.24, 0.28 * z_sign, 0.04)
	tip_w.position = Vector3(-0.18, 0.002, 0.52 * z_sign)
	tip_w.material_override = tip_mat
	pivot.add_child(tip_w)


func _build_teardrop_mesh(max_r: float, length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rings := 16
	var segs := 20
	var half_l := length * 0.5

	for i in range(rings):
		var u0 := float(i) / float(rings)
		var u1 := float(i + 1) / float(rings)
		# Teardrop profile: rounded front (u=1 -> +X), sleek tapered tail (u=0 -> -X)
		var x0 := lerpf(-half_l, half_l, u0)
		var x1 := lerpf(-half_l, half_l, u1)
		var r0 := max_r * pow(sin(u0 * PI), 0.72) * lerpf(0.48, 1.12, u0)
		var r1 := max_r * pow(sin(u1 * PI), 0.72) * lerpf(0.48, 1.12, u1)

		for j in range(segs):
			var a0 := float(j) / float(segs) * TAU
			var a1 := float(j + 1) / float(segs) * TAU
			var p00 := Vector3(x0, cos(a0) * r0 * 0.86, sin(a0) * r0 * 0.90)
			var p01 := Vector3(x0, cos(a1) * r0 * 0.86, sin(a1) * r0 * 0.90)
			var p10 := Vector3(x1, cos(a0) * r1 * 0.86, sin(a0) * r1 * 0.90)
			var p11 := Vector3(x1, cos(a1) * r1 * 0.86, sin(a1) * r1 * 0.90)

			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


func _build_beak_half_mesh(len_x: float, height_y: float, is_top: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sign_y := 1.0 if is_top else -1.0
	var tip := Vector3(len_x, 0.0, 0.0)
	var b_top := Vector3(0.0, height_y * sign_y, 0.0)
	var b_left := Vector3(0.0, 0.0, 0.11)
	var b_right := Vector3(0.0, 0.0, -0.11)

	if is_top:
		_add_tri(st, tip, b_left, b_top)
		_add_tri(st, tip, b_top, b_right)
		_add_tri(st, tip, b_right, b_left)
		_add_tri(st, b_top, b_left, b_right)
	else:
		_add_tri(st, tip, b_top, b_left)
		_add_tri(st, tip, b_right, b_top)
		_add_tri(st, tip, b_left, b_right)
		_add_tri(st, b_top, b_right, b_left)
	return st.commit()


func _build_wing_wedge_mesh(chord: float, span_z: float, half_t: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lead_in := Vector3(chord * 0.5, 0.0, 0.0)
	var trail_in := Vector3(-chord * 0.5, 0.0, 0.0)
	var lead_out := Vector3(-chord * 0.05, 0.0, span_z)
	var trail_out := Vector3(-chord * 0.65, 0.0, span_z)
	var off := Vector3(0.0, half_t, 0.0)

	# Top & Bottom flat-vector faces + perimeter bevel
	var a := lead_in + off
	var b := trail_in + off
	var c := trail_out + off
	var d := lead_out + off
	var e := lead_in - off
	var f := trail_in - off
	var g := trail_out - off
	var h := lead_out - off

	if span_z >= 0.0:
		_add_quad(st, a, d, c, b)
		_add_quad(st, e, f, g, h)
		_add_quad(st, a, e, h, d)
		_add_quad(st, d, h, g, c)
		_add_quad(st, c, g, f, b)
		_add_quad(st, b, f, e, a)
	else:
		_add_quad(st, a, b, c, d)
		_add_quad(st, e, h, g, f)
		_add_quad(st, a, d, h, e)
		_add_quad(st, d, c, g, h)
		_add_quad(st, c, b, f, g)
		_add_quad(st, b, a, e, f)
	return st.commit()


func _build_wedge_fin_mesh(p0: Vector3, p1: Vector3, p2: Vector3, half_z: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_off := Vector3(0.0, 0.0, half_z)
	var f0 := p0 + z_off
	var f1 := p1 + z_off
	var f2 := p2 + z_off
	var b0 := p0 - z_off
	var b1 := p1 - z_off
	var b2 := p2 - z_off

	_add_tri(st, f0, f1, f2)
	_add_tri(st, b0, b2, b1)
	_add_quad(st, f0, b0, b1, f1)
	_add_quad(st, f1, b1, b2, f2)
	_add_quad(st, f2, b2, b0, f0)
	return st.commit()


func _add_tri(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3) -> void:
	var n := (v1 - v0).cross(v2 - v0).normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	st.set_normal(n)
	st.add_vertex(v0)
	st.set_normal(n)
	st.add_vertex(v1)
	st.set_normal(n)
	st.add_vertex(v2)


func _add_quad(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3) -> void:
	_add_tri(st, v0, v1, v2)
	_add_tri(st, v0, v2, v3)


func _build_particles() -> void:
	_rcs_up_particles = _make_particle_emitter(
		Color(0.84, 0.94, 1.0, 0.85),
		Vector3(-0.35, -1.0, 0.0),
		3.8, 0.32, 0.10, 10, true
	)
	_rcs_up_particles.position = Vector3(-0.28, -0.22, 0.0)
	_rig_root.add_child(_rcs_up_particles)

	_rcs_brake_particles = _make_particle_emitter(
		Color(0.84, 0.94, 1.0, 0.85),
		Vector3(1.0, -0.15, 0.0),
		4.2, 0.28, 0.09, 10, true
	)
	_rcs_brake_particles.position = Vector3(0.45, -0.05, 0.0)
	_rig_root.add_child(_rcs_brake_particles)

	_ember_particles = _make_particle_emitter(
		Color(1.0, 0.74, 0.30, 0.95),
		Vector3(-1.0, 0.12, 0.0),
		7.5, 0.55, 0.08, 20, false
	)
	_ember_particles.position = Vector3(0.1, 0.0, 0.0)
	_rig_root.add_child(_ember_particles)

	_booster_particles = _make_particle_emitter(
		Color(0.55, 0.90, 1.0, 0.92),
		Vector3(-1.0, 0.0, 0.0),
		6.2, 0.42, 0.12, 16, false
	)
	_booster_particles.position = Vector3(-0.55, 0.06, 0.0)
	_rig_root.add_child(_booster_particles)

	_vortex_rip_particles = _make_particle_emitter(
		Color(0.86, 0.97, 1.0, 0.85),
		Vector3(-1.0, 0.06, 0.0),
		16.5, 0.36, 0.055, 22, false
	)
	_vortex_rip_particles.position = Vector3(0.45, 0.0, 0.0)
	_rig_root.add_child(_vortex_rip_particles)

	_supersonic_flame_particles = _make_particle_emitter(
		Color(1.0, 0.64, 0.16, 0.96),
		Vector3(-1.0, 0.0, 0.0),
		15.5, 0.34, 0.18, 28, false
	)
	_supersonic_flame_particles.position = Vector3(-0.92, 0.02, 0.0)
	_rig_root.add_child(_supersonic_flame_particles)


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
	proc.scale_min = 0.55
	proc.scale_max = 1.45
	proc.color = col
	p.process_material = proc

	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var mat := _make_unshaded_mat(col, col.a)
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p


func _emit_rcs_puff(emitter: GPUParticles3D) -> void:
	if emitter:
		emitter.restart()
		emitter.emitting = true


func _reset_ribbon() -> void:
	_left_wake.clear()
	_right_wake.clear()
	_wake_emit_accum = 0.0
	_wake_downwash = 0.0
	_prev_world_pos = global_position
	var l_tip := global_position + Vector3(-0.22, 0.04, 0.65)
	var r_tip := global_position + Vector3(-0.22, 0.04, -0.65)
	for i in range(WAKE_SAMPLES):
		_left_wake.append({"pos": l_tip + Vector3(-0.18 * float(i), 0.0, 0.0), "vel": Vector3(-5.0, 0.0, 0.0), "age": float(i) * 0.04})
		_right_wake.append({"pos": r_tip + Vector3(-0.18 * float(i), 0.0, 0.0), "vel": Vector3(-5.0, 0.0, 0.0), "age": float(i) * 0.04})


func _update_ribbon(delta: float) -> void:
	if _left_wake_mm == null or _right_wake_mm == null:
		return
	var in_vacuum := _in_vacuum_override or bool(planet.get("airless", false))
	if in_vacuum:
		_left_wake_mm_inst.visible = false
		_right_wake_mm_inst.visible = false
		_prev_world_pos = global_position
		return

	if _left_wake.is_empty():
		_reset_ribbon()

	var frame_speed := (global_position - _prev_world_pos).length() / maxf(delta, 0.0001)
	_prev_world_pos = global_position
	var bird_vel_len := velocity.length() if is_gameplay_active else frame_speed
	var rel_airspeed := absf(effective_scroll_speed) + bird_vel_len
	var should_emit := _trail_enabled and (rel_airspeed > 1.25)

	if should_emit:
		_trail_fade = minf(_trail_fade + delta * 4.0, 1.0)
	else:
		_trail_fade = maxf(_trail_fade - delta / 0.35, 0.0)

	if _trail_fade <= 0.001:
		_left_wake_mm_inst.visible = false
		_right_wake_mm_inst.visible = false
		return

	_left_wake_mm_inst.visible = true
	_right_wake_mm_inst.visible = true

	_wake_downwash = maxf(_wake_downwash - delta * 2.8, 0.0)
	var rho := current_density if is_gameplay_active else float(planet.get("base_density_kg_m3", 1.225))
	var rho_ratio := clampf(rho / 1.225, 0.0, 1.45)

	# Advect existing wake parcels with local wind & turbulent diffusion
	for i in range(WAKE_SAMPLES):
		var lp: Dictionary = _left_wake[i]
		var rp: Dictionary = _right_wake[i]
		lp["pos"] = (lp["pos"] as Vector3) + (lp["vel"] as Vector3) * delta
		rp["pos"] = (rp["pos"] as Vector3) + (rp["vel"] as Vector3) * delta
		lp["age"] = float(lp["age"]) + delta
		rp["age"] = float(rp["age"]) + delta

	# Emit fresh wingtip vortex parcels ONLY while moving above airspeed threshold
	if should_emit:
		_wake_emit_accum += delta
		if _wake_emit_accum >= 0.028:
			_wake_emit_accum = 0.0
			for i in range(WAKE_SAMPLES - 1, 0, -1):
				_left_wake[i] = _left_wake[i - 1].duplicate()
				_right_wake[i] = _right_wake[i - 1].duplicate()
			var l_world := _left_wing_pivot.global_position + Vector3(-0.22, 0.0, 0.56) if _left_wing_pivot else global_position + Vector3(-0.22, 0.04, 0.65)
			var r_world := _right_wing_pivot.global_position + Vector3(-0.22, 0.0, -0.56) if _right_wing_pivot else global_position + Vector3(-0.22, 0.04, -0.65)
			var base_vx := -rel_airspeed * 0.42 + current_wind.x * 0.65
			var downwash_vy := -1.85 * _wake_downwash + current_wind.y * 0.45
			_left_wake[0] = {"pos": l_world, "vel": Vector3(base_vx, downwash_vy, 0.42 * _wake_downwash), "age": 0.0}
			_right_wake[0] = {"pos": r_world, "vel": Vector3(base_vx, downwash_vy, -0.42 * _wake_downwash), "age": 0.0}

	var base_col := Color(0.98, 0.96, 0.92) if _suit_state == GameState.SuitState.BARE else Color(0.84, 0.96, 1.0)
	if str(planet.get("id", "")) == "venus":
		base_col = Color(1.0, 0.88, 0.56)
	var max_alpha := clampf(0.11 + rho_ratio * 0.36, 0.06, 0.56) * _trail_fade

	_apply_wake_multimesh(_left_wake_mm, _left_wake, base_col, max_alpha)
	_apply_wake_multimesh(_right_wake_mm, _right_wake, base_col, max_alpha)


func _apply_wake_multimesh(mm: MultiMesh, parcels: Array[Dictionary], col: Color, max_alpha: float) -> void:
	for i in range(WAKE_SAMPLES):
		var t := float(i) / float(WAKE_SAMPLES - 1)
		var p: Vector3 = parcels[i]["pos"]
		var next_p: Vector3 = parcels[i - 1]["pos"] if i > 0 else p + Vector3(0.24, 0.0, 0.0)
		var dir := next_p - p
		var ang := atan2(dir.y, dir.x) if dir.length_squared() > 0.0001 else 0.0
		# Turbulent diffusion widens slightly while density-scaled alpha fades smoothly
		var spread := lerpf(0.65, 1.65, t)
		var b := Basis(Vector3.BACK, ang).scaled(Vector3(1.0, spread, 1.0))
		mm.set_instance_transform(i, Transform3D(b, p))
		mm.set_instance_color(i, Color(col.r, col.g, col.b, max_alpha * pow(1.0 - t, 1.35)))


func _emit_powerups() -> void:
	powerup_changed.emit({
		"aerogel_shield": shield_timer,
		"gyro_stabilizer": gyro_timer,
		"ion_boost": ion_boost_timer,
		"iasa_full_suit": supersonic_timer,
	})
