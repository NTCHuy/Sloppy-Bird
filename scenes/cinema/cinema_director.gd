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

enum Mode {
	TITLE_ORBIT,
	GAMEPLAY,
	PROLOGUE,
	STAGE_INTRO,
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
	if bird:
		bird.set_cinematic_mode(true)
		bird.apply_suit_state(GameState.SuitState.BARE)
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
		bird.set_vacuum_trail_mode(false)
		bird.set_trail_enabled(true)
	AudioDirector.set_reentry_intensity(0.0)


func enter_gameplay_lock() -> void:
	_begin_camera_transition(0.65)
	mode = Mode.GAMEPLAY
	_shake_intensity = 0.0
	_skippable = false
	_skip_hold = 0.0
	if bird:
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
	var target_pos := Vector3(
		bird.global_position.x + GAMEPLAY_CAM_OFFSET.x,
		clampf(bird.global_position.y * 0.18 + GAMEPLAY_CAM_OFFSET.y, -1.0, 1.5),
		GAMEPLAY_CAM_OFFSET.z
	)
	var target_look := Vector3(
		bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x,
		clampf(bird.global_position.y * 0.14 + GAMEPLAY_LOOK_OFFSET.y, -1.0, 1.4),
		0.0
	)
	if _transition_blend < 0.999:
		_apply_camera_pose(target_pos, target_look, GAMEPLAY_FOV)
	else:
		camera.global_position = camera.global_position.lerp(target_pos, clampf(delta * 9.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, GAMEPLAY_FOV, clampf(delta * 6.0, 0.0, 1.0))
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
	var k := _ease_in_out_cubic(t)
	bird.global_position += Vector3(3.8 * delta, sin(t * PI) * 0.35 * delta, 0.0)
	bird.rotation = Vector3(sin(t * TAU) * 0.08, 0.0, 0.04)
	var cam_offset := Vector3(lerpf(-5.6, -4.4, k), lerpf(1.6, 1.2, k), lerpf(8.8, 7.2, k))
	_apply_camera_pose(
		bird.global_position + cam_offset,
		bird.global_position + Vector3(14.0, -1.8, -16.0),
		lerpf(52.0, 48.0, k)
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
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	bird.global_position += Vector3(2.8 * delta, sin(t * PI) * 0.28 * delta, 0.0)
	bird.rotation = Vector3(sin(t * TAU) * 0.05, 0.0, 0.04)
	if t >= 0.20 and not _cues_fired.has("act4_tease"):
		_cues_fired["act4_tease"] = true
		act_title_card_requested.emit("ACT IV", "THE GOLDEN PLAQUE", "COMING SOON")
	var cam_offset := Vector3(lerpf(-5.4, -3.8, k), lerpf(1.2, 0.8, k), lerpf(8.6, 6.8, k))
	var look_target := bird.global_position + Vector3(14.0, 1.0, -10.0)
	_apply_camera_pose(bird.global_position + cam_offset, look_target, lerpf(52.0, 46.0, k))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_lunar_retro_descent() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	bird.global_position = Vector3(lerpf(-7.5, 0.0, k), lerpf(5.4, 1.0, pow(k, 0.85)), 0.0)
	bird.rotation.z = lerpf(0.34, 0.0, pow(k, 1.4))

	for i in range(4):
		var pulse_t := 0.14 + float(i) * 0.20
		var cue_key := "retro_%d" % i
		if t >= pulse_t and not _cues_fired.has(cue_key):
			_cues_fired[cue_key] = true
			bird.fire_retro_rcs_puff()
			AudioDirector.play_rcs_puff()
			_shake_intensity = maxf(_shake_intensity, 0.06)

	var hero_cam := bird.global_position + Vector3(-5.2, -1.0, 7.8)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	var blend := _ease_in_out_cubic(clampf((t - 0.52) / 0.48, 0.0, 1.0))
	var look_target := (bird.global_position + Vector3(3.2, 1.4, -6.0)).lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), blend
	)
	_apply_camera_pose(hero_cam.lerp(end_cam, blend), look_target, lerpf(54.0, GAMEPLAY_FOV, blend))

	if t >= 1.0:
		_finish_current_cutscene()


func _process_reentry() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _ease_in_out_cubic(t)
	var plunge_x := lerpf(-14.0, 0.0, k)
	var plunge_y := lerpf(6.6, 1.0, pow(k, 0.82))
	bird.global_position = Vector3(plunge_x, plunge_y, 0.0)
	bird.rotation.z = lerpf(-0.48, 0.0, pow(t, 1.6))

	var plasma_curve := sin(clampf(t / 0.86, 0.0, 1.0) * PI) * _reentry_peak
	bird.set_reentry_burn(plasma_curve)
	AudioDirector.set_reentry_intensity(clampf(plasma_curve * 0.82, 0.0, 1.0))
	_shake_intensity = clampf(plasma_curve * 0.16, 0.0, 0.24)

	var hero_cam := bird.global_position + Vector3(5.4, -1.2, 6.4)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	var blend := _ease_in_out_cubic(clampf((t - 0.55) / 0.45, 0.0, 1.0))
	var look_target := bird.global_position.lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), blend
	)
	_apply_camera_pose(hero_cam.lerp(end_cam, blend), look_target, lerpf(58.0, GAMEPLAY_FOV, blend))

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
		var cam_behind := bird.global_position + Vector3(-5.2, 1.4, 4.8)
		var cam_target := bird.global_position.lerp(_facility_pos + Vector3(1.2, 0.6, -0.5), 0.35 + 0.45 * k)
		_apply_camera_pose(cam_behind, cam_target, lerpf(GAMEPLAY_FOV, 52.0, k))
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
		elif t < 6.4:
			var sk := _ease_in_out_cubic((t - 4.3) / 2.1)
			bird.global_position = glass_pos.lerp(ledge_pos, sk)
			bird.rotation = Vector3.ZERO
			bird.set_cutscene_pose(lerpf(1.0, 0.15, sk), 0.0, lerpf(1.35, 0.45, sk))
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
		var ck := _ease_in_out_cubic((t - 3.5) / 4.0)
		_apply_camera_pose(
			cam_side.lerp(cam_ledge, ck),
			glass_pos.lerp(_facility_pos + Vector3(1.4, -0.3, -0.6), ck * 0.55),
			lerpf(46.0, 42.0, ck)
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

		# Camera pushes smoothly through the tinted glass into the warm lab hologram view
		var cam_ext := _facility_pos + Vector3(-2.6, -0.35, 3.8)
		var cam_lab := _facility_pos + Vector3(0.85, -0.15, 3.3)
		var push_k := _ease_in_out_cubic(clampf((t - 7.5) / 2.2, 0.0, 1.0))
		var holo_focus := _facility_pos + Vector3(2.8, -0.15, -0.6)
		_apply_camera_pose(
			cam_ext.lerp(cam_lab, push_k),
			(console_pos + Vector3(1.2, 0.2, 0.0)).lerp(holo_focus, push_k),
			lerpf(44.0, 48.0, push_k)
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

		# Position Lead Scientist beside workbench fitting the harness
		if _scientists.size() >= 1 and is_instance_valid(_scientists[0]):
			var lead := _scientists[0]
			lead.position = Vector3(3.75, -2.15, -2.95)
			lead.rotation.y = -2.2
			var arms: Array = lead.get_meta("arms", [])
			for a in arms:
				if is_instance_valid(a):
					a.rotation.z = lerpf(a.rotation.z, 1.15 + sin(t * 4.0) * 0.12, clampf(delta * 8.0, 0.0, 1.0))

		var orb_k := _ease_in_out_cubic((t - 12.5) / 4.5)
		var ang := lerpf(1.15, 0.25, orb_k)
		var dist := lerpf(2.8, 2.15, orb_k)
		_apply_camera_pose(
			perch_pos + Vector3(cos(ang) * dist, 0.42, sin(ang) * dist),
			perch_pos + Vector3(0.05, 0.16, 0.0),
			42.0
		)

	# --- BEAT 5 (17.0 - 20.5s): Visor Boot-Up & HUD Reveal ---
	else:
		bird.set_trail_enabled(false)
		bird.effective_scroll_speed = 0.0
		bird.global_position = perch_pos
		bird.rotation = Vector3.ZERO
		bird.apply_suit_state(GameState.SuitState.IASA_SUITED)

		var pov_k := _ease_in_out_cubic(clampf((t - 17.0) / 1.4, 0.0, 1.0))
		var start_cam := perch_pos + Vector3(cos(0.25) * 2.15, 0.42, sin(0.25) * 2.15)
		var behind_bird := perch_pos + Vector3(-1.35, 0.58, 0.45)
		_apply_camera_pose(
			start_cam.lerp(behind_bird, pov_k),
			(perch_pos + Vector3(0.2, 0.2, 0.0)).lerp(perch_pos + Vector3(7.0, 2.4, 2.5), pov_k),
			lerpf(42.0, 58.0, pov_k)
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
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
		bird.set_vacuum_trail_mode(false)
		bird.apply_suit_state(GameState.get_suit_state_for_planet(str(bird.planet.get("id", "earth"))))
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
	dish.material_override = _make_toon_mat(Color(0.78, 0.84, 0.92), 0.35, 0.10)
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
	bench_light.light_energy = 2.0
	bench_light.omni_range = 6.5
	bench_light.position = Vector3(4.6, 1.4, -3.4)
	_iasa_tower.add_child(bench_light)

	# 7. Two Expressive Flat-Vector Human Scientists (Zero Pure-White Blobs)
	_scientists.clear()
	_scientists.append(_make_flat_vector_scientist(
		Color(0.91, 0.72, 0.58), # Warm peach skin
		Color(0.14, 0.17, 0.24), # Dark hair
		Color(0.77, 0.83, 0.89), # Light-gray/blue lab coat
		Color(0.14, 0.44, 0.52), # Teal inner shirt
		true, false
	))
	_scientists.append(_make_flat_vector_scientist(
		Color(0.62, 0.41, 0.28), # Warm brown skin
		Color(0.12, 0.14, 0.20), # Dark hair
		Color(0.71, 0.78, 0.87), # Cool blue-gray lab coat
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
	var mat_coat := _make_toon_mat(coat_col, 0.28, 0.08)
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
