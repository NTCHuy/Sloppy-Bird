class_name CinemaDirector
extends Node
## Controls the seamless 2D-to-3D Match-Cut Camera3D inside the single unified 3D world.
## Handles Prologue, Stage Intro, Orbital Escape, Interplanetary Transit,
## Hypersonic Atmospheric Re-Entry Burn, Boss 3-second sweeps, and Hold-to-Skip.

signal cutscene_started(kind: String, caption: String, subtitle: String, skippable: bool)
signal cutscene_caption_updated(caption: String, subtitle: String)
signal skip_progress_changed(progress: float)
signal cutscene_finished(kind: String)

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
var _rng := RandomNumberGenerator.new()

# Gameplay framing constants (crisp side-scrolling Z=0 readability in 16:9 landscape)
const GAMEPLAY_CAM_OFFSET := Vector3(4.6, 0.35, 16.2)
const GAMEPLAY_LOOK_OFFSET := Vector3(4.6, 0.25, 0.0)
const GAMEPLAY_FOV := 46.0


func _ready() -> void:
	_rng.randomize()


func setup(cam: Camera3D, bird_ref: SloppyBird) -> void:
	camera = cam
	bird = bird_ref


func set_title_orbit() -> void:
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
	mode = Mode.GAMEPLAY
	_shake_intensity = 0.0
	_skippable = false
	_skip_hold = 0.0
	if bird:
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
		bird.set_cinematic_mode(false)
	AudioDirector.set_reentry_intensity(0.0)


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
		str(planet.get("entry_caption", "No air to hold a wing.")),
		"PROLOGUE · MOON · 1.62 m/s² · 0.0 atm",
		true
	)


func play_stage_intro(planet: Dictionary) -> void:
	mode = Mode.STAGE_INTRO
	_kind_name = "stage_intro"
	_elapsed = 0.0
	_duration = 2.6
	_skippable = true
	_skip_hold = 0.0
	if bird:
		_intro_anchor_x = bird.global_position.x
		bird.set_cinematic_mode(true)
		bird.global_position = Vector3(_intro_anchor_x, 0.6, 0.0)
		bird.set_reentry_burn(0.0)
	var g := float(planet.get("gravity_m_s2", 9.81))
	var p := float(planet.get("pressure_atm", 1.0))
	var w := GameState.get_bird_weight_kg(g)
	cutscene_started.emit(
		_kind_name,
		str(planet.get("entry_caption", "")),
		"CH.%d %s · %.2f m/s² · %.1f kg · %s atm" % [
			int(planet.get("chapter", 1)),
			str(planet.get("name", "")).to_upper(),
			g, w, _fmt_atm(p),
		],
		true
	)


func play_orbital_escape(planet: Dictionary) -> void:
	mode = Mode.ORBITAL_ESCAPE
	_kind_name = "orbital_escape"
	_elapsed = 0.0
	_duration = 3.4
	_skippable = true
	_skip_hold = 0.0
	if bird:
		bird.set_cinematic_mode(true)
		bird.set_orbital_boost(true)
		bird.set_reentry_burn(0.0)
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
		"APPROACHING %s · %.2f m/s² · WEIGHT %.1f kg · %s atm" % [
			str(next_planet.get("name", "")).to_upper(), g, w, _fmt_atm(p),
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
		"ATMOSPHERIC RE-ENTRY · %s · %.2f m/s² · %s atm" % [
			str(planet.get("name", "")).to_upper(), g, _fmt_atm(p),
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


func _process(delta: float) -> void:
	if camera == null or bird == null:
		return

	_elapsed += delta
	_shake_intensity = maxf(_shake_intensity - delta * 2.4, 0.0)

	# Handle Hold-to-Skip cleanly during skippable cutscenes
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
			_process_prologue(delta)
		Mode.STAGE_INTRO:
			_process_stage_intro()
		Mode.ORBITAL_ESCAPE:
			_process_orbital_escape(delta)
		Mode.INTERPLANETARY_TRANSIT:
			_process_transit(delta)
		Mode.REENTRY_BURN:
			_process_reentry(delta)
		Mode.BOSS_INTRO:
			_process_boss_intro()
		Mode.BOSS_DEFEAT:
			_process_boss_defeat()


func _process_title_orbit() -> void:
	var a := _elapsed * 0.16
	bird.global_position = Vector3(sin(a * 0.7) * 1.4, 1.1 + sin(_elapsed * 1.2) * 0.35, 0.0)
	bird.rotation = Vector3(0.0, 0.0, cos(_elapsed * 1.2) * 0.08)
	var cam_pos := Vector3(5.2 + cos(a) * 3.5, 2.4 + sin(a * 0.6) * 1.2, 12.2 + sin(a) * 2.4)
	camera.global_position = cam_pos
	camera.look_at(Vector3(1.5, -1.8, -6.0), Vector3.UP)
	camera.fov = 52.0


func _process_gameplay_camera(delta: float) -> void:
	var target_pos := Vector3(
		bird.global_position.x + GAMEPLAY_CAM_OFFSET.x,
		clampf(bird.global_position.y * 0.18 + GAMEPLAY_CAM_OFFSET.y, -1.1, 1.5),
		GAMEPLAY_CAM_OFFSET.z
	)
	var target_look := Vector3(
		bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x,
		clampf(bird.global_position.y * 0.14 + GAMEPLAY_LOOK_OFFSET.y, -1.1, 1.4),
		0.0
	)
	camera.global_position = camera.global_position.lerp(target_pos, clampf(delta * 9.0, 0.0, 1.0))
	camera.fov = lerpf(camera.fov, GAMEPLAY_FOV, clampf(delta * 6.0, 0.0, 1.0))
	_apply_look_with_shake(target_look)


func _process_prologue(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_t := _smoothstep(t)

	# Sweep from deep space overlooking Earth-Moon system down to lunar launchpad & match-cut to 2D plane!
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
		# Ignite cold-gas RCS lift-off and match-cut smoothly into Z=0 side-scrolling framing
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

	if ease_t >= 1.0:
		_finish_current_cutscene()


func _process_stage_intro() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _smoothstep(t)
	bird.global_position = Vector3(lerpf(_intro_anchor_x - 2.5, _intro_anchor_x, k), 0.8 + sin(t * PI) * 0.4, 0.0)
	var start_cam := Vector3(_intro_anchor_x - 5.5, 3.6, 11.2)
	var end_cam := Vector3(bird.global_position.x + GAMEPLAY_CAM_OFFSET.x, GAMEPLAY_CAM_OFFSET.y, GAMEPLAY_CAM_OFFSET.z)
	camera.global_position = start_cam.lerp(end_cam, k)
	camera.fov = lerpf(56.0, GAMEPLAY_FOV, k)
	var look_t := (bird.global_position + Vector3(0.8, -1.2, 0.0)).lerp(
		Vector3(bird.global_position.x + GAMEPLAY_LOOK_OFFSET.x, GAMEPLAY_LOOK_OFFSET.y, 0.0), k
	)
	camera.look_at(look_t, Vector3.UP)
	if t >= 1.0:
		_finish_current_cutscene()


func _process_orbital_escape(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _smoothstep(t)
	bird.global_position += Vector3(11.5 * delta, (4.2 + k * 7.5) * delta, 0.0)
	bird.rotation.z = lerpf(bird.rotation.z, 0.58, delta * 3.0)
	var cam_offset := Vector3(lerpf(-5.5, -9.0, k), lerpf(-1.2, -3.5, k), lerpf(9.5, 16.0, k))
	camera.global_position = bird.global_position + cam_offset
	camera.fov = lerpf(48.0, 62.0, k)
	_shake_intensity = 0.08 * (1.0 - t * 0.5)
	_apply_look_with_shake(bird.global_position + Vector3(3.0, 0.6, -2.5))
	if t >= 1.0:
		_finish_current_cutscene()


func _process_transit(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	bird.global_position += Vector3(5.2 * delta, sin(t * TAU) * 0.35 * delta, 0.0)
	bird.rotation.z = 0.05
	var cam_pos := bird.global_position + Vector3(-4.2, 1.8, 7.6)
	camera.global_position = cam_pos
	camera.fov = 50.0
	camera.look_at(bird.global_position + Vector3(6.0, -1.4, -5.0), Vector3.UP)
	if t >= 1.0:
		_finish_current_cutscene()


func _process_reentry(delta: float) -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var k := _smoothstep(t)
	# Hypersonic plunge from upper atmosphere into playable flight lane
	var plunge_x := lerpf(-14.0, 0.0, k)
	var plunge_y := lerpf(6.5, 0.8, pow(k, 0.82))
	bird.global_position = Vector3(plunge_x, plunge_y, 0.0)
	bird.rotation.z = lerpf(-0.48, 0.0, pow(t, 1.6))

	# Plasma intensity peaks mid-entry then cools cleanly to 0 before gameplay handoff
	var plasma_curve := sin(clampf(t / 0.86, 0.0, 1.0) * PI) * 1.25
	bird.set_reentry_burn(plasma_curve)
	AudioDirector.set_reentry_intensity(clampf(plasma_curve * 0.85, 0.0, 1.0))
	_shake_intensity = clampf(plasma_curve * 0.16, 0.0, 0.22)

	# Sweeping hero 3/4 bow-shock angle -> match-cut smoothly into Z=0 side-scrolling camera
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
	var k := _smoothstep(t)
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


func _finish_current_cutscene() -> void:
	var finished_kind := _kind_name
	_skippable = false
	_is_holding_skip = false
	_skip_hold = 0.0
	skip_progress_changed.emit(0.0)
	if bird:
		bird.set_reentry_burn(0.0)
		bird.set_orbital_boost(false)
	AudioDirector.set_reentry_intensity(0.0)
	cutscene_finished.emit(finished_kind)


static func _smoothstep(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _fmt_atm(p: float) -> String:
	if p < 0.0005:
		return "0"
	return "%.3f" % p if p < 0.1 else "%.1f" % p
