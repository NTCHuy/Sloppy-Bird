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

enum Mode {
	TITLE_ORBIT,
	GAMEPLAY,
	PROLOGUE,
	STAGE_INTRO,
	ORBITAL_ESCAPE,
	INTERPLANETARY_TRANSIT,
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

var _elapsed: float = 0.0
var _duration: float = 1.0
var _kind_name: String = ""
var _skippable: bool = false
var _skip_hold: float = 0.0
var _is_holding_skip: bool = false
var _shake_intensity: float = 0.0
var _intro_anchor_x: float = 0.0
var _facility_pos: Vector3 = Vector3.ZERO
var _iasa_refs: Dictionary = {}
var _slam_start_pos: Vector3 = Vector3.ZERO
var _cues_fired: Dictionary = {}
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
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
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
	_shake_intensity = maxf(_shake_intensity, amount)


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
		bird.set_reentry_burn(0.0)

	if is_act1:
		# Wordless Act I coastal sweep: zero telemetry or caption text!
		cutscene_started.emit(_kind_name, "", "", false)
	else:
		var g := float(planet.get("gravity_m_s2", 9.81))
		var p := float(planet.get("pressure_atm", 1.0))
		var w := GameState.get_bird_weight_kg(g)
		cutscene_started.emit(
			_kind_name,
			str(planet.get("entry_caption", "")),
			"CH.%d %s · %.2f m/s² · %.1f kg · %.3g atm" % [
				int(planet.get("chapter", 1)),
				str(planet.get("name", "")).to_upper(),
				g, w, p,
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
			bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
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
	mode = Mode.INTERPLANETARY_TRANSIT
	_kind_name = "interplanetary_transit"
	_elapsed = 0.0
	_duration = 3.6
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(-6.0, 2.8, 0.0)
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
	var g := float(next_planet.get("gravity_m_s2", 9.81))
	var p := float(next_planet.get("pressure_atm", 1.0))
	var w := GameState.get_bird_weight_kg(g)
	AudioDirector.play_chime(3, 392.0)
	cutscene_started.emit(
		_kind_name,
		str(next_planet.get("entry_caption", "")),
		"APPROACHING %s · %.2f m/s² · WEIGHT %.1f kg · %.3g atm" % [
			str(next_planet.get("name", "")).to_upper(), g, w, p,
		],
		true
	)


func play_reentry_burn(planet: Dictionary) -> void:
	mode = Mode.REENTRY_BURN
	_kind_name = "reentry_burn"
	_elapsed = 0.0
	_duration = 4.2
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(-12.0, 6.2, 0.0)
		bird.set_orbital_boost(false)
		bird.set_reentry_burn(0.35)
	var g := float(planet.get("gravity_m_s2", 9.81))
	var p := float(planet.get("pressure_atm", 1.0))
	cutscene_started.emit(
		_kind_name,
		str(planet.get("entry_caption", "Plunging through incandescent upper air...")),
		"ATMOSPHERIC RE-ENTRY · %s · %.2f m/s² · %.3g atm" % [
			str(planet.get("name", "")).to_upper(), g, p,
		],
		true
	)


func play_boss_intro(boss_name: String, boss_pos: Vector3) -> void:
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


func play_iasa_window_slam(facility_pos: Vector3, refs: Dictionary) -> void:
	_begin_camera_transition(0.85)
	mode = Mode.IASA_WINDOW_SLAM
	_kind_name = "iasa_window_slam"
	_elapsed = 0.0
	_duration = 11.5
	_skippable = true
	_skip_hold = 0.0
	_facility_pos = facility_pos
	_iasa_refs = refs
	_cues_fired.clear()
	if bird:
		bird.set_cinematic_mode(true)
		bird.clear_cutscene_pose()
		_slam_start_pos = bird.global_position
		_slam_start_pos.z = 0.0
	cutscene_started.emit(_kind_name, "", "", true)


func play_iasa_suiting_up(facility_pos: Vector3, refs: Dictionary) -> void:
	_begin_camera_transition(0.95)
	AudioDirector.set_rain_intensity(0.0)
	AudioDirector.set_wind_override(0.18)
	mode = Mode.IASA_SUITING_UP
	_kind_name = "iasa_suiting_up"
	_elapsed = 0.0
	_duration = 7.4
	_skippable = true
	_skip_hold = 0.0
	_facility_pos = facility_pos
	_iasa_refs = refs
	_cues_fired.clear()
	if bird:
		bird.set_cinematic_mode(true)
		bird.clear_cutscene_pose()
		bird.set_iasa_piece_visibility(false, false, false)
		var perch_local: Vector3 = refs.get("perch_local", Vector3(4.2, -0.78, -3.8))
		bird.global_position = facility_pos + perch_local
		bird.rotation = Vector3.ZERO
	cutscene_started.emit(_kind_name, "", "", true)


func _process(delta: float) -> void:
	if camera == null or bird == null:
		return

	_elapsed += delta
	_shake_intensity = maxf(_shake_intensity - delta * 2.4, 0.0)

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
		Mode.ORBITAL_ESCAPE:
			_process_orbital_escape(delta)
		Mode.INTERPLANETARY_TRANSIT:
			_process_transit(delta)
		Mode.REENTRY_BURN:
			_process_reentry()
		Mode.BOSS_INTRO:
			_process_boss_intro()
		Mode.BOSS_DEFEAT:
			_process_boss_defeat()
		Mode.IASA_WINDOW_SLAM:
			_process_iasa_window_slam(delta)
		Mode.IASA_SUITING_UP:
			_process_iasa_suiting_up()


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
	camera.global_position = bird.global_position + Vector3(-4.2, 1.8, 7.6)
	camera.fov = 50.0
	camera.look_at(bird.global_position + Vector3(6.0, -1.4, -5.0), Vector3.UP)
	if t >= 1.0:
		_finish_current_cutscene()


func _process_reentry() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _smoothstep(t)
	var plunge_x := lerpf(-14.0, 0.0, k)
	var plunge_y := lerpf(6.5, 0.8, pow(k, 0.82))
	bird.global_position = Vector3(plunge_x, plunge_y, 0.0)
	bird.rotation.z = lerpf(-0.48, 0.0, pow(t, 1.6))

	var plasma_curve := sin(clampf(t / 0.86, 0.0, 1.0) * PI) * 1.25
	bird.set_reentry_burn(plasma_curve)
	AudioDirector.set_reentry_intensity(clampf(plasma_curve * 0.85, 0.0, 1.0))
	_shake_intensity = clampf(plasma_curve * 0.16, 0.0, 0.22)

	var hero_cam := bird.global_position + Vector3(5.4, -1.2, 6.4)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	var blend := _smoothstep(clampf((t - 0.55) / 0.45, 0.0, 1.0))
	camera.global_position = hero_cam.lerp(end_cam, blend)
	camera.fov = lerpf(58.0, GAMEPLAY_FOV, blend)
	var look_target := bird.global_position.lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), blend
	)
	_apply_look_with_shake(look_target)

	if t >= 1.0:
		bird.set_reentry_burn(0.0)
		AudioDirector.set_reentry_intensity(0.0)
		_finish_current_cutscene()


func _process_boss_intro() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var hero_pos := boss_focus_pos + Vector3(-5.5, 2.6, 11.5)
	var end_pos := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	if t < 0.62:
		var a := _smoothstep(t / 0.62)
		camera.global_position = end_pos.lerp(hero_pos, a)
		camera.fov = lerpf(GAMEPLAY_FOV, 54.0, a)
		_apply_look_with_shake(bird.global_position.lerp(boss_focus_pos, a))
	else:
		var b := _smoothstep((t - 0.62) / 0.38)
		camera.global_position = hero_pos.lerp(end_pos, b)
		camera.fov = lerpf(54.0, GAMEPLAY_FOV, b)
		var play_look := Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0)
		_apply_look_with_shake(boss_focus_pos.lerp(play_look, b))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_boss_defeat() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _smoothstep(t)
	var sweep_pos := boss_focus_pos + Vector3(-4.0 - k * 4.0, 2.2 + k * 2.0, 12.5 + k * 3.0)
	camera.global_position = camera.global_position.lerp(sweep_pos, 0.08)
	camera.fov = lerpf(camera.fov, 54.0, 0.06)
	camera.look_at(boss_focus_pos, Vector3.UP)
	if t >= 1.0:
		_finish_current_cutscene()


func _apply_look_with_shake(target: Vector3) -> void:
	var jitter := Vector3.ZERO
	if _shake_intensity > 0.001:
		jitter = Vector3(
			_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(-1.0, 1.0),
			0.0
		) * _shake_intensity
	camera.look_at(target + jitter, Vector3.UP)


func _process_iasa_window_slam(delta: float) -> void:
	var t := _elapsed
	var glass_pos := _facility_pos + Vector3(-0.35, 1.35, 0.0)
	var ledge_pos := _facility_pos + Vector3(-0.85, -1.52, 0.0)
	var console_pos := _facility_pos + Vector3(-0.92, -1.25, 0.0)

	# Animate holographic wind-tunnel rings & entry probe continuously
	var holo_rings: Array = _iasa_refs.get("holo_rings", [])
	for i in range(holo_rings.size()):
		var hr: MeshInstance3D = holo_rings[i]
		if is_instance_valid(hr):
			var lx := fmod(-1.5 + float(i) * 1.0 + t * 2.4, 4.0) - 2.0
			hr.position.x = lx
			hr.rotation.x += delta * 1.8

	var stall_factor := 1.0
	if t >= 8.6:
		stall_factor = 0.0
	elif t >= 7.2:
		stall_factor = 0.30
	elif t >= 5.8:
		stall_factor = 0.65

	var probe := _iasa_refs.get("holo_probe") as Node3D
	if is_instance_valid(probe):
		probe.rotation.z = lerpf(probe.rotation.z, sin(t * 9.0) * 0.65 * stall_factor, clampf(delta * 10.0, 0.0, 1.0))
		probe.rotation.x = lerpf(probe.rotation.x, cos(t * 7.2) * 0.42 * stall_factor, clampf(delta * 10.0, 0.0, 1.0))

	var engs: Array = _iasa_refs.get("engineers", [])

	if t < 1.85:
		# 0.0 - 1.85s: Gust whips Sloppy Bird toward the panoramic glass wall
		var k := pow(_ease_in_out_cubic(t / 1.85), 1.25)
		bird.global_position = _slam_start_pos.lerp(glass_pos, k)
		bird.rotation = Vector3(sin(t * 14.0) * 0.28, 0.0, lerpf(0.15, -0.35, k))
		var cam_start := _slam_start_pos + GAMEPLAY_CAM_OFFSET
		var cam_3d := _facility_pos + Vector3(-5.8, 1.8, 8.6)
		var ck0 := _ease_in_out_cubic(t / 1.85)
		_apply_camera_pose(
			cam_start.lerp(cam_3d, ck0),
			bird.global_position.lerp(_facility_pos + Vector3(1.2, 0.2, -0.4), 0.5),
			lerpf(GAMEPLAY_FOV, 50.0, ck0)
		)
	elif t < 4.5:
		# 1.85 - 4.5s: Comedic THUD against the glass, then slow slide down to the observation ledge
		if not _cues_fired.has("thud"):
			_cues_fired["thud"] = true
			AudioDirector.play_window_thud()
			trigger_shake(0.28)
		if t > 2.35 and not _cues_fired.has("slide"):
			_cues_fired["slide"] = true
			AudioDirector.play_glass_slide()

		if t < 2.25:
			bird.global_position = glass_pos
			bird.rotation = Vector3.ZERO
			bird.set_cutscene_pose(1.0, 0.0, 1.35)
		elif t < 3.9:
			var sk := _smoothstep((t - 2.25) / 1.65)
			bird.global_position = glass_pos.lerp(ledge_pos, sk)
			bird.set_cutscene_pose(lerpf(1.0, 0.25, sk), 0.0, lerpf(1.35, 0.55, sk))
		else:
			var pop_k := _smoothstep((t - 3.9) / 0.6)
			bird.global_position = ledge_pos.lerp(console_pos, pop_k) + Vector3(0.0, sin(pop_k * PI) * 0.45, 0.0)
			bird.set_cutscene_pose(0.0, 0.0, -1.0)

		# Startled engineers hop back inside the lab
		for i in range(engs.size()):
			var e: Node3D = engs[i]
			if is_instance_valid(e):
				var hop := sin(clampf((t - 1.85) / 0.55, 0.0, 1.0) * PI) * 0.35
				e.position.y = -2.15 + hop

		var cam_3d := _facility_pos + Vector3(-5.8, 1.8, 8.6)
		var cam_close := _facility_pos + Vector3(-3.2, -0.2, 5.4)
		var ck := _ease_in_out_cubic((t - 1.85) / 2.65)
		_apply_camera_pose(
			cam_3d.lerp(cam_close, ck),
			bird.global_position.lerp(_facility_pos + Vector3(1.6, 0.0, -0.4), ck * 0.65),
			lerpf(50.0, 44.0, ck)
		)
	else:
		# 4.5 - 11.5s: Over-the-shoulder look past console into holographic wind tunnel; 3 pitch pecks!
		var peck := 0.0
		var peck_times := [5.8, 7.2, 8.6]
		var keys: Array = _iasa_refs.get("console_keys", [])
		for i in range(peck_times.size()):
			var pt: float = peck_times[i]
			if t >= pt and t < pt + 0.38:
				peck = sin(((t - pt) / 0.38) * PI)
			if t >= pt + 0.14 and not _cues_fired.has("peck_%d" % i):
				_cues_fired["peck_%d" % i] = true
				AudioDirector.play_console_peck(i)
				if i < keys.size() and is_instance_valid(keys[i]):
					var km := keys[i].material_override as StandardMaterial3D
					if km:
						km.albedo_color = Color(0.35, 0.96, 1.0)

		if t >= 9.0 and not _cues_fired.has("holo_ok"):
			_cues_fired["holo_ok"] = true
			AudioDirector.play_hologram_stabilized()
			var status_ring := _iasa_refs.get("holo_status_ring") as MeshInstance3D
			if is_instance_valid(status_ring) and status_ring.material_override is StandardMaterial3D:
				(status_ring.material_override as StandardMaterial3D).albedo_color = Color(0.28, 0.96, 0.72, 0.92)

		if t >= 9.0:
			# Engineers raise arms in awe!
			for e in engs:
				if is_instance_valid(e):
					var arms: Array = e.get_meta("arms", [])
					for a in arms:
						if is_instance_valid(a):
							a.rotation.z = lerpf(a.rotation.z, 2.65, clampf(delta * 6.0, 0.0, 1.0))

		bird.global_position = console_pos
		bird.set_cutscene_pose(0.0, peck, 0.0)

		var cam_close := _facility_pos + Vector3(-3.2, -0.2, 5.4)
		var cam_ots := _facility_pos + Vector3(-2.6, -0.35, 3.2)
		var ok := _ease_in_out_cubic(clampf((t - 4.5) / 1.4, 0.0, 1.0))
		var holo_target := _facility_pos + Vector3(2.8, 0.25, -0.4)
		_apply_camera_pose(
			cam_close.lerp(cam_ots, ok),
			(bird.global_position + Vector3(0.6, 0.1, 0.0)).lerp(holo_target, ok),
			lerpf(44.0, 48.0, ok)
		)

	if t >= _duration:
		_finish_current_cutscene()


func _process_iasa_suiting_up() -> void:
	var t := _elapsed
	var perch_local: Vector3 = _iasa_refs.get("perch_local", Vector3(4.2, -0.78, -3.8))
	var perch_pos := _facility_pos + perch_local
	bird.global_position = perch_pos

	# Sequential diegetic assembly
	var has_poncho := t >= 1.0
	var has_pack := t >= 2.2
	var has_visor := t >= 3.4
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

	if t < 4.3:
		# Smooth hero orbit around Sloppy Bird on the warm assembly perch
		var k_orb := _ease_in_out_cubic(t / 4.3)
		var ang := lerpf(0.9, -0.35, k_orb)
		var dist := lerpf(3.4, 2.3, k_orb)
		_apply_camera_pose(
			perch_pos + Vector3(cos(ang) * dist, 0.45, sin(ang) * dist),
			perch_pos + Vector3(0.15, 0.18, 0.0),
			44.0
		)
	else:
		# First-person POV transition behind the curved flight visor + Living Physics HUD Boot-Up!
		var pov_k := _ease_in_out_cubic((t - 4.3) / 1.1)
		var orbit_end := perch_pos + Vector3(cos(-0.35) * 2.3, 0.45, sin(-0.35) * 2.3)
		var visor_pov := perch_pos + Vector3(0.45, 0.28, 0.0)
		_apply_camera_pose(
			orbit_end.lerp(visor_pov, pov_k),
			perch_pos + Vector3(8.0, 1.2, 0.0),
			lerpf(44.0, 62.0, pov_k)
		)

		if t >= 4.9 and not _cues_fired.has("visor_boot"):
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
		if finished_kind == "iasa_suiting_up":
			bird.apply_suit_state(GameState.SuitState.IASA_SUITED)
			if not _cues_fired.has("visor_boot"):
				_cues_fired["visor_boot"] = true
				AudioDirector.play_visor_boot_chime()
				visor_hud_boot_triggered.emit()
	AudioDirector.set_reentry_intensity(0.0)
	cutscene_finished.emit(finished_kind)


static func _smoothstep(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _ease_in_out_cubic(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5
