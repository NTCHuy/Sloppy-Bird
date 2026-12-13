class_name CinemaDirector
extends Node
## Controls the seamless 2D-to-3D Match-Cut Camera3D inside the single unified 3D world.
## Handles Title Orbit, Coastal / Stage Intro, Orbital Escape, Interplanetary Transit,
## Hypersonic Atmospheric Re-Entry Burn, Boss 3-second sweeps, and Hold-to-Skip.

signal cutscene_started(kind: String, caption: String, subtitle: String, skippable: bool)
signal cutscene_caption_updated(caption: String, subtitle: String)
signal skip_progress_changed(progress: float)
signal cutscene_finished(kind: String)
signal visor_hud_boot_triggered
signal act_title_card_requested(roman: String, title: String, badge_text: String)
signal freeplay_intro_env_updated(sky_top: Color, sky_mid: Color, sky_horizon: Color, ground_col: Color, sun_dir: Vector3, sun_energy: float, show_backdrop: bool)

enum Mode {
	TITLE_ORBIT,
	GAMEPLAY,
	PROLOGUE,
	STAGE_INTRO,
	FREEPLAY_INTRO,
	LUNAR_RETRO_DESCENT,
	ORBITAL_ESCAPE,
	INTERPLANETARY_TRANSIT,
	INTER_ACT_TRANSIT,
	ICE_GIANT_SKIM,
	ACT_THREE_FINALE,
	REENTRY_BURN,
	BOSS_INTRO,
	BOSS_DEFEAT,
	IASA_WINDOW_SLAM,
	IASA_SUITING_UP,
}

var mode: Mode = Mode.TITLE_ORBIT
var camera: Camera3D
var bird: SloppyBird
var boss_focus_pos: Vector3 = Vector3.ZERO
var _voyager_focus_pos: Vector3 = Vector3.ZERO

var _elapsed: float = 0.0
var _duration: float = 1.0
var _kind_name: String = ""
var _skippable: bool = false
var _skip_hold: float = 0.0
var _is_holding_skip: bool = false
var _shake_intensity: float = 0.0
var _shake_trauma: float = 0.0
var _shake_time: float = 0.0
var _intro_anchor_x: float = 0.0
var _facility_pos: Vector3 = Vector3.ZERO
var _iasa_tower: Node3D
var _radar_dish_pivot: Node3D
var _feather_smudge: Node3D
var _smudge_feathers: Array[MeshInstance3D] = []
var _console_keys: Array[MeshInstance3D] = []
var _holo_orbit_imm: ImmediateMesh
var _holo_probe: Node3D
var _holo_ring_mat: StandardMaterial3D
var _scientists: Array[Node3D] = []
var _workbench_perch_local: Vector3 = Vector3(4.6, -0.82, -3.4)
var _slam_start_pos: Vector3 = Vector3.ZERO
var _cues_fired: Dictionary = {}
var _reentry_peak: float = 1.25
var _blend_start_pos: Vector3 = Vector3.ZERO
var _blend_start_look: Vector3 = Vector3.ZERO
var _blend_start_fov: float = 46.0
var _transition_blend: float = 1.0
var _transition_tween: Tween
var _rng := RandomNumberGenerator.new()

# Earth Freeplay 4-Beat 3D Cinematic Intro set (built lazily, pooled/reused)
var _fp_intro_root: Node3D
var _fp_billboard: Node3D
var _fp_egg_top: Node3D
var _fp_egg_bot: Node3D
var _fp_nest_shadow: MeshInstance3D
var _fp_intro_rotors: Array[Node3D] = []
var _fp_summer_beams: Node3D
var _fp_spring_particles: GPUParticles3D
var _fp_autumn_particles: GPUParticles3D
var _fp_winter_particles: GPUParticles3D
var _fp_intro_skipped: bool = false
var _fp_last_flap_time: float = -1.0

const GAMEPLAY_CAM_OFFSET := Vector3(4.6, 0.35, 16.2)
const GAMEPLAY_LOOK_OFFSET := Vector3(4.6, 0.25, 0.0)
const GAMEPLAY_FOV := 46.0


func _ready() -> void:
	_rng.randomize()


func setup(cam: Camera3D, bird_ref: SloppyBird) -> void:
	camera = cam
	bird = bird_ref


func set_title_orbit() -> void:
	_begin_camera_transition(0.85)
	mode = Mode.TITLE_ORBIT
	_elapsed = 0.0
	_shake_intensity = 0.0
	_skippable = false
	_skip_hold = 0.0
	hide_freeplay_intro(false)
	if bird:
		bird.set_growth_stage(1.0)
		bird.set_head_look(0.0, 0.0)
		bird.set_squash_stretch(Vector3.ONE)
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.BARE)
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
		bird.set_vacuum_trail_mode(false)
		bird.set_trail_enabled(true)
	AudioDirector.set_reentry_intensity(0.0)


func enter_gameplay_lock(instant: bool = false) -> void:
	if instant:
		if _transition_tween and _transition_tween.is_valid():
			_transition_tween.kill()
		_transition_blend = 1.0
	else:
		_begin_camera_transition(0.65)
	mode = Mode.GAMEPLAY
	_shake_intensity = 0.0
	_skippable = false
	_skip_hold = 0.0
	if bird:
		bird.set_growth_stage(1.0)
		bird.set_head_look(0.0, 0.0)
		bird.set_squash_stretch(Vector3.ONE)
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
		bird.set_vacuum_trail_mode(false)
		bird.set_trail_enabled(true)
		bird.apply_suit_state(GameState.get_suit_state_for_planet(str(bird.planet.get("id", "earth"))))
		bird.set_cinematic_mode(false)
	AudioDirector.set_reentry_intensity(0.0)


func _begin_camera_transition(duration: float = 0.75) -> void:
	if camera == null:
		return
	_blend_start_pos = camera.global_position
	_blend_start_fov = camera.fov
	_blend_start_look = camera.global_position - camera.global_transform.basis.z * 12.0
	if _transition_tween and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_blend = 0.0
	_transition_tween = create_tween()
	_transition_tween.tween_property(self, "_transition_blend", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _apply_camera_pose(target_pos: Vector3, target_look: Vector3, target_fov: float) -> void:
	if _transition_blend < 0.999:
		camera.global_position = _blend_start_pos.lerp(target_pos, _transition_blend)
		camera.fov = lerpf(_blend_start_fov, target_fov, _transition_blend)
		_apply_look_with_shake(_blend_start_look.lerp(target_look, _transition_blend))
	else:
		camera.global_position = target_pos
		camera.fov = target_fov
		_apply_look_with_shake(target_look)


func trigger_shake(amount: float) -> void:
	_shake_trauma = clampf(maxf(_shake_trauma, amount * 2.2), 0.0, 1.0)


func add_trauma(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)


func set_skip_held(held: bool) -> void:
	if not _skippable:
		_is_holding_skip = false
		_skip_hold = 0.0
		return
	_is_holding_skip = held
	if not held:
		_skip_hold = 0.0
		skip_progress_changed.emit(0.0)


func play_prologue(planet: Dictionary) -> void:
	mode = Mode.PROLOGUE
	_kind_name = "prologue"
	_elapsed = 0.0
	_duration = 5.6
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(0.0, -2.2, 0.0)
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
	AudioDirector.play_chime(0, 293.66)
	cutscene_started.emit(
		_kind_name,
		str(planet.get("entry_caption", "")),
		"MOON · 1.62 m/s² · 0.0 atm",
		true
	)


func play_stage_intro(planet: Dictionary) -> void:
	_begin_camera_transition(0.6)
	mode = Mode.STAGE_INTRO
	_kind_name = "stage_intro"
	_elapsed = 0.0
	var pid := str(planet.get("id", "earth"))
	var is_act1 := GameState.is_act_one(pid)
	_duration = 1.65 if is_act1 else 2.6
	_skippable = not is_act1
	_skip_hold = 0.0
	if bird:
		_intro_anchor_x = bird.global_position.x
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(_intro_anchor_x, 0.8, 0.0)
		if is_act1:
			GameState.set_suit_state(GameState.SuitState.BARE)
			bird.apply_suit_state(GameState.SuitState.BARE)
			bird.set_orbital_boost(false)
			bird.set_vacuum_trail_mode(false)
		bird.set_reentry_burn(0.0)
		bird.set_trail_enabled(true)

	if is_act1:
		# Wordless Act I coastal sweep: zero telemetry or caption text!
		cutscene_started.emit(_kind_name, "", "", false)
	else:
		var g := float(planet.get("gravity_m_s2", 9.81))
		var p := float(planet.get("pressure_atm", 1.0))
		var p_txt := "0" if p < 0.0005 else ("%.3f" % p if p < 0.1 else "%.1f" % p)
		var w := GameState.get_bird_weight_kg(g)
		cutscene_started.emit(
			_kind_name,
			str(planet.get("entry_caption", "")),
			"CH.%d %s · %.2f m/s² · %.1f kg · %s atm" % [
				int(planet.get("chapter", 1)),
				str(planet.get("name", "")).to_upper(),
				g, w, p_txt,
			],
			true
		)


func play_orbital_escape(planet: Dictionary) -> void:
	_begin_camera_transition(0.75)
	mode = Mode.ORBITAL_ESCAPE
	_kind_name = "orbital_escape"
	_elapsed = 0.0
	var pid := str(planet.get("id", "earth"))
	var is_act1 := GameState.is_act_one(pid)
	_duration = 2.4 if is_act1 else 3.4
	_skippable = not is_act1
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		if not is_act1:
			bird.apply_suit_state(GameState.SuitState.ARMORED_EVA)
			bird.set_vacuum_trail_mode(true)
			bird.set_orbital_boost(true)
		else:
			GameState.set_suit_state(GameState.SuitState.BARE)
			bird.apply_suit_state(GameState.SuitState.BARE)
			bird.set_orbital_boost(false)
			bird.set_vacuum_trail_mode(false)
		bird.set_reentry_burn(0.0)
		bird.set_trail_enabled(true)
	if is_act1:
		AudioDirector.play_chime(4, 392.0)
		cutscene_started.emit(_kind_name, "", "", false)
	else:
		AudioDirector.play_orbital_ignition()
		cutscene_started.emit(
			_kind_name,
			str(planet.get("escape_caption", "Ascending past the glowing limb...")),
			"ORBITAL ESCAPE · %s CLEARED" % str(planet.get("name", "")).to_upper(),
			true
		)


func play_interplanetary_transit(next_planet: Dictionary) -> void:
	_begin_camera_transition(0.75)
	mode = Mode.INTERPLANETARY_TRANSIT
	_kind_name = "interplanetary_transit"
	_elapsed = 0.0
	_duration = 3.6
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.ARMORED_EVA)
		bird.set_armor_scorch_wear(0.85 if int(next_planet.get("act", 2)) >= 3 else 0.0)
		bird.set_vacuum_trail_mode(true)
		bird.global_position = Vector3(-6.0, 2.8, 0.0)
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
	var g := float(next_planet.get("gravity_m_s2", 9.81))
	var p := float(next_planet.get("pressure_atm", 1.0))
	var p_txt := "0" if p < 0.0005 else ("%.3f" % p if p < 0.1 else "%.1f" % p)
	var w := GameState.get_bird_weight_kg(g)
	AudioDirector.play_chime(3, 392.0)
	cutscene_started.emit(
		_kind_name,
		str(next_planet.get("entry_caption", "")),
		"APPROACHING %s · %.2f m/s² · WEIGHT %.1f kg · %s atm" % [
			str(next_planet.get("name", "")).to_upper(), g, w, p_txt,
		],
		true
	)


func play_inter_act_transit(act_info: Dictionary, _dest_planet: Dictionary) -> void:
	_begin_camera_transition(0.85)
	mode = Mode.INTER_ACT_TRANSIT
	_kind_name = "inter_act_transit"
	_elapsed = 0.0
	_duration = 5.6
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.ARMORED_EVA)
		bird.set_armor_scorch_wear(0.85 if int(_dest_planet.get("act", 2)) >= 3 else 0.0)
		bird.set_vacuum_trail_mode(true)
		bird.global_position = Vector3(-9.0, 1.2, 0.0)
		bird.rotation = Vector3.ZERO
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
	AudioDirector.play_orbital_ignition()
	cutscene_started.emit(_kind_name, "", "", true)
	act_title_card_requested.emit(
		str(act_info.get("roman", "ACT II")),
		str(act_info.get("title", "CRADLE OF GRAVITY")).to_upper(),
		""
	)


func play_ice_giant_skim(neptune_planet: Dictionary) -> void:
	_begin_camera_transition(0.85)
	mode = Mode.ICE_GIANT_SKIM
	_kind_name = "ice_giant_skim"
	_elapsed = 0.0
	_duration = 3.4
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.ARMORED_EVA)
		bird.set_armor_scorch_wear(0.85)
		bird.set_vacuum_trail_mode(true)
		bird.global_position = Vector3(-7.0, 2.4, 0.0)
		bird.rotation = Vector3.ZERO
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
	var g := float(neptune_planet.get("gravity_m_s2", 11.15))
	var w := GameState.get_bird_weight_kg(g)
	AudioDirector.play_orbital_ignition()
	cutscene_started.emit(
		_kind_name,
		str(neptune_planet.get("entry_caption", "")),
		"ORBITAL SKIM · NEPTUNE · %.2f m/s² · WEIGHT %.1f kg · 1.5 atm" % [g, w],
		true
	)


func play_act_three_finale_voyager(voyager_pos: Vector3) -> void:
	_begin_camera_transition(0.95)
	mode = Mode.ACT_THREE_FINALE
	_kind_name = "act_three_finale"
	_elapsed = 0.0
	_duration = 6.8
	_skippable = true
	_skip_hold = 0.0
	_cues_fired.clear()
	_voyager_focus_pos = voyager_pos
	if bird:
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.ARMORED_EVA)
		bird.set_armor_scorch_wear(0.95)
		bird.set_vacuum_trail_mode(true)
		bird.global_position = Vector3(-9.0, 0.8, 0.0)
		bird.rotation = Vector3.ZERO
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
	AudioDirector.play_chime(4, 392.0)
	cutscene_started.emit(
		_kind_name,
		"Beyond Neptune's twilight, an autonomous star-skiff waits at the Kuiper edge.",
		"IASA-VOYAGER RENDEZVOUS · OUTER SOLAR SYSTEM",
		true
	)


func play_grand_finale_epilogue() -> void:
	_begin_camera_transition(1.0)
	mode = Mode.ACT_THREE_FINALE
	_kind_name = "grand_finale"
	_elapsed = 0.0
	_duration = 7.6
	_skippable = true
	_skip_hold = 0.0
	_cues_fired.clear()
	if bird:
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.ARMORED_EVA)
		bird.set_armor_scorch_wear(1.0)
		bird.set_vacuum_trail_mode(true)
		bird.global_position = Vector3(-10.5, -0.4, 0.0)
		bird.rotation = Vector3.ZERO
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.65)
	AudioDirector.play_victory_fanfare()
	cutscene_started.emit(
		_kind_name,
		"Out of the photon sphere, Sloppy Bird glides home toward a pale blue dot.",
		"EVENT HORIZON SLINGSHOT · JOURNEY COMPLETE",
		true
	)


func play_lunar_retro_descent(planet: Dictionary) -> void:
	_begin_camera_transition(0.65)
	mode = Mode.LUNAR_RETRO_DESCENT
	_kind_name = "lunar_retro_descent"
	_elapsed = 0.0
	_duration = 3.8
	_skippable = true
	_skip_hold = 0.0
	_cues_fired.clear()
	if bird:
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(-7.5, 5.4, 0.0)
		bird.rotation = Vector3(0.0, 0.0, 0.34)
		bird.set_orbital_boost(false)
		bird.set_reentry_burn(0.0)
	var g := float(planet.get("gravity_m_s2", 1.62))
	var w := GameState.get_bird_weight_kg(g)
	AudioDirector.play_chime(1, 329.63)
	cutscene_started.emit(
		_kind_name,
		str(planet.get("entry_caption", "No air to hold a wing. Only quiet inertia and cold-gas whispers.")),
		"LUNAR RETRO-DESCENT · MOON · %.2f m/s² · %.1f kg · 0 atm" % [g, w],
		true
	)


func play_reentry_burn(planet: Dictionary) -> void:
	_begin_camera_transition(0.65)
	mode = Mode.REENTRY_BURN
	_kind_name = "reentry_burn"
	_elapsed = 0.0
	_duration = 4.4
	_skippable = true
	_skip_hold = 0.0
	var pid := str(planet.get("id", "mars"))
	_reentry_peak = 1.38 if pid == "venus" else (1.32 if pid == "jupiter" else 1.15)
	if bird:
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(-14.0, 6.6, 0.0)
		bird.set_orbital_boost(false)
		bird.set_reentry_burn(0.35)
	var g := float(planet.get("gravity_m_s2", 9.81))
	var p := float(planet.get("pressure_atm", 1.0))
	var p_txt := "0" if p < 0.0005 else ("%.3f" % p if p < 0.1 else "%.1f" % p)
	cutscene_started.emit(
		_kind_name,
		str(planet.get("entry_caption", "Plunging through incandescent upper air...")),
		"ATMOSPHERIC RE-ENTRY · %s · %.2f m/s² · %s atm" % [
			str(planet.get("name", "")).to_upper(), g, p_txt,
		],
		true
	)


func play_boss_intro(boss_name: String, boss_pos: Vector3) -> void:
	_begin_camera_transition(0.55)
	mode = Mode.BOSS_INTRO
	_kind_name = "boss_intro"
	_elapsed = 0.0
	_duration = 3.0
	_skippable = true
	_skip_hold = 0.0
	boss_focus_pos = boss_pos
	if bird:
		bird.set_cinematic_mode(true)
	AudioDirector.play_boss_resonance(0)
	cutscene_started.emit(
		_kind_name,
		"Fly through the glowing Resonance Rings to calm the storm.",
		boss_name.to_upper(),
		true
	)


func play_boss_defeat(boss_name: String, boss_pos: Vector3) -> void:
	_begin_camera_transition(0.65)
	mode = Mode.BOSS_DEFEAT
	_kind_name = "boss_defeat"
	_elapsed = 0.0
	_duration = 3.0
	_skippable = false
	_skip_hold = 0.0
	boss_focus_pos = boss_pos
	if bird:
		bird.set_cinematic_mode(true)
	AudioDirector.play_boss_resonance(3)
	cutscene_started.emit(
		_kind_name,
		"The tempest dissolves into quiet light.",
		"%s CALMED" % boss_name.to_upper(),
		false
	)


func hide_iasa_facility() -> void:
	if _iasa_tower and is_instance_valid(_iasa_tower):
		_iasa_tower.visible = false


func is_suiting_up_beat() -> bool:
	return mode == Mode.IASA_WINDOW_SLAM and _elapsed >= 12.2


func is_starry_visor_beat() -> bool:
	return mode == Mode.IASA_WINDOW_SLAM and _elapsed >= 16.6


func play_iasa_window_slam(facility_pos: Vector3, _refs: Dictionary = {}) -> void:
	_ensure_iasa_tower()
	_begin_camera_transition(0.85)
	mode = Mode.IASA_WINDOW_SLAM
	_kind_name = "iasa_climax"
	_elapsed = 0.0
	_duration = 20.5
	_skippable = true
	_skip_hold = 0.0
	_facility_pos = facility_pos
	_cues_fired.clear()
	if _iasa_tower:
		_iasa_tower.global_position = facility_pos
		_iasa_tower.visible = true
	_reset_iasa_tower_state()
	if bird:
		bird.set_cinematic_mode(true)
		bird.clear_cutscene_pose()
		GameState.set_suit_state(GameState.SuitState.BARE)
		bird.apply_suit_state(GameState.SuitState.BARE)
		bird.set_orbital_boost(false)
		bird.set_reentry_burn(0.0)
		bird.set_trail_enabled(true)
		_slam_start_pos = bird.global_position
		_slam_start_pos.z = 0.0
	cutscene_started.emit(_kind_name, "", "", true)


func play_iasa_suiting_up(facility_pos: Vector3, _refs: Dictionary = {}) -> void:
	# Kept as compatibility wrapper; Beat 4+5 are now seamlessly part of the 5-beat climax.
	play_iasa_window_slam(facility_pos)
	_elapsed = 12.5


func _process(delta: float) -> void:
	if camera == null or bird == null:
		return

	_elapsed += delta
	_shake_time += delta * 36.0
	_shake_trauma = maxf(_shake_trauma - delta * 1.45, 0.0)
	_shake_intensity = _shake_trauma * _shake_trauma * 0.42

	if _skippable and _is_holding_skip:
		_skip_hold += delta
		var p := clampf(_skip_hold / 0.65, 0.0, 1.0)
		skip_progress_changed.emit(p)
		if p >= 1.0:
			if mode == Mode.FREEPLAY_INTRO:
				_fp_intro_skipped = true
			_finish_current_cutscene()
			return

	match mode:
		Mode.TITLE_ORBIT:
			_process_title_orbit()
		Mode.GAMEPLAY:
			_process_gameplay_camera(delta)
		Mode.PROLOGUE:
			_process_prologue()
		Mode.STAGE_INTRO:
			_process_stage_intro()
		Mode.FREEPLAY_INTRO:
			_process_freeplay_intro(delta)
		Mode.LUNAR_RETRO_DESCENT:
			_process_lunar_retro_descent()
		Mode.ORBITAL_ESCAPE:
			_process_orbital_escape(delta)
		Mode.INTERPLANETARY_TRANSIT:
			_process_transit(delta)
		Mode.INTER_ACT_TRANSIT:
			_process_inter_act_transit(delta)
		Mode.ICE_GIANT_SKIM:
			_process_ice_giant_skim(delta)
		Mode.ACT_THREE_FINALE:
			_process_act_three_finale(delta)
		Mode.REENTRY_BURN:
			_process_reentry()
		Mode.BOSS_INTRO:
			_process_boss_intro()
		Mode.BOSS_DEFEAT:
			_process_boss_defeat()
		Mode.IASA_WINDOW_SLAM:
			_process_iasa_window_slam(delta)
		Mode.IASA_SUITING_UP:
			_process_iasa_window_slam(delta)


func _process_title_orbit() -> void:
	# Frame bare Sloppy Bird gliding serenely over sunlit coastal hills, sea stacks & wind turbines
	var sway := sin(_elapsed * 0.55)
	bird.global_position = Vector3(-0.6 + sway * 0.6, 1.35 + sin(_elapsed * 1.3) * 0.28, 0.0)
	bird.rotation = Vector3(0.0, 0.0, cos(_elapsed * 1.3) * 0.06)
	var cam_pos := Vector3(2.8 + cos(_elapsed * 0.25) * 1.4, 1.85 + sin(_elapsed * 0.35) * 0.45, 11.4)
	_apply_camera_pose(cam_pos, Vector3(2.2, 0.3, -8.0), 48.0)


func _process_gameplay_camera(delta: float) -> void:
	var bp := bird.get_visual_position()
	var target_pos := Vector3(
		bp.x + GAMEPLAY_CAM_OFFSET.x,
		clampf(bp.y * 0.18 + GAMEPLAY_CAM_OFFSET.y, -1.0, 1.5),
		GAMEPLAY_CAM_OFFSET.z
	)
	var target_look := Vector3(
		bp.x + GAMEPLAY_LOOK_OFFSET.x,
		clampf(bp.y * 0.14 + GAMEPLAY_LOOK_OFFSET.y, -1.0, 1.4),
		0.0
	)
	if _transition_blend < 0.999:
		_apply_camera_pose(target_pos, target_look, GAMEPLAY_FOV)
	else:
		var cam_k := 1.0 - exp(-10.0 * delta)
		var fov_k := 1.0 - exp(-6.0 * delta)
		camera.global_position = camera.global_position.lerp(target_pos, cam_k)
		camera.fov = lerpf(camera.fov, GAMEPLAY_FOV, fov_k)
		_apply_look_with_shake(target_look)


func _process_prologue() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var start_pos := Vector3(-16.0, 12.5, 26.0)
	var mid_pos := Vector3(-3.2, -0.4, 7.2)
	var end_pos := Vector3(GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)

	if t < 0.58:
		var k := _smoothstep(t / 0.58)
		camera.global_position = start_pos.lerp(mid_pos, k)
		bird.global_position = Vector3(0.0, -2.2, 0.0)
		camera.fov = lerpf(58.0, 44.0, k)
		camera.look_at(Vector3(0.0, -1.6, 0.0), Vector3.UP)
	else:
		var k := _smoothstep((t - 0.58) / 0.42)
		if t > 0.60 and t < 0.64:
			bird.set_orbital_boost(true)
			AudioDirector.play_rcs_puff()
		elif t > 0.85:
			bird.set_orbital_boost(false)
		bird.global_position = Vector3(lerpf(0.0, 0.8, k), lerpf(-2.2, 0.8, k), 0.0)
		camera.global_position = mid_pos.lerp(Vector3(bird.global_position.x, 0.0, 0.0) + end_pos, k)
		camera.fov = lerpf(44.0, GAMEPLAY_FOV, k)
		var look_t := Vector3(0.0, -1.6, 0.0).lerp(Vector3(bird.global_position.x, 0.0, 0.0) + GAMEPLAY_LOOK_OFFSET, k)
		camera.look_at(look_t, Vector3.UP)

	if t >= 1.0:
		_finish_current_cutscene()


func _process_stage_intro() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	bird.global_position = Vector3(lerpf(_intro_anchor_x - 2.6, _intro_anchor_x, k), 0.9 + sin(t * PI) * 0.35, 0.0)
	var start_cam := Vector3(_intro_anchor_x - 4.8, 3.0, 11.6)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	var look_t := (bird.global_position + Vector3(1.5, -0.5, -2.0)).lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), k
	)
	_apply_camera_pose(start_cam.lerp(end_cam, k), look_t, lerpf(54.0, GAMEPLAY_FOV, k))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_orbital_escape(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	bird.global_position += Vector3(8.5 * delta, (2.6 + k * 4.5) * delta, 0.0)
	bird.rotation.z = lerpf(bird.rotation.z, 0.36, delta * 3.0)
	var cam_offset := Vector3(lerpf(-4.2, -7.5, k), lerpf(-0.6, -2.2, k), lerpf(9.5, 14.5, k))
	_apply_camera_pose(bird.global_position + cam_offset, bird.global_position + Vector3(2.4, 0.4, -2.0), lerpf(48.0, 56.0, k))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_transit(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	bird.global_position += Vector3(5.2 * delta, sin(t * TAU) * 0.35 * delta, 0.0)
	bird.rotation.z = 0.05
	_apply_camera_pose(
		bird.global_position + Vector3(-4.2, 1.8, 7.6),
		bird.global_position + Vector3(6.0, -1.4, -5.0),
		50.0
	)
	if t >= 1.0:
		_finish_current_cutscene()


func _process_inter_act_transit(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_quint(t)
	bird.global_position += Vector3(3.8 * delta, sin(t * PI) * 0.35 * delta, 0.0)
	bird.rotation = Vector3(sin(t * TAU) * 0.08, 0.0, 0.04)
	bird.set_head_look(-0.18 * sin(t * PI), 0.06 * cos(t * PI))
	var cam_offset := Vector3(lerpf(-5.8, -4.2, k), lerpf(1.75, 1.15, k), lerpf(9.0, 6.8, k)) + _aero_sway(_elapsed, 0.06)
	# Rule-of-thirds framing: bird on left third, destination planet looming in right two-thirds
	_apply_camera_pose(
		bird.global_position + cam_offset,
		bird.global_position + Vector3(13.5, -1.5, -15.5),
		lerpf(44.0, 52.0, k)
	)
	if t >= 1.0:
		_finish_current_cutscene()


func _process_ice_giant_skim(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	bird.global_position += Vector3(4.8 * delta, sin(t * PI) * 0.45 * delta, 0.0)
	bird.rotation = Vector3(0.0, 0.0, 0.06)
	_apply_camera_pose(
		bird.global_position + Vector3(-4.6, 1.4, 7.4),
		bird.global_position + Vector3(11.0, -1.5, -12.0),
		50.0
	)
	if t >= 1.0:
		_finish_current_cutscene()


func _process_act_three_finale(delta: float) -> void:
	if _kind_name == "grand_finale":
		_process_grand_finale_epilogue(delta)
		return
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	bird.global_position += Vector3(2.8 * delta, sin(t * PI) * 0.28 * delta, 0.0)
	bird.rotation = Vector3(sin(t * TAU) * 0.05, 0.0, 0.04)
	if t >= 0.20 and not _cues_fired.has("act4_tease"):
		_cues_fired["act4_tease"] = true
		act_title_card_requested.emit("ACT IV", "THE GOLDEN PLAQUE", "")
	var cam_offset := Vector3(lerpf(-5.4, -3.8, k), lerpf(1.2, 0.8, k), lerpf(8.6, 6.8, k))
	var look_target := bird.global_position + Vector3(14.0, 1.0, -10.0)
	_apply_camera_pose(bird.global_position + cam_offset, look_target, lerpf(52.0, 46.0, k))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_grand_finale_epilogue(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_quint(t)
	bird.global_position += Vector3(lerpf(6.5, 2.2, k) * delta, lerpf(0.8, 0.15, k) * delta, 0.0)
	bird.rotation = Vector3(sin(t * TAU) * 0.04, 0.0, lerpf(0.18, 0.02, k))
	bird.set_reentry_burn(maxf(0.65 * (1.0 - t * 2.2), 0.0))
	if t >= 0.35 and not _cues_fired.has("home_title"):
		_cues_fired["home_title"] = true
		act_title_card_requested.emit("EPILOGUE", "PALE BLUE DOT", "")
	var cam_offset := Vector3(lerpf(-4.2, -5.8, k), lerpf(0.6, 1.4, k), lerpf(6.2, 9.8, k))
	var look_target := bird.global_position + Vector3(14.0, 0.8, -16.0)
	_apply_camera_pose(bird.global_position + cam_offset + _aero_sway(_elapsed, 0.05), look_target, lerpf(56.0, 44.0, k))
	if t >= 1.0:
		if bird:
			bird.set_reentry_burn(0.0)
		_finish_current_cutscene()


func _process_lunar_retro_descent() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_quint(t)
	bird.global_position = Vector3(lerpf(-7.5, 0.0, k), lerpf(5.4, 1.0, pow(k, 0.85)), 0.0)
	bird.rotation.z = lerpf(0.34, 0.0, pow(k, 1.4))
	bird.set_head_look(0.0, lerpf(-0.18, 0.0, k))

	for i in range(4):
		var pulse_t := 0.14 + float(i) * 0.20
		var cue_key := "retro_%d" % i
		if t >= pulse_t and not _cues_fired.has(cue_key):
			_cues_fired[cue_key] = true
			bird.fire_retro_rcs_puff()
			AudioDirector.play_rcs_puff()
			_shake_intensity = maxf(_shake_intensity, 0.06)

	var hero_cam := bird.global_position + Vector3(-5.2, -1.0, 7.8) + _aero_sway(_elapsed, 0.05)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	var blend := _ease_in_out_quint(clampf((t - 0.52) / 0.48, 0.0, 1.0))
	var look_target := (bird.global_position + Vector3(3.2, 1.4, -6.0)).lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), blend
	)
	_apply_camera_pose(hero_cam.lerp(end_cam, blend), look_target, lerpf(54.0, GAMEPLAY_FOV, blend))

	if t >= 1.0:
		_finish_current_cutscene()


func _process_reentry() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_quint(t)
	var plunge_x := lerpf(-14.0, 0.0, k)
	var plunge_y := lerpf(6.6, 1.0, pow(k, 0.82))
	bird.global_position = Vector3(plunge_x, plunge_y, 0.0)
	bird.rotation.z = lerpf(-0.48, 0.0, pow(t, 1.6))

	var plasma_curve := sin(clampf(t / 0.86, 0.0, 1.0) * PI) * _reentry_peak
	bird.set_reentry_burn(plasma_curve)
	bird.set_squash_stretch(Vector3(1.0 + plasma_curve * 0.14, 1.0 - plasma_curve * 0.08, 1.0 - plasma_curve * 0.08))
	AudioDirector.set_reentry_intensity(clampf(plasma_curve * 0.82, 0.0, 1.0))
	_shake_intensity = clampf(plasma_curve * 0.16, 0.0, 0.24)

	var hero_cam := bird.global_position + Vector3(5.4, -1.2, 6.4) + _aero_sway(_elapsed, 0.09)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	var blend := _ease_in_out_quint(clampf((t - 0.55) / 0.45, 0.0, 1.0))
	var look_target := bird.global_position.lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), blend
	)
	var peak_fov := lerpf(52.0, 64.0, clampf(plasma_curve, 0.0, 1.0))
	_apply_camera_pose(hero_cam.lerp(end_cam, blend), look_target, lerpf(peak_fov, GAMEPLAY_FOV, blend))

	if t >= 1.0:
		bird.set_reentry_burn(0.0)
		AudioDirector.set_reentry_intensity(0.0)
		_finish_current_cutscene()


func _process_boss_intro() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var hero_pos := boss_focus_pos + Vector3(-5.5, 2.6, 11.5)
	var end_pos := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	if t < 0.62:
		var a := _ease_in_out_cubic(t / 0.62)
		_apply_camera_pose(end_pos.lerp(hero_pos, a), bird.global_position.lerp(boss_focus_pos, a), lerpf(GAMEPLAY_FOV, 54.0, a))
	else:
		var b := _ease_in_out_cubic((t - 0.62) / 0.38)
		var play_look := Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0)
		_apply_camera_pose(hero_pos.lerp(end_pos, b), boss_focus_pos.lerp(play_look, b), lerpf(54.0, GAMEPLAY_FOV, b))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_boss_defeat() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	var sweep_pos := boss_focus_pos + Vector3(-4.0 - k * 4.0, 2.2 + k * 2.0, 12.5 + k * 3.0)
	_apply_camera_pose(sweep_pos, boss_focus_pos, lerpf(GAMEPLAY_FOV, 54.0, k))
	if t >= 1.0:
		_finish_current_cutscene()


func _apply_look_with_shake(target: Vector3) -> void:
	var jitter := Vector3.ZERO
	var up_vec := Vector3.UP
	if _shake_intensity > 0.001:
		jitter = Vector3(
			sin(_shake_time * 1.13) * 0.8 + _rng.randf_range(-0.35, 0.35),
			cos(_shake_time * 1.47) * 0.8 + _rng.randf_range(-0.35, 0.35),
			sin(_shake_time * 1.91) * 0.7
		) * _shake_intensity
		up_vec = Vector3(sin(_shake_time * 0.87) * _shake_intensity * 0.14, 1.0, 0.0).normalized()
	camera.look_at(target + jitter, up_vec)


func _process_iasa_window_slam(delta: float) -> void:
	## 5-Beat Paced Act I Climax (~20.5 seconds):
	## Beat 1 (0.0-3.5s): The Gust & Approach
	## Beat 2 (3.5-7.5s): The Glass Impact & Slide (thud, feather smudge, balcony shake-off)
	## Beat 3 (7.5-12.5s): The Hologram Solve (3 pecks -> red unstable curve locks emerald orbit)
	## Beat 4 (12.5-17.0s): Suiting Up Montage on lab workbench
	## Beat 5 (17.0-20.5s): Visor Boot-Up & HUD Reveal toward starry sky
	var t := _elapsed
	var glass_pos := _facility_pos + Vector3(-0.34, 1.25, 0.0)
	var ledge_pos := _facility_pos + Vector3(-0.98, -1.56, 0.0)
	var console_pos := _facility_pos + Vector3(-0.95, -1.25, 0.0)
	var perch_pos := _facility_pos + _workbench_perch_local

	# Gently rotate rooftop radar dish throughout the sequence
	if is_instance_valid(_radar_dish_pivot):
		_radar_dish_pivot.rotation.y = sin(t * 0.7) * 0.55

	# Compute wireframe trajectory hologram instability (1.0 red -> 0.0 locked emerald orbit)
	var stall_factor := 1.0
	if t >= 10.95:
		stall_factor = 0.0
	elif t >= 9.85:
		stall_factor = 0.25
	elif t >= 8.75:
		stall_factor = 0.60
	_update_holo_wireframe(t, stall_factor)
	if is_instance_valid(_holo_probe):
		_holo_probe.rotation.z = lerpf(_holo_probe.rotation.z, sin(t * 8.5) * 0.62 * stall_factor, clampf(delta * 10.0, 0.0, 1.0))
		_holo_probe.rotation.x = lerpf(_holo_probe.rotation.x, cos(t * 6.8) * 0.38 * stall_factor, clampf(delta * 10.0, 0.0, 1.0))

	# --- BEAT 1 (0.0 - 3.5s): The Gust & Approach ---
	if t < 3.5:
		var k := _ease_in_out_cubic(t / 3.5)
		var approach_pt := _facility_pos + Vector3(-3.8, 1.6, 0.0)
		if t < 2.5:
			var ak := _ease_in_out_cubic(t / 2.5)
			bird.global_position = _slam_start_pos.lerp(approach_pt, ak) + Vector3(0.0, sin(t * 4.2) * 0.32, 0.0)
			bird.rotation = Vector3(sin(t * 9.0) * 0.24, 0.0, lerpf(0.10, -0.20, ak))
		else:
			var gk := pow(_ease_in_out_cubic((t - 2.5) / 1.0), 1.35)
			bird.global_position = approach_pt.lerp(glass_pos, gk)
			bird.rotation = Vector3(sin(t * 14.0) * 0.26, 0.0, lerpf(-0.20, -0.34, gk))

		# Rear 3D chase camera behind Sloppy Bird showing the illuminated IASA tower ahead
		bird.set_head_look(0.0, -0.10)
		var cam_behind := bird.global_position + Vector3(-5.2, 1.4, 4.8) + _aero_sway(t, 0.08)
		var cam_target := bird.global_position.lerp(_facility_pos + Vector3(1.2, 0.6, -0.5), 0.35 + 0.45 * k)
		_apply_camera_pose(cam_behind, cam_target, lerpf(GAMEPLAY_FOV, 56.0, k))
		_animate_scientists_worried(t, delta)

	# --- BEAT 2 (3.5 - 7.5s): The Glass Impact & Slide ---
	elif t < 7.5:
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0
		if not _cues_fired.has("thud"):
			_cues_fired["thud"] = true
			AudioDirector.play_window_thud()
			trigger_shake(0.28)
			if is_instance_valid(_feather_smudge):
				_feather_smudge.visible = true
		if t >= 4.35 and not _cues_fired.has("slide"):
			_cues_fired["slide"] = true
			AudioDirector.play_glass_slide()

		if t < 4.3:
			bird.global_position = glass_pos
			bird.rotation = Vector3.ZERO
			bird.set_cutscene_pose(1.0, 0.0, 1.35)
			bird.set_squash_stretch(Vector3(0.58, 1.28, 1.30))
		elif t < 6.4:
			var sk := _ease_in_out_quint((t - 4.3) / 2.1)
			bird.global_position = glass_pos.lerp(ledge_pos, sk)
			bird.rotation = Vector3.ZERO
			bird.set_cutscene_pose(lerpf(1.0, 0.15, sk), 0.0, lerpf(1.35, 0.45, sk))
			bird.set_squash_stretch(Vector3.ONE)
			# Tiny cartoon smudge feathers drift gently down
			for fi in range(_smudge_feathers.size()):
				var sf := _smudge_feathers[fi]
				if is_instance_valid(sf):
					sf.position.y -= delta * (0.45 + float(fi) * 0.15)
					sf.rotation.z += delta * 2.4
		else:
			# Bird pops upright on balcony ledge & shakes its head briskly
			var shake_t := (t - 6.4) / 1.1
			bird.global_position = ledge_pos
			bird.set_cutscene_pose(0.0, 0.0, -1.0)
			bird.rotation = Vector3(0.0, sin(shake_t * PI * 4.0) * 0.42 * (1.0 - shake_t), 0.0)

		# Scientists jump back with arms raised in shock!
		var shock := sin(clampf((t - 3.5) / 0.65, 0.0, 1.0) * PI) * 0.32
		_animate_scientists_shock(shock, delta)

		# Angled side close-up of the tinted glass wall & warm lab inside
		var cam_side := _facility_pos + Vector3(-3.4, 0.45, 5.1)
		var cam_ledge := _facility_pos + Vector3(-3.0, -0.55, 4.3)
		var ck := _ease_in_out_quint((t - 3.5) / 4.0)
		_apply_camera_pose(
			cam_side.lerp(cam_ledge, ck),
			glass_pos.lerp(_facility_pos + Vector3(1.4, -0.3, -0.6), ck * 0.55),
			lerpf(46.0, 38.0, ck)
		)

	# --- BEAT 3 (7.5 - 12.5s): The Hologram Solve ---
	elif t < 12.5:
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0
		if t < 8.1:
			var hk := _ease_in_out_cubic((t - 7.5) / 0.6)
			bird.global_position = ledge_pos.lerp(console_pos, hk) + Vector3(0.0, sin(hk * PI) * 0.42, 0.0)
			bird.rotation = Vector3.ZERO
			bird.set_cutscene_pose(0.0, 0.0, 0.0)
		else:
			bird.global_position = console_pos
			bird.rotation = Vector3.ZERO
			var peck := 0.0
			var peck_times := [8.6, 9.7, 10.8]
			for i in range(peck_times.size()):
				var pt: float = peck_times[i]
				if t >= pt and t < pt + 0.36:
					peck = sin(((t - pt) / 0.36) * PI)
				if t >= pt + 0.14 and not _cues_fired.has("peck_%d" % i):
					_cues_fired["peck_%d" % i] = true
					AudioDirector.play_console_peck(i)
					if i < _console_keys.size() and is_instance_valid(_console_keys[i]):
						var km := _console_keys[i].material_override as StandardMaterial3D
						if km:
							km.albedo_color = Color(0.28, 0.96, 0.72)
			bird.set_cutscene_pose(0.0, peck, 0.0)

		if t >= 11.0 and not _cues_fired.has("holo_ok"):
			_cues_fired["holo_ok"] = true
			AudioDirector.play_hologram_stabilized()

		if t < 11.0:
			_animate_scientists_worried(t, delta)
		else:
			_animate_scientists_amazed(t, delta)

		# Camera pushes smoothly through the tinted glass framing bird on exterior pad + lab hologram & engineers
		var cam_ext := _facility_pos + Vector3(-2.6, -0.35, 3.8)
		var cam_lab := _facility_pos + Vector3(-1.35, 0.10, 4.85)
		var push_k := _ease_in_out_quint(clampf((t - 7.5) / 2.2, 0.0, 1.0))
		var holo_focus := _facility_pos + Vector3(1.55, -0.45, -0.8)
		_apply_camera_pose(
			cam_ext.lerp(cam_lab, push_k),
			(console_pos + Vector3(1.0, 0.1, 0.0)).lerp(holo_focus, push_k),
			lerpf(44.0, 49.0, push_k)
		)

	# --- BEAT 4 (12.5 - 17.0s): Suiting Up Montage ---
	elif t < 17.0:
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0
		if not _cues_fired.has("quiet_bay"):
			_cues_fired["quiet_bay"] = true
			AudioDirector.set_rain_intensity(0.0)
			AudioDirector.set_wind_override(0.14)
			if is_instance_valid(_feather_smudge):
				_feather_smudge.visible = false

		bird.global_position = perch_pos
		bird.rotation = Vector3.ZERO
		bird.set_cutscene_pose(0.0, 0.0, 0.0)

		var has_poncho := t >= 13.4
		var has_pack := t >= 14.6
		var has_visor := t >= 15.8
		bird.set_iasa_piece_visibility(has_poncho, has_pack, has_visor)

		if has_poncho and not _cues_fired.has("eq_0"):
			_cues_fired["eq_0"] = true
			AudioDirector.play_suit_equip_click(0)
		if has_pack and not _cues_fired.has("eq_1"):
			_cues_fired["eq_1"] = true
			AudioDirector.play_suit_equip_click(1)
		if has_visor and not _cues_fired.has("eq_2"):
			_cues_fired["eq_2"] = true
			AudioDirector.play_suit_equip_click(2)
			GameState.set_suit_state(GameState.SuitState.IASA_SUITED)

		# Position Lead Scientist beside workbench fitting the harness & keep 2nd scientist clear of foreground
		if _scientists.size() >= 1 and is_instance_valid(_scientists[0]):
			var lead := _scientists[0]
			lead.position = Vector3(3.55, -2.15, -3.15)
			lead.rotation.y = -2.05
			var arms: Array = lead.get_meta("arms", [])
			for a in arms:
				if is_instance_valid(a):
					a.rotation.z = lerpf(a.rotation.z, 1.15 + sin(t * 4.0) * 0.12, clampf(delta * 8.0, 0.0, 1.0))
		if _scientists.size() >= 2 and is_instance_valid(_scientists[1]):
			_scientists[1].position = Vector3(2.4, -2.15, -0.75)
			_scientists[1].rotation.y = -2.4

		var orb_k := _ease_in_out_quint((t - 12.5) / 4.5)
		bird.set_head_look(0.22 * sin(orb_k * PI), 0.08)
		var cam_b4 := perch_pos + Vector3(lerpf(1.45, 0.95, orb_k), lerpf(0.86, 0.72, orb_k), lerpf(2.25, 2.05, orb_k))
		_apply_camera_pose(
			cam_b4,
			perch_pos + Vector3(-0.25, 0.16, 0.05),
			lerpf(45.0, 42.0, orb_k)
		)

	# --- BEAT 5 (17.0 - 20.5s): Visor Boot-Up & HUD Reveal Looking Out Through Panoramic Glass ---
	else:
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0
		bird.global_position = perch_pos
		bird.rotation = Vector3(0.0, PI, 0.0)
		bird.set_head_look(0.0, 0.08)
		bird.apply_suit_state(GameState.SuitState.IASA_SUITED)

		var pov_k := _ease_in_out_quint(clampf((t - 17.0) / 1.4, 0.0, 1.0))
		var start_cam := perch_pos + Vector3(0.95, 0.72, 2.05)
		var behind_bird := perch_pos + Vector3(1.55, 0.62, 0.88)
		_apply_camera_pose(
			start_cam.lerp(behind_bird, pov_k),
			(perch_pos + Vector3(-0.25, 0.16, 0.05)).lerp(perch_pos + Vector3(-12.0, 2.4, -1.2), pov_k),
			lerpf(42.0, 56.0, pov_k)
		)

		if t >= 17.6 and not _cues_fired.has("visor_boot"):
			_cues_fired["visor_boot"] = true
			AudioDirector.play_visor_boot_chime()
			visor_hud_boot_triggered.emit()

	if t >= _duration:
		_finish_current_cutscene()


func _finish_current_cutscene() -> void:
	var finished_kind := _kind_name
	_skippable = false
	_is_holding_skip = false
	_skip_hold = 0.0
	skip_progress_changed.emit(0.0)
	if bird:
		bird.clear_cutscene_pose()
		bird.set_growth_stage(1.0)
		bird.set_head_look(0.0, 0.0)
		bird.set_squash_stretch(Vector3.ONE)
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
		bird.set_vacuum_trail_mode(false)
		bird.apply_suit_state(GameState.get_suit_state_for_planet(str(bird.planet.get("id", "earth"))))
		if finished_kind in ["story_prologue", "freeplay_intro"]:
			bird.global_position = Vector3(0.0, 1.0, 0.0)
			bird.rotation = Vector3.ZERO
			bird.velocity = Vector2(float(bird.planet.get("cruise_speed", 7.8)), 0.0)
			bird.effective_scroll_speed = float(bird.planet.get("cruise_speed", 7.8))
			bird.set_trail_enabled(true)
			hide_freeplay_intro(true)
			if camera:
				var end_cam := Vector3(GAMEPLAY_CAM_OFFSET.x, clampf(1.0 * 0.18 + GAMEPLAY_CAM_OFFSET.y, -1.0, 1.5), GAMEPLAY_CAM_OFFSET.z)
				var end_look := Vector3(GAMEPLAY_LOOK_OFFSET.x, clampf(1.0 * 0.14 + GAMEPLAY_LOOK_OFFSET.y, -1.0, 1.4), 0.0)
				camera.global_position = end_cam
				camera.fov = GAMEPLAY_FOV
				camera.look_at(end_look, Vector3.UP)
		if finished_kind in ["iasa_climax", "iasa_suiting_up"]:
			bird.apply_suit_state(GameState.SuitState.IASA_SUITED)
			if is_instance_valid(_feather_smudge):
				_feather_smudge.visible = false
			if not _cues_fired.has("visor_boot"):
				_cues_fired["visor_boot"] = true
				AudioDirector.play_visor_boot_chime()
				visor_hud_boot_triggered.emit()
	AudioDirector.set_reentry_intensity(0.0)
	cutscene_finished.emit(finished_kind)


func _ensure_iasa_tower() -> void:
	if _iasa_tower and is_instance_valid(_iasa_tower):
		return
	var host := get_parent() if get_parent() else self
	_iasa_tower = Node3D.new()
	_iasa_tower.name = "IASAAerospaceTower"
	_iasa_tower.visible = false
	host.add_child(_iasa_tower)

	var mat_cliff := _make_toon_mat(Color(0.14, 0.20, 0.30), 0.25, 0.06)
	var mat_slate := _make_toon_mat(Color(0.18, 0.24, 0.35), 0.30, 0.08)
	var mat_steel := _make_toon_mat(Color(0.28, 0.36, 0.48), 0.40, 0.10)
	var mat_floor := _make_toon_mat(Color(0.14, 0.18, 0.28), 0.20, 0.06)
	var mat_gold := _make_toon_mat(Color(0.96, 0.76, 0.26), 0.45, 0.22)
	var mat_cyan := _make_unshaded_mat(Color(0.30, 0.90, 1.0))

	# 1. Coastal Basalt Promontory extending down into the ocean
	var cliff := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(12.0, 4.4, 9.8)
	cliff.mesh = cbox
	cliff.position = Vector3(3.4, -4.4, -2.0)
	cliff.material_override = mat_cliff
	_iasa_tower.add_child(cliff)

	# 2. Exterior Balcony Ledge, Railings & Outdoor Terminal Pad
	var balcony := MeshInstance3D.new()
	var bdeck := BoxMesh.new()
	bdeck.size = Vector3(2.4, 0.28, 4.2)
	balcony.mesh = bdeck
	balcony.position = Vector3(-1.1, -2.1, 0.0)
	balcony.material_override = mat_steel
	_iasa_tower.add_child(balcony)

	for rz in [-1.85, 1.85]:
		var rail := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(2.2, 0.08, 0.08)
		rail.mesh = rbox
		rail.position = Vector3(-1.1, -1.45, rz)
		rail.material_override = mat_steel
		_iasa_tower.add_child(rail)

	var terminal := MeshInstance3D.new()
	var tped := BoxMesh.new()
	tped.size = Vector3(0.68, 0.62, 1.2)
	terminal.mesh = tped
	terminal.position = Vector3(-0.68, -1.66, 0.0)
	terminal.material_override = mat_slate
	_iasa_tower.add_child(terminal)

	_console_keys.clear()
	for i in range(3):
		var key := MeshInstance3D.new()
		var kbox := BoxMesh.new()
		kbox.size = Vector3(0.18, 0.08, 0.24)
		key.mesh = kbox
		key.position = Vector3(-0.70, -1.32, -0.32 + float(i) * 0.32)
		key.material_override = _make_unshaded_mat(Color(1.0, 0.36, 0.36))
		_iasa_tower.add_child(key)
		_console_keys.append(key)

	# 3. Dark-Slate Concrete & Steel Aerospace Tower Shell + Angled Support Struts
	var lab_floor := MeshInstance3D.new()
	var lfbox := BoxMesh.new()
	lfbox.size = Vector3(8.4, 0.32, 8.4)
	lab_floor.mesh = lfbox
	lab_floor.position = Vector3(4.2, -2.16, -2.0)
	lab_floor.material_override = mat_floor
	_iasa_tower.add_child(lab_floor)

	var back_wall := MeshInstance3D.new()
	var bwbox := BoxMesh.new()
	bwbox.size = Vector3(8.4, 6.4, 0.45)
	back_wall.mesh = bwbox
	back_wall.position = Vector3(4.2, 1.0, -6.0)
	back_wall.material_override = mat_slate
	_iasa_tower.add_child(back_wall)

	var right_wall := MeshInstance3D.new()
	var rwbox := BoxMesh.new()
	rwbox.size = Vector3(0.45, 6.4, 8.4)
	right_wall.mesh = rwbox
	right_wall.position = Vector3(8.2, 1.0, -2.0)
	right_wall.material_override = mat_slate
	_iasa_tower.add_child(right_wall)

	var roof := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(10.2, 0.56, 9.2)
	roof.mesh = rbox
	roof.position = Vector3(4.1, 4.3, -2.0)
	roof.rotation.z = -0.04
	roof.material_override = mat_slate
	_iasa_tower.add_child(roof)

	# Angled Dark-Steel Support Struts flanking the panoramic window
	for sz in [-4.8, 1.8]:
		var strut := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.28, 6.6, 0.28)
		strut.mesh = sbox
		strut.position = Vector3(-0.35, 0.85, sz)
		strut.rotation.z = 0.22
		strut.material_override = mat_steel
		_iasa_tower.add_child(strut)

	# Rooftop Radar Dish + Aviation Beacon
	_radar_dish_pivot = Node3D.new()
	_radar_dish_pivot.position = Vector3(3.8, 4.7, -2.0)
	_iasa_tower.add_child(_radar_dish_pivot)
	var mast := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 0.14
	mcyl.bottom_radius = 0.24
	mcyl.height = 1.4
	mast.mesh = mcyl
	mast.position = Vector3(0.0, 0.7, 0.0)
	mast.material_override = mat_steel
	_radar_dish_pivot.add_child(mast)
	var dish := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 1.05
	dcyl.bottom_radius = 0.16
	dcyl.height = 0.45
	dcyl.radial_segments = 14
	dish.mesh = dcyl
	dish.position = Vector3(-0.2, 1.55, 0.0)
	dish.rotation.z = 0.92
	dish.material_override = _make_toon_mat(Color(0.66, 0.74, 0.84), 0.25, 0.02)
	_radar_dish_pivot.add_child(dish)

	# Crisp Glowing "IASA" Sign Plate above Observation Bay
	var sign_plate := MeshInstance3D.new()
	var spbox := BoxMesh.new()
	spbox.size = Vector3(0.32, 0.95, 3.2)
	sign_plate.mesh = spbox
	sign_plate.position = Vector3(-0.48, 3.95, -0.8)
	sign_plate.material_override = mat_slate
	_iasa_tower.add_child(sign_plate)

	var iasa_lbl := Label3D.new()
	iasa_lbl.text = "IASA"
	iasa_lbl.font_size = 96
	iasa_lbl.pixel_size = 0.009
	iasa_lbl.modulate = Color(1.0, 0.86, 0.36)
	iasa_lbl.outline_modulate = Color(0.06, 0.12, 0.22)
	iasa_lbl.outline_size = 10
	iasa_lbl.shaded = false
	iasa_lbl.double_sided = true
	iasa_lbl.rotation.y = -PI * 0.5
	iasa_lbl.position = Vector3(-0.66, 3.95, -0.8)
	_iasa_tower.add_child(iasa_lbl)

	# 4. Semi-Transparent Tinted Panoramic Glass Wall + Diagonal Reflection Streaks
	var glass := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.06, 5.8, 7.2)
	glass.mesh = gbox
	glass.position = Vector3(0.0, 0.85, -1.6)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.albedo_color = Color(0.28, 0.72, 0.88, 0.24)
	glass.material_override = gmat
	_iasa_tower.add_child(glass)

	var streak_mat := _make_unshaded_mat(Color(0.84, 0.96, 1.0, 0.14))
	streak_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for sz in [-3.2, -1.2, 0.8]:
		var streak := MeshInstance3D.new()
		var stbox := BoxMesh.new()
		stbox.size = Vector3(0.07, 4.6, 0.28)
		streak.mesh = stbox
		streak.position = Vector3(-0.02, 0.95, sz)
		streak.rotation.x = 0.48
		streak.material_override = streak_mat
		_iasa_tower.add_child(streak)

	# Cartoon Feather-Print Smudge (appears on Beat 2 glass impact)
	_feather_smudge = Node3D.new()
	_feather_smudge.position = Vector3(-0.05, 1.25, 0.0)
	_feather_smudge.visible = false
	_iasa_tower.add_child(_feather_smudge)
	var sm_mat := _make_unshaded_mat(Color(0.98, 0.96, 0.88, 0.58))
	var sm_body := MeshInstance3D.new()
	var sms := SphereMesh.new()
	sms.radius = 0.34
	sms.height = 0.68
	sm_body.mesh = sms
	sm_body.scale = Vector3(0.12, 1.0, 1.15)
	sm_body.material_override = sm_mat
	_feather_smudge.add_child(sm_body)
	_smudge_feathers.clear()
	for fi in range(2):
		var ff := MeshInstance3D.new()
		var fbox := BoxMesh.new()
		fbox.size = Vector3(0.05, 0.16, 0.08)
		ff.mesh = fbox
		ff.position = Vector3(-0.04, -0.2 + float(fi) * 0.18, 0.22 if fi == 0 else -0.22)
		ff.material_override = sm_mat
		_feather_smudge.add_child(ff)
		_smudge_feathers.append(ff)

	# 5. Warm Illuminated Lab Interior (Ceiling Lights + OmniLight3D + Desk + Wireframe Hologram)
	var lab_light := OmniLight3D.new()
	lab_light.light_color = Color(1.0, 0.88, 0.66)
	lab_light.light_energy = 2.4
	lab_light.omni_range = 13.0
	lab_light.position = Vector3(3.6, 2.8, -1.8)
	_iasa_tower.add_child(lab_light)

	var ceil_mat := _make_unshaded_mat(Color(1.0, 0.91, 0.72))
	for cx in [1.8, 4.2]:
		var clight := MeshInstance3D.new()
		var cbox_l := BoxMesh.new()
		cbox_l.size = Vector3(1.2, 0.12, 3.6)
		clight.mesh = cbox_l
		clight.position = Vector3(cx, 3.85, -1.8)
		clight.material_override = ceil_mat
		_iasa_tower.add_child(clight)

	var desk := MeshInstance3D.new()
	var dbox := BoxMesh.new()
	dbox.size = Vector3(1.4, 0.85, 2.6)
	desk.mesh = dbox
	desk.position = Vector3(2.8, -1.58, -0.8)
	desk.material_override = mat_steel
	_iasa_tower.add_child(desk)

	# 3D Wireframe Trajectory Hologram over Control Desk
	var holo_root := Node3D.new()
	holo_root.position = Vector3(2.8, -0.15, -0.8)
	_iasa_tower.add_child(holo_root)

	_holo_ring_mat = _make_unshaded_mat(Color(1.0, 0.28, 0.34, 0.82))
	_holo_orbit_imm = ImmediateMesh.new()
	var holo_curve_inst := MeshInstance3D.new()
	holo_curve_inst.mesh = _holo_orbit_imm
	holo_curve_inst.material_override = _holo_ring_mat
	holo_root.add_child(holo_curve_inst)

	_holo_probe = Node3D.new()
	holo_root.add_child(_holo_probe)
	var pbody := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.04
	pcyl.bottom_radius = 0.26
	pcyl.height = 0.78
	pcyl.radial_segments = 10
	pbody.mesh = pcyl
	pbody.rotation.z = -PI * 0.5
	pbody.material_override = mat_cyan
	_holo_probe.add_child(pbody)

	# 6. Warm Lab Workbench & Pilot Perch (Beat 4 Suiting Up)
	var bench := MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(1.5, 0.86, 2.2)
	bench.mesh = wbox
	bench.position = Vector3(4.6, -1.58, -3.4)
	bench.material_override = mat_steel
	_iasa_tower.add_child(bench)

	var perch := MeshInstance3D.new()
	var perch_cyl := CylinderMesh.new()
	perch_cyl.top_radius = 0.42
	perch_cyl.bottom_radius = 0.50
	perch_cyl.height = 0.34
	perch.mesh = perch_cyl
	perch.position = Vector3(4.6, -0.98, -3.4)
	perch.material_override = mat_gold
	_iasa_tower.add_child(perch)

	var bench_light := OmniLight3D.new()
	bench_light.light_color = Color(1.0, 0.88, 0.68)
	bench_light.light_energy = 1.15
	bench_light.omni_range = 6.5
	bench_light.position = Vector3(4.6, 1.4, -3.4)
	_iasa_tower.add_child(bench_light)

	# 7. Two Expressive Flat-Vector Human Scientists (Zero Pure-White Blobs)
	_scientists.clear()
	_scientists.append(_make_flat_vector_scientist(
		Color(0.91, 0.72, 0.58), # Warm peach skin
		Color(0.14, 0.17, 0.24), # Dark hair
		Color(0.64, 0.72, 0.84), # Cool light-gray/blue lab coat
		Color(0.14, 0.44, 0.52), # Teal inner shirt
		true, false
	))
	_scientists.append(_make_flat_vector_scientist(
		Color(0.62, 0.41, 0.28), # Warm brown skin
		Color(0.12, 0.14, 0.20), # Dark hair
		Color(0.58, 0.67, 0.80), # Cool blue-gray lab coat
		Color(0.79, 0.48, 0.17), # Amber inner shirt
		false, true
	))
	for sc in _scientists:
		_iasa_tower.add_child(sc)
	_reset_iasa_tower_state()


func _reset_iasa_tower_state() -> void:
	if is_instance_valid(_feather_smudge):
		_feather_smudge.visible = false
	for fi in range(_smudge_feathers.size()):
		if is_instance_valid(_smudge_feathers[fi]):
			_smudge_feathers[fi].position.y = -0.2 + float(fi) * 0.18
	for k in _console_keys:
		if is_instance_valid(k) and k.material_override is StandardMaterial3D:
			(k.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.36, 0.36)
	if _scientists.size() >= 2:
		if is_instance_valid(_scientists[0]):
			_scientists[0].position = Vector3(1.9, -2.15, -0.35)
			_scientists[0].rotation.y = 0.35
		if is_instance_valid(_scientists[1]):
			_scientists[1].position = Vector3(3.65, -2.15, -1.65)
			_scientists[1].rotation.y = -0.65


func _update_holo_wireframe(t: float, stall_factor: float) -> void:
	if _holo_orbit_imm == null:
		return
	if is_instance_valid(_holo_ring_mat):
		var col := Color(0.18, 0.96, 0.60, 0.92) if stall_factor < 0.05 else Color(1.0, 0.26, 0.32, 0.86).lerp(Color(1.0, 0.76, 0.26, 0.86), 1.0 - stall_factor)
		_holo_ring_mat.albedo_color = col

	_holo_orbit_imm.clear_surfaces()
	_holo_orbit_imm.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var segs := 36
	for i in range(segs + 1):
		var ang := float(i) / float(segs) * TAU
		var wobble := sin(ang * 3.0 + t * 7.0) * 0.34 * stall_factor
		var r := 0.95 + wobble
		var y_off := cos(ang * 2.0 + t * 5.0) * 0.28 * stall_factor
		_holo_orbit_imm.surface_add_vertex(Vector3(cos(ang) * r, y_off, sin(ang) * r * 0.72))
	_holo_orbit_imm.surface_end()


func _animate_scientists_worried(t: float, delta: float) -> void:
	for i in range(_scientists.size()):
		var sc := _scientists[i]
		if not is_instance_valid(sc):
			continue
		var arms: Array = sc.get_meta("arms", [])
		for a_idx in range(arms.size()):
			var a: Node3D = arms[a_idx]
			if is_instance_valid(a):
				var wave := 0.85 + sin(t * 5.5 + float(i + a_idx)) * 0.35
				a.rotation.z = lerpf(a.rotation.z, wave, clampf(delta * 8.0, 0.0, 1.0))


func _animate_scientists_shock(hop_y: float, delta: float) -> void:
	var base_xs := [1.9, 3.65]
	for i in range(mini(_scientists.size(), 2)):
		var sc := _scientists[i]
		if not is_instance_valid(sc):
			continue
		sc.position.y = -2.15 + hop_y
		sc.position.x = lerpf(sc.position.x, base_xs[i] + 0.35, clampf(delta * 8.0, 0.0, 1.0))
		sc.rotation.y = lerpf(sc.rotation.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		var arms: Array = sc.get_meta("arms", [])
		for a in arms:
			if is_instance_valid(a):
				a.rotation.z = lerpf(a.rotation.z, 2.55, clampf(delta * 12.0, 0.0, 1.0))


func _animate_scientists_amazed(t: float, delta: float) -> void:
	for i in range(_scientists.size()):
		var sc := _scientists[i]
		if not is_instance_valid(sc):
			continue
		sc.position.y = -2.15
		sc.rotation.y = lerpf(sc.rotation.y, -0.25 if i == 0 else -0.45, clampf(delta * 6.0, 0.0, 1.0))
		var arms: Array = sc.get_meta("arms", [])
		for a_idx in range(arms.size()):
			var a: Node3D = arms[a_idx]
			if is_instance_valid(a):
				var clap := 1.45 + sin(t * 11.0 + float(a_idx) * PI) * 0.32
				a.rotation.z = lerpf(a.rotation.z, clap, clampf(delta * 10.0, 0.0, 1.0))


func _make_flat_vector_scientist(
	skin_col: Color,
	hair_col: Color,
	coat_col: Color,
	shirt_col: Color,
	with_glasses: bool,
	with_tablet: bool
) -> Node3D:
	var root := Node3D.new()
	var mat_skin := _make_toon_mat(skin_col, 0.25, 0.10)
	var mat_hair := _make_toon_mat(hair_col, 0.20, 0.04)
	var mat_coat := _make_toon_mat(coat_col, 0.25, 0.03)
	var mat_lapel := _make_toon_mat(Color(0.23, 0.30, 0.40), 0.20, 0.06)
	var mat_trousers := _make_toon_mat(Color(0.12, 0.16, 0.24), 0.20, 0.04)
	var mat_shirt := _make_toon_mat(shirt_col, 0.25, 0.08)

	# Separated navy trousers + shoes grounded on floor (Y = 0)
	for lz in [-0.11, 0.11]:
		var leg := MeshInstance3D.new()
		var lcyl := CylinderMesh.new()
		lcyl.top_radius = 0.085
		lcyl.bottom_radius = 0.075
		lcyl.height = 0.56
		lcyl.radial_segments = 10
		leg.mesh = lcyl
		leg.position = Vector3(0.0, 0.28, lz)
		leg.material_override = mat_trousers
		root.add_child(leg)

	# Light-gray/blue-shaded lab coat torso + dark lapel stripes & inner shirt collar
	var coat := MeshInstance3D.new()
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 0.20
	ccyl.bottom_radius = 0.27
	ccyl.height = 0.72
	ccyl.radial_segments = 12
	coat.mesh = ccyl
	coat.position = Vector3(0.0, 0.80, 0.0)
	coat.material_override = mat_coat
	root.add_child(coat)

	var shirt := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.14, 0.34, 0.14)
	shirt.mesh = sbox
	shirt.position = Vector3(-0.14, 0.96, 0.0)
	shirt.material_override = mat_shirt
	root.add_child(shirt)

	for sz in [-0.09, 0.09]:
		var lapel := MeshInstance3D.new()
		var lbox := BoxMesh.new()
		lbox.size = Vector3(0.06, 0.38, 0.05)
		lapel.mesh = lbox
		lapel.position = Vector3(-0.18, 0.94, sz)
		lapel.rotation.x = 0.18 if sz > 0.0 else -0.18
		lapel.material_override = mat_lapel
		root.add_child(lapel)

	# Skin-toned spherical head + dark hair cap
	var head := MeshInstance3D.new()
	var hsph := SphereMesh.new()
	hsph.radius = 0.21
	hsph.height = 0.42
	head.mesh = hsph
	head.position = Vector3(0.0, 1.36, 0.0)
	head.material_override = mat_skin
	root.add_child(head)

	var hair := MeshInstance3D.new()
	var hrsph := SphereMesh.new()
	hrsph.radius = 0.22
	hrsph.height = 0.26
	hair.mesh = hrsph
	hair.position = Vector3(0.03, 1.46, 0.0)
	hair.material_override = mat_hair
	root.add_child(hair)

	if with_glasses:
		var glasses := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(0.10, 0.065, 0.28)
		glasses.mesh = gbox
		glasses.position = Vector3(-0.18, 1.37, 0.0)
		glasses.material_override = mat_hair
		root.add_child(glasses)

	# Articulated Arms (+ optional glowing cyan tablet/clipboard)
	var arms: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 1.08, s * 0.25)
		pivot.rotation.z = 0.35
		root.add_child(pivot)
		var arm := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(0.11, 0.46, 0.11)
		arm.mesh = abox
		arm.position = Vector3(0.0, -0.20, 0.0)
		arm.material_override = mat_coat
		pivot.add_child(arm)
		if with_tablet and s > 0.0:
			var tab := MeshInstance3D.new()
			var tbox := BoxMesh.new()
			tbox.size = Vector3(0.24, 0.04, 0.18)
			tab.mesh = tbox
			tab.position = Vector3(-0.08, -0.42, 0.0)
			tab.material_override = _make_unshaded_mat(Color(0.32, 0.90, 1.0))
			pivot.add_child(tab)
		arms.append(pivot)
	root.set_meta("arms", arms)
	return root


func play_story_prologue() -> void:
	_play_intro_sequence("story_prologue")


func play_freeplay_intro() -> void:
	_play_intro_sequence("freeplay_intro")


func _play_intro_sequence(kind_name: String) -> void:
	_ensure_freeplay_intro_set()
	if _transition_tween and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_blend = 1.0
	mode = Mode.FREEPLAY_INTRO
	_kind_name = kind_name
	_elapsed = 0.0
	_duration = 19.6
	_skippable = true
	_skip_hold = 0.0
	_fp_intro_skipped = false
	_fp_last_flap_time = -1.0
	_cues_fired.clear()

	if _fp_intro_root:
		_fp_intro_root.visible = true
	if _fp_billboard:
		_fp_billboard.visible = true
	if _fp_egg_top:
		_fp_egg_top.position = Vector3(0.0, 0.42, 0.0)
		_fp_egg_top.rotation = Vector3.ZERO
		_fp_egg_top.visible = true
	if _fp_egg_bot:
		_fp_egg_bot.position = Vector3(0.0, 0.16, 0.0)
		_fp_egg_bot.rotation = Vector3.ZERO
		_fp_egg_bot.visible = true
	if _fp_spring_particles:
		_fp_spring_particles.emitting = false
	if _fp_autumn_particles:
		_fp_autumn_particles.emitting = false
	if _fp_winter_particles:
		_fp_winter_particles.emitting = false
	if _fp_summer_beams:
		_fp_summer_beams.visible = false

	var pmult: float = SettingsManager.particle_density
	for em in [_fp_spring_particles, _fp_autumn_particles, _fp_winter_particles]:
		if em:
			em.amount_ratio = pmult

	if bird:
		bird.set_cinematic_mode(true)
		bird.clear_cutscene_pose()
		GameState.set_suit_state(GameState.SuitState.BARE)
		bird.apply_suit_state(GameState.SuitState.BARE)
		bird.set_orbital_boost(false)
		bird.set_reentry_burn(0.0)
		bird.set_vacuum_trail_mode(false)
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0
		bird.set_growth_stage(0.0)
		bird.global_position = Vector3(-102.0, 2.38, -5.0)
		bird.rotation = Vector3.ZERO

	cutscene_started.emit(_kind_name, "", "", true)


func hide_freeplay_intro(keep_billboard: bool = false) -> void:
	if _fp_intro_root and is_instance_valid(_fp_intro_root):
		_fp_intro_root.visible = false
	if _fp_spring_particles and is_instance_valid(_fp_spring_particles):
		_fp_spring_particles.emitting = false
	if _fp_autumn_particles and is_instance_valid(_fp_autumn_particles):
		_fp_autumn_particles.emitting = false
	if _fp_winter_particles and is_instance_valid(_fp_winter_particles):
		_fp_winter_particles.emitting = false
	if _fp_billboard and is_instance_valid(_fp_billboard):
		_fp_billboard.visible = keep_billboard


func show_freeplay_billboard() -> void:
	_ensure_freeplay_intro_set()
	if _fp_billboard and is_instance_valid(_fp_billboard):
		_fp_billboard.visible = true


func was_freeplay_intro_skipped() -> bool:
	return _fp_intro_skipped


func _process_freeplay_intro(delta: float) -> void:
	var t := _elapsed
	for rotor in _fp_intro_rotors:
		if is_instance_valid(rotor):
			rotor.rotation.z -= delta * 2.8

	# --- BEAT 1 (0.0 - 5.2s): Hatching & Time-Lapse Growth on Sunlit Cliff Nest ---
	if t < 5.2:
		var nest_origin := Vector3(-102.0, 2.25, -5.0)
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0

		if t < 0.85:
			# Stylized geometric egg wobbling gently before cracking (intimate close-up FOV)
			var wob := sin(t * 24.0) * 0.14 * clampf(t / 0.55, 0.2, 1.0)
			if _fp_egg_top:
				_fp_egg_top.position = Vector3(0.0, 0.42, 0.0)
				_fp_egg_top.rotation = Vector3(0.0, 0.0, wob)
			if _fp_egg_bot:
				_fp_egg_bot.rotation = Vector3(0.0, 0.0, wob * 0.7)
			bird.set_growth_stage(0.0)
			bird.set_head_look(0.0, 0.0)
			bird.set_squash_stretch(Vector3(1.0 + absf(wob) * 0.4, 1.0 - absf(wob) * 0.3, 1.0))
			bird.global_position = nest_origin + Vector3(0.0, -0.05, 0.0)
			bird.rotation = Vector3.ZERO
			if t >= 0.52 and not _cues_fired.has("fp_crack1"):
				_cues_fired["fp_crack1"] = true
				AudioDirector.play_egg_crack()
			var k0 := _ease_in_out_quint(t / 0.85)
			_apply_camera_pose(
				nest_origin + Vector3(lerpf(2.8, 1.95, k0), lerpf(1.45, 0.98, k0), lerpf(3.4, 2.5, k0)) + _aero_sway(t, 0.03),
				nest_origin + Vector3(-0.18, 0.36, 0.0),
				lerpf(44.0, 37.0, k0)
			)
			freeplay_intro_env_updated.emit(
				Color(0.20, 0.46, 0.78), Color(0.58, 0.78, 0.90), Color(1.0, 0.78, 0.48),
				Color(0.10, 0.48, 0.70), Vector3(-0.62, 0.34, -0.71).normalized(), 1.85, false
			)
		elif t < 1.55:
			# Egg cracks open & baby Sloppy Bird hatches with elastic squash-and-stretch pop
			var hk := _ease_in_out_quint((t - 0.85) / 0.70)
			if not _cues_fired.has("fp_hatch"):
				_cues_fired["fp_hatch"] = true
				AudioDirector.play_egg_crack()
				AudioDirector.play_baby_chirp(1.22)
				bird.trigger_visual_flap(false)
			if t >= 1.24 and not _cues_fired.has("fp_chirp2"):
				_cues_fired["fp_chirp2"] = true
				AudioDirector.play_baby_chirp(1.30)
			if _fp_egg_top:
				_fp_egg_top.position = Vector3(lerpf(0.0, -0.68, hk), 0.42 + sin(hk * PI) * 0.72 - hk * 0.38, lerpf(0.0, -0.34, hk))
				_fp_egg_top.rotation = Vector3(hk * 0.65, 0.0, lerpf(0.0, 1.48, hk))
			if _fp_egg_bot:
				_fp_egg_bot.rotation = Vector3(0.0, 0.0, lerpf(0.0, -0.18, hk))
			bird.set_growth_stage(0.0)
			var pop_env := sin(hk * PI)
			bird.set_squash_stretch(Vector3(1.0 - pop_env * 0.16, 1.0 + pop_env * 0.26, 1.0 - pop_env * 0.14))
			bird.set_head_look(sin(hk * TAU) * 0.28, pop_env * 0.16)
			var pop_y := pop_env * 0.56 + hk * 0.30
			bird.global_position = nest_origin + Vector3(lerpf(0.0, 0.14, hk), pop_y, 0.0)
			bird.rotation = Vector3(0.0, sin(hk * TAU) * 0.25, 0.0)
			_apply_camera_pose(
				nest_origin + Vector3(lerpf(1.95, 1.72, hk), lerpf(0.98, 0.92, hk), lerpf(2.5, 2.30, hk)) + _aero_sway(t, 0.03),
				nest_origin + Vector3(0.05, 0.42, 0.0),
				lerpf(37.0, 40.0, hk)
			)
			freeplay_intro_env_updated.emit(
				Color(0.18, 0.48, 0.82), Color(0.54, 0.80, 0.92), Color(1.0, 0.80, 0.50),
				Color(0.10, 0.50, 0.72), Vector3(-0.48, 0.42, -0.77).normalized(), 1.92, false
			)
		else:
			# Time-lapse growth: sun sweeps rapidly across the nest while chick hops & morphs into adult
			var gk := clampf((t - 1.55) / 3.20, 0.0, 1.0)
			var grow_t := _smoothstep(gk)
			bird.set_growth_stage(grow_t)

			if t >= 2.25 and not _cues_fired.has("fp_chirp3"):
				_cues_fired["fp_chirp3"] = true
				AudioDirector.play_baby_chirp(1.08)
			if t >= 3.25 and not _cues_fired.has("fp_grow_flap"):
				_cues_fired["fp_grow_flap"] = true
				bird.trigger_visual_flap(true)
			if t >= 4.78 and not _cues_fired.has("fp_leap"):
				_cues_fired["fp_leap"] = true
				AudioDirector.play_chime(4, 392.0)
				bird.trigger_visual_flap(true)

			# Rapid day-cycle sunlight sweep across the cliff & nest shadow
			var cycle := gk * TAU * 2.25
			var sun_x := cos(cycle) * 0.82
			var sun_y := 0.26 + absf(sin(cycle)) * 0.58
			var sun_dir := Vector3(sun_x, sun_y, -0.68).normalized()
			var warm_day := 0.5 + 0.5 * sin(cycle)
			var tl_top := Color(0.14, 0.34, 0.68).lerp(Color(0.24, 0.56, 0.90), warm_day)
			var tl_mid := Color(0.46, 0.62, 0.82).lerp(Color(0.56, 0.84, 0.95), warm_day)
			var tl_hor := Color(1.0, 0.58, 0.38).lerp(Color(1.0, 0.86, 0.58), warm_day)
			if _fp_nest_shadow:
				_fp_nest_shadow.position = Vector3(-sun_x * 0.65, 0.09, 0.24 + sin(cycle) * 0.20)
				_fp_nest_shadow.scale = Vector3(1.0 + absf(sun_x) * 0.65, 1.0, 0.88)

			# Chick hops & walks around the nest then anticipates with a crouch before cliff leap
			var walk_x := lerpf(0.15, 2.85, _ease_in_out_cubic(gk))
			var walk_z := sin(gk * TAU * 1.5) * 0.52 * (1.0 - gk * 0.85)
			var hop_freq := lerpf(13.0, 6.5, gk)
			var hop_y := absf(sin((t - 1.55) * hop_freq)) * lerpf(0.26, 0.08, gk)
			var crouch := 0.0
			var leap_sq := Vector3.ONE
			if t >= 4.75:
				var lk := clampf((t - 4.75) / 0.45, 0.0, 1.0)
				walk_x = lerpf(2.85, 5.2, _ease_in_out_quint(lk))
				hop_y = -0.14 * sin(minf(lk * 2.2, 1.0) * PI) + maxf(lk - 0.35, 0.0) * 1.45
				crouch = lk
				if lk < 0.38:
					var ant := sin((lk / 0.38) * PI)
					leap_sq = Vector3(1.0 + ant * 0.16, 1.0 - ant * 0.24, 1.0 + ant * 0.12)
				else:
					var spr := sin(((lk - 0.38) / 0.62) * PI)
					leap_sq = Vector3(1.0 + spr * 0.18, 1.0 + spr * 0.12, 1.0 - spr * 0.10)
			bird.set_squash_stretch(leap_sq)
			bird.set_head_look(sin(gk * TAU * 1.2) * 0.22 * (1.0 - crouch), lerpf(0.05, 0.16, crouch))
			bird.global_position = nest_origin + Vector3(walk_x, 0.28 + hop_y, walk_z)
			var yaw := atan2(-cos(gk * TAU * 1.5) * 0.38 * (1.0 - gk), 1.0)
			bird.rotation = Vector3(0.0, yaw, lerpf(0.0, 0.22, crouch))

			var orbit_ang := lerpf(0.55, -0.42, _ease_in_out_quint(clampf((t - 1.55) / 3.65, 0.0, 1.0)))
			var cam_r := lerpf(2.9, 4.4, gk)
			var cam_pos := bird.global_position + Vector3(sin(orbit_ang) * cam_r, lerpf(0.95, 1.35, gk), cos(orbit_ang) * cam_r) + _aero_sway(t, 0.04)
			_apply_camera_pose(cam_pos, bird.global_position + Vector3(0.65, 0.18, 0.0), lerpf(40.0, 52.0, gk))
			freeplay_intro_env_updated.emit(tl_top, tl_mid, tl_hor, Color(0.10, 0.50, 0.72), sun_dir, lerpf(1.55, 2.15, warm_day), false)

	# --- BEAT 2 (5.2 - 10.4s): First Flight & Complex 3D City Canyon ---
	elif t < 10.4:
		var k2 := clampf((t - 5.2) / 5.2, 0.0, 1.0)
		bird.set_growth_stage(1.0)
		bird.set_squash_stretch(Vector3.ONE)
		bird.set_trail_enabled(true)
		bird.effective_scroll_speed = 11.8

		if t - _fp_last_flap_time >= 0.72:
			_fp_last_flap_time = t
			bird.trigger_visual_flap(true)
		if t >= 6.4 and not _cues_fired.has("fp_city_chime"):
			_cues_fired["fp_city_chime"] = true
			AudioDirector.play_chime(2, 440.0)

		# Smooth 3D weaving path through the skyscraper canyon & glass sky-bridges
		var bx := lerpf(-96.8, -44.0, k2)
		var bz := sin(k2 * TAU * 1.65) * 3.15 * sin(clampf(k2 * 3.2, 0.0, 1.0) * PI * 0.5)
		var by := 2.95 + sin(k2 * TAU * 2.1 + 0.5) * 1.25 - cos(k2 * PI) * 0.45
		var dz_dt := cos(k2 * TAU * 1.65) * 3.15 * TAU * 1.65 / 5.2
		var dy_dt := cos(k2 * TAU * 2.1 + 0.5) * 1.25 * TAU * 2.1 / 5.2
		bird.global_position = Vector3(bx, by, bz)
		bird.rotation = Vector3(
			clampf(dz_dt * 0.065, -0.52, 0.52),
			clampf(-dz_dt * 0.032, -0.35, 0.35),
			clampf(dy_dt * 0.055, -0.32, 0.36)
		)
		bird.set_head_look(clampf(-dz_dt * 0.055, -0.34, 0.34), clampf(dy_dt * 0.04, -0.18, 0.18))

		# Sweeping 3D tracking camera showcasing canyon height & glass bridges
		var cam_side := sin(k2 * PI * 1.35) * 2.2
		var cam_pos := bird.global_position + Vector3(-5.8 + sin(k2 * PI) * 1.1, 1.15 - cos(k2 * PI * 1.4) * 0.75, 2.8 + cam_side) + _aero_sway(t, 0.09)
		var cam_look := bird.global_position + Vector3(7.5, -0.15, -bz * 0.35)
		_apply_camera_pose(cam_pos, cam_look, lerpf(52.0, 62.0, sin(k2 * PI)))
		freeplay_intro_env_updated.emit(
			Color(0.12, 0.28, 0.58), Color(0.42, 0.60, 0.84), Color(1.0, 0.68, 0.44),
			Color(0.12, 0.18, 0.28), Vector3(0.55, 0.32, -0.77).normalized(), 2.05, false
		)

	# --- BEAT 3 (10.4 - 16.0s): Time-Lapse Across All Biomes & Four Seasons ---
	elif t < 16.0:
		var k3 := clampf((t - 10.4) / 5.6, 0.0, 1.0)
		bird.set_growth_stage(1.0)
		bird.set_squash_stretch(Vector3.ONE)
		bird.set_trail_enabled(true)
		bird.effective_scroll_speed = 16.0

		if t - _fp_last_flap_time >= 0.56:
			_fp_last_flap_time = t
			bird.trigger_visual_flap(true)

		var bx := lerpf(-44.0, -8.0, k3)
		var bz := sin(k3 * TAU * 1.8) * 2.1 * (1.0 - k3 * 0.72)
		var by := 2.4 + sin(k3 * TAU * 2.2) * 0.95
		bird.global_position = Vector3(bx, by, bz)
		bird.rotation = Vector3(
			clampf(cos(k3 * TAU * 1.8) * 0.34 * (1.0 - k3 * 0.6), -0.40, 0.40),
			clampf(-cos(k3 * TAU * 1.8) * 0.16, -0.25, 0.25),
			clampf(cos(k3 * TAU * 2.2) * 0.20, -0.28, 0.28)
		)
		bird.set_head_look(clampf(-cos(k3 * TAU * 1.8) * 0.22, -0.28, 0.28), 0.04)

		# Keep active seasonal particles anchored around the bird's flight corridor
		var season_pos := bird.global_position + Vector3(5.5, 1.8, 0.0)
		if _fp_spring_particles:
			_fp_spring_particles.global_position = season_pos
			_fp_spring_particles.emitting = (k3 < 0.28)
		if _fp_summer_beams:
			_fp_summer_beams.visible = (k3 >= 0.22 and k3 < 0.54)
		if _fp_autumn_particles:
			_fp_autumn_particles.global_position = season_pos
			_fp_autumn_particles.emitting = (k3 >= 0.46 and k3 < 0.78)
		if _fp_winter_particles:
			_fp_winter_particles.global_position = season_pos
			_fp_winter_particles.emitting = (k3 >= 0.72)

		# Smoothly cycle sky & lighting across Spring -> Summer -> Autumn -> Winter
		var s_top: Color
		var s_mid: Color
		var s_hor: Color
		var s_gnd: Color
		var s_sun: Vector3
		var s_en: float = 1.95
		if k3 < 0.25:
			var sk := _smoothstep(k3 / 0.25)
			s_top = Color(0.24, 0.52, 0.84).lerp(Color(0.28, 0.60, 0.90), sk)
			s_mid = Color(0.76, 0.80, 0.92).lerp(Color(0.95, 0.82, 0.88), sk)
			s_hor = Color(1.0, 0.80, 0.82).lerp(Color(1.0, 0.88, 0.78), sk)
			s_gnd = Color(0.24, 0.56, 0.34)
			s_sun = Vector3(0.42, 0.46, -0.78).normalized()
		elif k3 < 0.50:
			var sk := _smoothstep((k3 - 0.25) / 0.25)
			s_top = Color(0.28, 0.60, 0.90).lerp(Color(0.10, 0.48, 0.88), sk)
			s_mid = Color(0.95, 0.82, 0.88).lerp(Color(0.42, 0.82, 0.96), sk)
			s_hor = Color(1.0, 0.88, 0.78).lerp(Color(1.0, 0.92, 0.58), sk)
			s_gnd = Color(0.14, 0.48, 0.26)
			s_sun = Vector3(0.28, 0.64, -0.72).normalized()
			s_en = 2.25
		elif k3 < 0.75:
			var sk := _smoothstep((k3 - 0.50) / 0.25)
			s_top = Color(0.10, 0.48, 0.88).lerp(Color(0.24, 0.24, 0.52), sk)
			s_mid = Color(0.42, 0.82, 0.96).lerp(Color(0.86, 0.46, 0.34), sk)
			s_hor = Color(1.0, 0.92, 0.58).lerp(Color(1.0, 0.60, 0.28), sk)
			s_gnd = Color(0.46, 0.22, 0.14)
			s_sun = Vector3(0.62, 0.24, -0.75).normalized()
			s_en = 1.85
		else:
			var sk := _smoothstep((k3 - 0.75) / 0.25)
			s_top = Color(0.24, 0.24, 0.52).lerp(Color(0.14, 0.26, 0.50), sk)
			s_mid = Color(0.86, 0.46, 0.34).lerp(Color(0.56, 0.74, 0.88), sk)
			s_hor = Color(1.0, 0.60, 0.28).lerp(Color(0.88, 0.95, 1.0), sk)
			s_gnd = Color(0.76, 0.84, 0.92)
			s_sun = Vector3(0.44, 0.34, -0.83).normalized()
			s_en = 1.75

		if k3 >= 0.50 and not _cues_fired.has("fp_autumn_chime"):
			_cues_fired["fp_autumn_chime"] = true
			AudioDirector.play_chime(3, 392.0)
		if k3 >= 0.75 and not _cues_fired.has("fp_winter_chime"):
			_cues_fired["fp_winter_chime"] = true
			AudioDirector.play_chime(5, 329.63)

		var sweep_z := lerpf(4.8, 3.6, k3) + sin(k3 * PI * 2.0) * 1.6
		var cam_pos := bird.global_position + Vector3(-5.2, 1.45 + cos(k3 * PI * 2.0) * 0.45, sweep_z) + _aero_sway(t, 0.08)
		_apply_camera_pose(cam_pos, bird.global_position + Vector3(8.5, -0.1, 0.0), lerpf(58.0, 52.0, _ease_in_out_quint(k3)))
		freeplay_intro_env_updated.emit(s_top, s_mid, s_hor, s_gnd, s_sun, s_en, k3 >= 0.86)

	# --- BEAT 4 (16.0 - 19.6s): Emerging from Winter Clouds -> Flappy Bird Billboard -> Seamless 3D-to-2D Arc ---
	else:
		var k4 := clampf((t - 16.0) / 3.6, 0.0, 1.0)
		bird.set_growth_stage(1.0)
		bird.set_squash_stretch(Vector3.ONE)
		bird.set_trail_enabled(true)
		bird.effective_scroll_speed = lerpf(12.0, float(bird.planet.get("cruise_speed", 7.8)), k4)
		if _fp_spring_particles:
			_fp_spring_particles.emitting = false
		if _fp_autumn_particles:
			_fp_autumn_particles.emitting = false
		if _fp_winter_particles:
			_fp_winter_particles.emitting = (k4 < 0.22)
		if _fp_summer_beams:
			_fp_summer_beams.visible = false

		if t - _fp_last_flap_time >= 0.68:
			_fp_last_flap_time = t
			bird.trigger_visual_flap(true)
		if k4 >= 0.25 and not _cues_fired.has("fp_billboard_chime"):
			_cues_fired["fp_billboard_chime"] = true
			AudioDirector.play_chime(4, 440.0)

		# Smoothly converge bird onto Z = 0 lane at (0.0, 1.0, 0.0)
		var pos_k := _ease_in_out_quint(k4)
		var bx := lerpf(-8.0, 0.0, pos_k)
		var by := lerpf(2.2, 1.0, pos_k) + sin(k4 * PI) * 0.35
		var bz := lerpf(0.45, 0.0, _smoothstep(clampf(k4 * 2.0, 0.0, 1.0)))
		bird.global_position = Vector3(bx, by, bz)
		bird.rotation = Vector3(0.0, 0.0, lerpf(-0.08, 0.0, pos_k))
		# Overlapping head-look glancing toward the roadside "CLASSIC FLIGHT '13" billboard
		bird.set_head_look(lerpf(-0.32, 0.0, _smoothstep(clampf((k4 - 0.35) / 0.55, 0.0, 1.0))), lerpf(-0.06, 0.0, pos_k))

		# Transition sky cleanly from winter clouds into Earth Freeplay opening warm sky
		var sky_k := _smoothstep(clampf(k4 / 0.55, 0.0, 1.0))
		freeplay_intro_env_updated.emit(
			Color(0.14, 0.26, 0.50).lerp(Color(0.18, 0.50, 0.84), sky_k),
			Color(0.56, 0.74, 0.88).lerp(Color(0.50, 0.80, 0.92), sky_k),
			Color(0.88, 0.95, 1.0).lerp(Color(0.98, 0.84, 0.56), sky_k),
			Color(0.76, 0.84, 0.92).lerp(Color(0.32, 0.62, 0.28), sky_k),
			Vector3(0.42, 0.34, -0.84).normalized(),
			lerpf(1.75, 1.90, sky_k),
			true
		)

		# Rule-of-thirds composition framing Sloppy Bird lower-left and Billboard + Obstacles right two-thirds
		var behind_pos := bird.global_position + Vector3(-5.0, 1.35, 3.2) + _aero_sway(t, 0.05) * (1.0 - k4)
		var behind_look := Vector3(14.5, -0.35, -1.2)
		var gameplay_pos := Vector3(
			bird.global_position.x + GAMEPLAY_CAM_OFFSET.x,
			clampf(bird.global_position.y * 0.18 + GAMEPLAY_CAM_OFFSET.y, -1.0, 1.5),
			GAMEPLAY_CAM_OFFSET.z
		)
		var gameplay_look := Vector3(
			bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x,
			clampf(bird.global_position.y * 0.14 + GAMEPLAY_LOOK_OFFSET.y, -1.0, 1.4),
			0.0
		)

		if k4 < 0.32:
			var rk := _ease_in_out_quint(k4 / 0.32)
			var enter_pos := bird.global_position + Vector3(-5.2, 1.55, 3.6) + _aero_sway(t, 0.05)
			_apply_camera_pose(enter_pos.lerp(behind_pos, rk), (bird.global_position + Vector3(8.5, -0.1, 0.0)).lerp(behind_look, rk), lerpf(52.0, 49.0, rk))
		else:
			var arc_k := _ease_in_out_quint((k4 - 0.32) / 0.68)
			# Sweeping orbital arc around the side of the bird into exact Z=0 side-scroller lock
			var cam_pos := behind_pos.lerp(gameplay_pos, arc_k)
			cam_pos.z += sin(arc_k * PI) * 2.2
			cam_pos.y += sin(arc_k * PI) * 0.55
			var cam_look := behind_look.lerp(gameplay_look, arc_k)
			_apply_camera_pose(cam_pos, cam_look, lerpf(50.0, GAMEPLAY_FOV, arc_k))

	if t >= _duration:
		_finish_current_cutscene()


func _ensure_freeplay_intro_set() -> void:
	if _fp_intro_root and is_instance_valid(_fp_intro_root):
		return
	var host := get_parent() if get_parent() else self
	_fp_intro_root = Node3D.new()
	_fp_intro_root.name = "FreeplayIntroSet"
	_fp_intro_root.visible = false
	host.add_child(_fp_intro_root)

	_build_fp_cliff_and_nest()
	_build_fp_city_canyon()
	_build_fp_four_seasons_corridor()
	_build_fp_flappy_billboard(host)


func _build_fp_cliff_and_nest() -> void:
	var cliff_root := Node3D.new()
	cliff_root.name = "Beat1CliffNest"
	cliff_root.position = Vector3(-102.0, 2.25, -5.0)
	_fp_intro_root.add_child(cliff_root)

	var mat_rock := _make_toon_mat(Color(0.32, 0.36, 0.44), 0.28, 0.08)
	var mat_grass := _make_toon_mat(Color(0.28, 0.68, 0.36), 0.34, 0.14)
	var mat_twig := _make_toon_mat(Color(0.56, 0.36, 0.20), 0.25, 0.10)
	var mat_straw := _make_toon_mat(Color(0.86, 0.72, 0.40), 0.30, 0.16)
	var mat_egg := _make_toon_mat(Color(0.99, 0.96, 0.88), 0.45, 0.22)
	var mat_spot := _make_toon_mat(Color(0.40, 0.72, 0.92), 0.35, 0.18)
	var mat_ocean := _make_unshaded_mat(Color(0.12, 0.56, 0.78))

	# Coastal cliff promontory + grass terrace + sparkling sea below
	var sea := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(56.0, 0.4, 48.0)
	sea.mesh = sbox
	sea.position = Vector3(12.0, -7.8, 0.0)
	sea.material_override = mat_ocean
	cliff_root.add_child(sea)

	var rock := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(10.5, 8.6, 8.2)
	rock.mesh = rbox
	rock.position = Vector3(0.4, -4.35, -0.2)
	rock.material_override = mat_rock
	cliff_root.add_child(rock)

	var ledge := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = Vector3(5.6, 1.2, 4.8)
	ledge.mesh = lbox
	ledge.position = Vector3(4.2, -0.65, 0.0)
	ledge.material_override = mat_rock
	cliff_root.add_child(ledge)

	var grass_cap := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(11.6, 0.32, 8.4)
	grass_cap.mesh = gbox
	grass_cap.position = Vector3(1.2, -0.02, -0.1)
	grass_cap.material_override = mat_grass
	cliff_root.add_child(grass_cap)

	# Geometric twig nest ring + inner cushion
	var nest_rim := MeshInstance3D.new()
	var ntorus := TorusMesh.new()
	ntorus.inner_radius = 0.62
	ntorus.outer_radius = 1.05
	ntorus.rings = 18
	ntorus.ring_segments = 10
	nest_rim.mesh = ntorus
	nest_rim.scale = Vector3(1.0, 0.52, 1.0)
	nest_rim.position = Vector3(0.0, 0.24, 0.0)
	nest_rim.material_override = mat_twig
	cliff_root.add_child(nest_rim)

	var cushion := MeshInstance3D.new()
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 0.72
	ccyl.bottom_radius = 0.84
	ccyl.height = 0.18
	ccyl.radial_segments = 16
	cushion.mesh = ccyl
	cushion.position = Vector3(0.0, 0.14, 0.0)
	cushion.material_override = mat_straw
	cliff_root.add_child(cushion)

	# Moving time-lapse shadow proxy sweeping across the nest
	_fp_nest_shadow = MeshInstance3D.new()
	var sh_cyl := CylinderMesh.new()
	sh_cyl.top_radius = 0.82
	sh_cyl.bottom_radius = 0.82
	sh_cyl.height = 0.02
	sh_cyl.radial_segments = 16
	_fp_nest_shadow.mesh = sh_cyl
	_fp_nest_shadow.position = Vector3(0.3, 0.09, 0.2)
	_fp_nest_shadow.material_override = _make_unshaded_mat(Color(0.06, 0.12, 0.22, 0.24))
	cliff_root.add_child(_fp_nest_shadow)

	# Stylized geometric 2-half egg
	_fp_egg_bot = Node3D.new()
	_fp_egg_bot.position = Vector3(0.0, 0.16, 0.0)
	cliff_root.add_child(_fp_egg_bot)
	var eb_m := MeshInstance3D.new()
	var eb_c := CylinderMesh.new()
	eb_c.top_radius = 0.42
	eb_c.bottom_radius = 0.26
	eb_c.height = 0.34
	eb_c.radial_segments = 16
	eb_m.mesh = eb_c
	eb_m.position = Vector3(0.0, 0.14, 0.0)
	eb_m.material_override = mat_egg
	_fp_egg_bot.add_child(eb_m)

	_fp_egg_top = Node3D.new()
	_fp_egg_top.position = Vector3(0.0, 0.42, 0.0)
	cliff_root.add_child(_fp_egg_top)
	var et_m := MeshInstance3D.new()
	var et_c := CylinderMesh.new()
	et_c.top_radius = 0.10
	et_c.bottom_radius = 0.42
	et_c.height = 0.42
	et_c.radial_segments = 16
	et_m.mesh = et_c
	et_m.position = Vector3(0.0, 0.18, 0.0)
	et_m.material_override = mat_egg
	_fp_egg_top.add_child(et_m)
	for sp_pos in [Vector3(0.24, 0.14, 0.22), Vector3(-0.22, 0.22, 0.20), Vector3(0.08, 0.28, -0.24)]:
		var sp := MeshInstance3D.new()
		var sp_s := SphereMesh.new()
		sp_s.radius = 0.075
		sp_s.height = 0.15
		sp.mesh = sp_s
		sp.position = sp_pos
		sp.material_override = mat_spot
		_fp_egg_top.add_child(sp)


func _build_fp_city_canyon() -> void:
	var city := Node3D.new()
	city.name = "Beat2CityCanyon"
	_fp_intro_root.add_child(city)

	var mat_tower_a := _make_toon_mat(Color(0.20, 0.30, 0.48), 0.55, 0.12)
	var mat_tower_b := _make_toon_mat(Color(0.26, 0.38, 0.58), 0.62, 0.14)
	var mat_tower_c := _make_toon_mat(Color(0.16, 0.24, 0.40), 0.50, 0.10)
	var mat_accent := _make_toon_mat(Color(0.96, 0.72, 0.44), 0.50, 0.24)
	var mat_glass := _make_unshaded_mat(Color(0.45, 0.88, 1.0, 0.44))
	var mat_win := _make_unshaded_mat(Color(1.0, 0.90, 0.66, 0.88))
	var mat_road := _make_toon_mat(Color(0.12, 0.16, 0.24), 0.15, 0.06)
	var mat_lane := _make_unshaded_mat(Color(1.0, 0.84, 0.40, 0.80))
	var mat_turb := _make_toon_mat(Color(0.95, 0.97, 1.0), 0.55, 0.26)
	var tower_mats: Array[StandardMaterial3D] = [mat_tower_a, mat_tower_b, mat_tower_c]

	# Sunlit canyon avenue roadbed
	var road := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(54.0, 0.5, 26.0)
	road.mesh = rbox
	road.position = Vector3(-68.0, -5.6, 0.0)
	road.material_override = mat_road
	city.add_child(road)
	for lx in range(-90, -44, 5):
		var dash := MeshInstance3D.new()
		var dbox := BoxMesh.new()
		dbox.size = Vector3(2.4, 0.06, 0.32)
		dash.mesh = dbox
		dash.position = Vector3(float(lx), -5.30, 0.0)
		dash.material_override = mat_lane
		city.add_child(dash)

	# Towering flat-vector 3D skyscrapers flanking both sides of the canyon
	var rng := RandomNumberGenerator.new()
	rng.seed = 202602
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var tx := -88.0
		var idx := 0
		while tx < -44.0:
			var w := rng.randf_range(3.0, 4.6)
			var d := rng.randf_range(3.4, 5.2)
			var h := rng.randf_range(10.5, 19.5)
			var tz: float = side * rng.randf_range(6.4, 9.4)
			var tmat: StandardMaterial3D = tower_mats[idx % tower_mats.size()]

			var tower := MeshInstance3D.new()
			var tbox := BoxMesh.new()
			tbox.size = Vector3(w, h, d)
			tower.mesh = tbox
			tower.position = Vector3(tx, -5.4 + h * 0.5, tz)
			tower.material_override = tmat
			city.add_child(tower)

			# Setback crown + optional antenna spire
			var crown_h := rng.randf_range(1.4, 2.8)
			var crown := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(w * 0.68, crown_h, d * 0.68)
			crown.mesh = cbox
			crown.position = Vector3(tx, -5.4 + h + crown_h * 0.5, tz)
			crown.material_override = mat_accent if (idx % 4 == 0) else tmat
			city.add_child(crown)

			# Crisp glowing facade window bands facing the canyon
			for wy in range(3):
				var wstrip := MeshInstance3D.new()
				var wsbox := BoxMesh.new()
				wsbox.size = Vector3(w * 0.72, 0.42, 0.08)
				wstrip.mesh = wsbox
				wstrip.position = Vector3(tx, -2.5 + float(wy) * 3.1, tz - side * (d * 0.5 + 0.05))
				wstrip.material_override = mat_win
				city.add_child(wstrip)

			# Rooftop wind turbine on select towers
			if idx % 3 == 1:
				var mast := MeshInstance3D.new()
				var mc := CylinderMesh.new()
				mc.top_radius = 0.06
				mc.bottom_radius = 0.09
				mc.height = 2.6
				mast.mesh = mc
				mast.position = Vector3(tx, -5.4 + h + crown_h + 1.3, tz)
				mast.material_override = mat_turb
				city.add_child(mast)

				var rotor := Node3D.new()
				rotor.position = Vector3(tx, -5.4 + h + crown_h + 2.55, tz - side * 0.18)
				city.add_child(rotor)
				for b in range(3):
					var blade := MeshInstance3D.new()
					var bb := BoxMesh.new()
					bb.size = Vector3(0.14, 1.45, 0.04)
					blade.mesh = bb
					blade.position = Vector3(0.0, 0.72, 0.0)
					blade.material_override = mat_turb
					var bp := Node3D.new()
					bp.rotation.z = float(b) * TAU / 3.0
					bp.add_child(blade)
					rotor.add_child(bp)
				_fp_intro_rotors.append(rotor)

			tx += w + rng.randf_range(0.9, 2.2)
			idx += 1

	# 3 Translucent Glass Sky-Bridges spanning across the canyon avenue
	for br in [
		{"x": -79.0, "y": 4.2},
		{"x": -65.0, "y": 1.6},
		{"x": -52.5, "y": 4.6},
	]:
		var bridge := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(2.4, 1.15, 13.8)
		bridge.mesh = bbox
		bridge.position = Vector3(float(br["x"]), float(br["y"]), 0.0)
		bridge.material_override = mat_glass
		city.add_child(bridge)
		for rail_y in [-0.58, 0.58]:
			var rail := MeshInstance3D.new()
			var r_b := BoxMesh.new()
			r_b.size = Vector3(2.55, 0.14, 14.0)
			rail.mesh = r_b
			rail.position = Vector3(float(br["x"]), float(br["y"]) + rail_y, 0.0)
			rail.material_override = mat_accent
			city.add_child(rail)


func _build_fp_four_seasons_corridor() -> void:
	var corr := Node3D.new()
	corr.name = "Beat3FourSeasons"
	_fp_intro_root.add_child(corr)

	# 1. SPRING (x = -44..-35): Rolling pastel farmland, red barn, blooming pink cherry trees
	var mat_spring_hill := _make_toon_mat(Color(0.46, 0.78, 0.42), 0.35, 0.14)
	var mat_barn := _make_toon_mat(Color(0.84, 0.26, 0.24), 0.35, 0.14)
	var mat_trunk := _make_toon_mat(Color(0.42, 0.28, 0.18), 0.20, 0.08)
	var mat_blossom := _make_toon_mat(Color(1.0, 0.72, 0.82), 0.45, 0.24)
	for sx in [-42.5, -39.0, -36.0]:
		var hill := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 5.4
		hs.height = 4.6
		hill.mesh = hs
		hill.position = Vector3(sx, -4.6, -5.5 if sx < -39.5 else 5.2)
		hill.material_override = mat_spring_hill
		corr.add_child(hill)
	var barn := MeshInstance3D.new()
	var barn_b := BoxMesh.new()
	barn_b.size = Vector3(2.6, 2.0, 2.2)
	barn.mesh = barn_b
	barn.position = Vector3(-40.2, -1.6, -5.2)
	barn.material_override = mat_barn
	corr.add_child(barn)
	for pos in [Vector3(-42.0, -1.8, 4.4), Vector3(-37.8, -1.5, -4.4), Vector3(-36.2, -1.7, 4.2)]:
		var tr := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.14
		tc.bottom_radius = 0.20
		tc.height = 1.8
		tr.mesh = tc
		tr.position = pos
		tr.material_override = mat_trunk
		corr.add_child(tr)
		var can := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 1.25
		cs.height = 1.9
		can.mesh = cs
		can.position = pos + Vector3(0.0, 1.35, 0.0)
		can.material_override = mat_blossom
		corr.add_child(can)

	# 2. SUMMER (x = -35..-26): Vibrant emerald hills, pine groves, diagonal golden sunbeams
	var mat_summer_hill := _make_toon_mat(Color(0.16, 0.58, 0.32), 0.40, 0.14)
	var mat_pine := _make_toon_mat(Color(0.10, 0.44, 0.24), 0.35, 0.12)
	for smx in [-33.5, -30.0, -27.2]:
		var sh := MeshInstance3D.new()
		var ss := SphereMesh.new()
		ss.radius = 5.6
		ss.height = 5.4
		sh.mesh = ss
		sh.position = Vector3(smx, -4.2, -5.6 if smx > -31.0 else 5.5)
		sh.material_override = mat_summer_hill
		corr.add_child(sh)
	for ppos in [Vector3(-33.0, -1.4, -4.6), Vector3(-31.2, -1.5, 4.4), Vector3(-28.6, -1.3, -4.2), Vector3(-27.0, -1.6, 4.5)]:
		var cone := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.05
		cc.bottom_radius = 1.05
		cc.height = 3.2
		cc.radial_segments = 10
		cone.mesh = cc
		cone.position = ppos + Vector3(0.0, 1.1, 0.0)
		cone.material_override = mat_pine
		corr.add_child(cone)

	_fp_summer_beams = Node3D.new()
	_fp_summer_beams.visible = false
	corr.add_child(_fp_summer_beams)
	var mat_beam := _make_unshaded_mat(Color(1.0, 0.94, 0.62, 0.18))
	mat_beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	for bx_i in [-33.8, -30.5, -27.5]:
		var beam := MeshInstance3D.new()
		var bq := QuadMesh.new()
		bq.size = Vector2(2.6, 15.0)
		beam.mesh = bq
		beam.position = Vector3(bx_i, 2.5, -3.5)
		beam.rotation = Vector3(0.0, 0.0, -0.34)
		beam.material_override = mat_beam
		_fp_summer_beams.add_child(beam)

	# 3. AUTUMN (x = -26..-17): Red sandstone mesas & rich amber/crimson trees
	var mat_mesa := _make_toon_mat(Color(0.76, 0.34, 0.22), 0.36, 0.12)
	var mat_amber := _make_toon_mat(Color(0.96, 0.56, 0.16), 0.45, 0.20)
	var mat_crimson := _make_toon_mat(Color(0.84, 0.24, 0.20), 0.42, 0.18)
	for mcfg in [
		{"pos": Vector3(-24.2, -2.0, -6.4), "sz": Vector3(5.2, 6.2, 4.2)},
		{"pos": Vector3(-20.4, -2.4, 5.8), "sz": Vector3(4.8, 5.4, 4.0)},
		{"pos": Vector3(-18.2, -1.8, -6.0), "sz": Vector3(4.4, 6.6, 3.8)},
	]:
		var mesa := MeshInstance3D.new()
		var mbox := BoxMesh.new()
		mbox.size = mcfg["sz"]
		mesa.mesh = mbox
		mesa.position = mcfg["pos"]
		mesa.material_override = mat_mesa
		corr.add_child(mesa)
	for idx_a in range(4):
		var ax := -25.0 + float(idx_a) * 2.3
		var az := -4.0 if idx_a % 2 == 0 else 4.0
		var leaf := MeshInstance3D.new()
		var ls := SphereMesh.new()
		ls.radius = 1.25
		ls.height = 2.0
		leaf.mesh = ls
		leaf.position = Vector3(ax, -0.5, az)
		leaf.material_override = mat_amber if idx_a % 2 == 0 else mat_crimson
		corr.add_child(leaf)

	# 4. WINTER (x = -17..-8): Snow-dusted peaks, frost pines, and exit cloud bank
	var mat_peak := _make_toon_mat(Color(0.38, 0.48, 0.64), 0.38, 0.12)
	var mat_snow := _make_toon_mat(Color(0.95, 0.98, 1.0), 0.50, 0.28)
	for wcfg in [
		{"pos": Vector3(-15.6, -2.4, -6.4), "h": 9.0, "r": 3.8},
		{"pos": Vector3(-12.4, -2.2, 6.2), "h": 8.4, "r": 3.5},
		{"pos": Vector3(-10.2, -2.0, -6.0), "h": 9.4, "r": 3.8},
	]:
		var pk := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.08
		pc.bottom_radius = float(wcfg["r"])
		pc.height = float(wcfg["h"])
		pc.radial_segments = 8
		pk.mesh = pc
		pk.position = wcfg["pos"]
		pk.material_override = mat_peak
		corr.add_child(pk)

		var cap := MeshInstance3D.new()
		var capc := CylinderMesh.new()
		capc.top_radius = 0.06
		capc.bottom_radius = float(wcfg["r"]) * 0.44
		capc.height = float(wcfg["h"]) * 0.40
		capc.radial_segments = 8
		cap.mesh = capc
		cap.position = (wcfg["pos"] as Vector3) + Vector3(0.0, float(wcfg["h"]) * 0.31, 0.0)
		cap.material_override = mat_snow
		corr.add_child(cap)

	# Soft translucent winter cloud gate at x = -16.5..-14.0 (behind Beat 4 camera so billboard is 100% clear)
	var mat_wcloud := _make_unshaded_mat(Color(0.95, 0.98, 1.0, 0.48))
	for cpos in [
		Vector3(-16.2, 4.4, -3.6), Vector3(-15.4, -1.2, -3.8), Vector3(-14.8, 4.2, 3.6),
		Vector3(-14.0, -1.0, 3.8), Vector3(-15.2, 5.2, 0.0), Vector3(-14.4, -2.0, 0.0),
	]:
		var cl := MeshInstance3D.new()
		var cls := SphereMesh.new()
		cls.radius = 1.10
		cls.height = 1.65
		cl.mesh = cls
		cl.position = cpos
		cl.material_override = mat_wcloud
		corr.add_child(cl)

	# Seasonal GPUParticles3D (Spring pink petals, Autumn swirling leaves, Winter snowfall)
	_fp_spring_particles = _make_seasonal_particles(Color(1.0, 0.74, 0.86, 0.92), Vector2(0.18, 0.12), Vector3(-4.2, -1.6, 0.6), 46)
	corr.add_child(_fp_spring_particles)
	_fp_autumn_particles = _make_seasonal_particles(Color(0.96, 0.48, 0.16, 0.94), Vector2(0.22, 0.14), Vector3(-5.6, -2.2, 0.8), 46)
	corr.add_child(_fp_autumn_particles)
	_fp_winter_particles = _make_seasonal_particles(Color(0.96, 0.99, 1.0, 0.92), Vector2(0.14, 0.14), Vector3(-2.6, -2.4, 0.3), 58)
	corr.add_child(_fp_winter_particles)


func _make_seasonal_particles(col: Color, quad_sz: Vector2, grav: Vector3, count: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = 1.65
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.0, 4.5, 5.5)
	pm.gravity = grav
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.6
	pm.direction = Vector3(-1.0, -0.4, 0.0)
	pm.spread = 35.0
	pm.angular_velocity_min = -4.0
	pm.angular_velocity_max = 4.0
	pm.color = col
	p.process_material = pm

	var q := QuadMesh.new()
	q.size = quad_sz
	var qm := _make_unshaded_mat(col)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = qm
	p.draw_pass_1 = q
	return p


func _build_fp_flappy_billboard(host: Node) -> void:
	# Weathered roadside billboard beside the first Freeplay obstacle (x = 18.0)
	_fp_billboard = Node3D.new()
	_fp_billboard.name = "ClassicFlight13Billboard"
	_fp_billboard.position = Vector3(16.2, -2.15, -2.35)
	_fp_billboard.rotation.y = -0.18
	_fp_billboard.visible = false
	host.add_child(_fp_billboard)

	var mat_steel := _make_toon_mat(Color(0.24, 0.28, 0.34), 0.30, 0.08)
	var mat_rust := _make_toon_mat(Color(0.50, 0.32, 0.22), 0.25, 0.08)
	var mat_frame := _make_toon_mat(Color(0.90, 0.86, 0.76), 0.35, 0.14)
	var mat_sky := _make_unshaded_mat(Color(0.48, 0.82, 0.90))
	var mat_ground := _make_unshaded_mat(Color(0.86, 0.82, 0.56))
	var mat_grass := _make_unshaded_mat(Color(0.45, 0.78, 0.26))
	var mat_pipe_dark := _make_unshaded_mat(Color(0.18, 0.44, 0.14))
	var mat_pipe_mid := _make_unshaded_mat(Color(0.38, 0.78, 0.22))
	var mat_pipe_hi := _make_unshaded_mat(Color(0.68, 0.94, 0.40))
	var mat_bird_y := _make_unshaded_mat(Color(0.98, 0.80, 0.18))
	var mat_bird_o := _make_unshaded_mat(Color(0.96, 0.42, 0.14))
	var mat_white := _make_unshaded_mat(Color(0.99, 0.99, 0.98))
	var mat_ink := _make_unshaded_mat(Color(0.10, 0.12, 0.16))

	# Twin weathered support legs + rear angled braces
	for sx in [-1.55, 1.55]:
		var post := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.24, 5.2, 0.24)
		post.mesh = pbox
		post.position = Vector3(sx, -1.6, -0.18)
		post.material_override = mat_steel
		_fp_billboard.add_child(post)

		var brace := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(0.14, 3.6, 0.14)
		brace.mesh = bbox
		brace.position = Vector3(sx, -1.9, -0.95)
		brace.rotation.x = 0.42
		brace.material_override = mat_rust
		_fp_billboard.add_child(brace)

	# Signboard backing frame + retro sky canvas + ground strip
	var frame := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(4.9, 3.1, 0.24)
	frame.mesh = fbox
	frame.position = Vector3(0.0, 1.55, 0.0)
	frame.material_override = mat_frame
	_fp_billboard.add_child(frame)

	var canvas := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(4.56, 2.76, 0.04)
	canvas.mesh = cbox
	canvas.position = Vector3(0.0, 1.55, 0.13)
	canvas.material_override = mat_sky
	_fp_billboard.add_child(canvas)

	var ground_bar := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(4.56, 0.36, 0.05)
	ground_bar.mesh = gbox
	ground_bar.position = Vector3(0.0, 0.35, 0.14)
	ground_bar.material_override = mat_ground
	_fp_billboard.add_child(ground_bar)

	var grass_bar := MeshInstance3D.new()
	var grbox := BoxMesh.new()
	grbox.size = Vector3(4.56, 0.12, 0.055)
	grass_bar.mesh = grbox
	grass_bar.position = Vector3(0.0, 0.56, 0.145)
	grass_bar.material_override = mat_grass
	_fp_billboard.add_child(grass_bar)

	# Retro Pixel-Art Green Pipe (right side of billboard)
	for part in [
		{"pos": Vector3(1.18, 0.96, 0.16), "sz": Vector3(0.86, 0.96, 0.05), "mat": mat_pipe_dark},
		{"pos": Vector3(1.18, 0.96, 0.17), "sz": Vector3(0.74, 0.94, 0.05), "mat": mat_pipe_mid},
		{"pos": Vector3(0.98, 0.96, 0.18), "sz": Vector3(0.18, 0.94, 0.05), "mat": mat_pipe_hi},
		{"pos": Vector3(1.18, 1.56, 0.165), "sz": Vector3(1.06, 0.36, 0.055), "mat": mat_pipe_dark},
		{"pos": Vector3(1.18, 1.56, 0.175), "sz": Vector3(0.94, 0.26, 0.055), "mat": mat_pipe_mid},
		{"pos": Vector3(0.92, 1.56, 0.185), "sz": Vector3(0.20, 0.26, 0.055), "mat": mat_pipe_hi},
	]:
		var pm := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = part["sz"]
		pm.mesh = pb
		pm.position = part["pos"]
		pm.material_override = part["mat"]
		_fp_billboard.add_child(pm)

	# Classic Yellow-Orange Pixel Bird Silhouette (hovering left of the green pipe)
	for px in [
		{"pos": Vector3(-0.78, 1.58, 0.165), "sz": Vector3(0.92, 0.66, 0.05), "mat": mat_ink},
		{"pos": Vector3(-0.78, 1.58, 0.175), "sz": Vector3(0.80, 0.54, 0.05), "mat": mat_bird_y},
		{"pos": Vector3(-0.98, 1.52, 0.185), "sz": Vector3(0.34, 0.24, 0.05), "mat": mat_white},
		{"pos": Vector3(-0.52, 1.70, 0.185), "sz": Vector3(0.24, 0.24, 0.05), "mat": mat_white},
		{"pos": Vector3(-0.46, 1.70, 0.195), "sz": Vector3(0.10, 0.12, 0.05), "mat": mat_ink},
		{"pos": Vector3(-0.30, 1.48, 0.185), "sz": Vector3(0.38, 0.20, 0.05), "mat": mat_bird_o},
	]:
		var bm := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = px["sz"]
		bm.mesh = bb
		bm.position = px["pos"]
		bm.material_override = px["mat"]
		_fp_billboard.add_child(bm)

	# Crisp Header Label: "CLASSIC FLIGHT '13"
	var lbl := Label3D.new()
	lbl.text = "CLASSIC FLIGHT '13"
	lbl.font_size = 54
	lbl.outline_size = 12
	lbl.outline_modulate = Color(0.10, 0.14, 0.22)
	lbl.modulate = Color(1.0, 0.96, 0.84)
	lbl.pixel_size = 0.0068
	lbl.position = Vector3(0.0, 2.48, 0.19)
	_fp_billboard.add_child(lbl)


func _make_toon_mat(albedo: Color, rim_amt: float, self_lit: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 1.0
	m.metallic = 0.0
	m.rim_enabled = true
	m.rim = rim_amt
	m.rim_tint = 0.2
	m.emission_enabled = true
	m.emission = albedo
	m.emission_energy_multiplier = self_lit
	return m


func _make_unshaded_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _smoothstep(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _ease_in_out_cubic(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5


static func _ease_in_out_quint(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 16.0 * c * c * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 5.0) * 0.5


func _aero_sway(t: float, amp: float = 0.08) -> Vector3:
	return Vector3(sin(t * 1.3) * amp * 0.6, cos(t * 1.7) * amp, sin(t * 0.9) * amp * 0.5)
