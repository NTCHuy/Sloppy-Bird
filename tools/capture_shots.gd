extends SceneTree
## Native Godot 4 Screenshot Verification Harness for Sloppy Bird.
## Usage:
##   godot --path . --windowed --resolution 1280x720 -s tools/capture_shots.gd -- --preset=prologue --out_dir=/tmp/sloppy_shots

var _preset: String = "all"
var _out_dir: String = "/tmp/sloppy_shots"
var _main: Node
var _stage: Node
var _hud: CanvasLayer
var _title: CanvasLayer
var _gs: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preset="):
			_preset = arg.substr("--preset=".length()).to_lower()
		elif arg.begins_with("--out_dir="):
			_out_dir = arg.substr("--out_dir=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _run() -> void:
	_gs = root.get_node("GameState")
	_gs.set_audio_muted(true)
	_gs.pipelines_prewarmed = true

	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await process_frame

	var packed: PackedScene = ResourceLoader.load("res://scenes/main.tscn")
	_main = packed.instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame

	_stage = _main.stage
	_hud = _main.hud
	_title = _main.title_screen

	match _preset:
		"prologue":
			await _cap_prologue()
		"freeplay":
			await _cap_freeplay()
		"iasa":
			await _cap_iasa()
		"act2":
			await _cap_act2()
		"act3":
			await _cap_act3()
		"act4":
			await _cap_act4()
		"act5":
			await _cap_act5()
		"about":
			await _cap_about()
		"promo":
			await _cap_promo()
		_:
			await _cap_prologue()
			await _cap_freeplay()
			await _cap_iasa()
			await _cap_act2()
			await _cap_act3()

	print("CAPTURE_COMPLETE preset=%s out_dir=%s" % [_preset, _out_dir])
	quit(0)


func _prepare_stage_view(is_act_one: bool, is_freeplay: bool, hud_vis: bool) -> void:
	_title.visible = false
	_hud.hide_defeat()
	_hud.hide_freeplay_summary()
	_hud.hide_act_one_complete()
	_hud.hide_act_two_unlocked()
	_hud.hide_act_two_complete()
	_hud.hide_act_three_complete()
	_hud.hide_cinema_overlay()
	_hud.set_hud_mode(is_act_one, is_freeplay)
	_hud.set_gameplay_pausable(hud_vis)
	_hud.set_hud_visible(hud_vis)


func _capture_settled(filename: String, settle_frames: int = 30, pin_cinema_time: float = -1.0) -> void:
	for _i in range(settle_frames):
		if pin_cinema_time >= 0.0 and _stage and _stage.cinema:
			_stage.cinema._elapsed = pin_cinema_time
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null:
		push_error("Failed to grab viewport image for " + filename)
		return
	var out_path := _out_dir.path_join(filename)
	var err := img.save_png(out_path)
	if err != OK:
		push_error("Failed to save %s (err=%d)" % [out_path, err])
	else:
		print("SAVED_SHOT: %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _cap_prologue() -> void:
	_gs.start_story_from_beginning()
	_prepare_stage_view(true, false, false)
	_stage.launch_planet("earth", _gs.LaunchMode.STORY_PROLOGUE)

	# 1. Egg hatching / baby chick in sunlit cliff nest
	await _capture_settled("prologue_01_hatch.png", 32, 1.25)
	# 2. 3D city canyon flight with glass sky-bridges & rooftop turbines
	await _capture_settled("prologue_02_city.png", 32, 7.40)
	# 3. Four-seasons / multi-biome montage (warm autumn mesas + swirling leaves)
	await _capture_settled("prologue_03_seasons.png", 32, 13.60)
	# 4. Flappy Bird '13 roadside billboard right before 3D-to-2D handoff
	await _capture_settled("prologue_04_billboard.png", 32, 16.95)


func _cap_freeplay() -> void:
	_gs.start_earth_freeplay()
	_prepare_stage_view(false, true, true)
	_hud.set_high_score(_gs.get_high_score("freeplay_earth"))
	_stage.launch_earth_freeplay()

	# 1. Immediate 2D Freeplay launch (3 hearts below EARTH FREEPLAY · HI, bare mode)
	for i in range(28):
		if i % 10 == 0:
			_stage.bird.trigger_flap_or_rcs_up()
		_stage.bird.global_position.y = clampf(_stage.bird.global_position.y, 0.2, 2.2)
		await process_frame
	await _capture_settled("freeplay_01_launch.png", 4)

	# 2. Advance across >100 world units (full parallax tile boundary) with zero seam/drift
	for i in range(85):
		if i % 9 == 0:
			_stage.bird.trigger_flap_or_rcs_up()
		_stage.bird.global_position.y = clampf(_stage.bird.global_position.y, 0.2, 2.2)
		# Keep bird invincible during scripted scroll test
		_stage.bird.invuln_timer = 1.0
		await process_frame
	_stage.bird.invuln_timer = 0.0
	await _capture_settled("freeplay_02_scrolled.png", 6)


func _cap_iasa() -> void:
	_gs.select_chapter_launch("earth_gale", _gs.LaunchMode.CINEMA_IASA_SEQUENCE)
	_prepare_stage_view(true, false, false)
	_stage.launch_planet("earth_gale", _gs.LaunchMode.CINEMA_IASA_SEQUENCE)

	# 1. Storm gust hurling the bare bird toward the illuminated IASA tower
	await _capture_settled("iasa_1_approach.png", 30, 1.90)
	# 2. Side close-up of bird squished against the tinted panoramic glass wall
	await _capture_settled("iasa_2_slam.png", 30, 3.90)
	# 3. Interior lab view: 2 engineers, 3D trajectory hologram & bird on exterior control pad
	await _capture_settled("iasa_3_hologram.png", 30, 11.20)
	# 4. Workbench assembly beat: fitting gold-foil poncho, micro-thruster pack & tinted visor
	await _capture_settled("iasa_4_suitup.png", 30, 16.10)
	# 5. Visor boot-up beat: step past t=17.6 so HUD boots & sky shifts to starry night
	_stage.cinema._elapsed = 17.55
	for _i in range(6):
		await process_frame
	await _capture_settled("iasa_5_visor_boot.png", 55, 19.20)


func _cap_act2() -> void:
	_gs.unlock_act_two()
	_gs.select_chapter_launch("mars", _gs.LaunchMode.PLAY_CHAPTER)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("mars", _gs.LaunchMode.PLAY_CHAPTER)
	_stage.cinema.enter_gameplay_lock(true)
	_stage.is_running_stage = true
	await _capture_settled("act2_01_mars_hud.png", 32)


func _cap_act3() -> void:
	_gs.debug_unlock_all = true
	_gs.select_chapter_launch("jupiter", _gs.LaunchMode.CINEMA_REENTRY)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("jupiter", _gs.LaunchMode.CINEMA_REENTRY)
	_stage.cinema.enter_gameplay_lock(true)
	_stage.is_running_stage = true
	await _capture_settled("act3_01_jupiter.png", 32)

	_gs.select_chapter_launch("saturn", _gs.LaunchMode.PLAY_CHAPTER)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("saturn", _gs.LaunchMode.PLAY_CHAPTER)
	_stage.cinema.enter_gameplay_lock(true)
	_stage.is_running_stage = true
	await _capture_settled("act3_02_saturn.png", 32)


func _hide_debug_overlay_for_promo() -> void:
	for ch in _main.get_children():
		if ch is CanvasLayer and ch != _hud and ch != _title and ch != _main.settings_modal and ch != _main.loading_screen:
			ch.visible = false


func _cap_promo() -> void:
	var sm := root.get_node("SettingsManager")
	sm.apply_preset(2) # High graphics preset (glow, 1.0 render scale, full particles)
	_hide_debug_overlay_for_promo()

	# 1. Hero Shot: Dramatic 3D three-quarter tracking angle in falling winter snow before 2D handoff
	_gs.start_story_from_beginning()
	_prepare_stage_view(true, false, false)
	_stage.launch_planet("earth", _gs.LaunchMode.STORY_PROLOGUE)
	_hud.hide_cinema_overlay()
	_hud.set_gameplay_pausable(false)
	_stage.cinema._elapsed = 16.40
	for _i in range(44):
		_stage.cinema._elapsed = 16.40
		if _stage.cinema._fp_winter_particles:
			_stage.cinema._fp_winter_particles.emitting = true
			_stage.cinema._fp_winter_particles.global_position = _stage.bird.global_position + Vector3(6.0, 4.5, 0.0)
		await process_frame
	await _capture_settled("01_snow_3d_approach.png", 4, 16.40)

	# 2. Earth Freeplay: Rare IASA Full Suit breaking Mach 1 (Prandtl-Glauert vapor cone + SpaceX HUD)
	_gs.start_earth_freeplay()
	_prepare_stage_view(false, true, true)
	_hud.set_high_score(248)
	_stage.launch_earth_freeplay()
	_hud.set_gameplay_pausable(false)
	_stage.set_freeplay_biome_immediate(1) # Coastal & Archipelago
	_stage.set_freeplay_weather_immediate(3, false) # Autumn Breeze warm golden-amber contrast
	_stage.score = 184
	_stage.score_changed.emit(184)
	_stage.bird.apply_powerup("iasa_full_suit")
	for i in range(38):
		if i % 10 == 0:
			_stage.bird.trigger_flap_or_rcs_up()
		_stage.bird.global_position.y = clampf(_stage.bird.global_position.y, 0.3, 1.8)
		_stage.bird.invuln_timer = 1.0
		await process_frame
	await _capture_settled("02_supersonic_mach1.png", 4)

	# 3. Earth Freeplay: Bare Sloppy Bird banking through Rain Squall over Skyscraper Metropolitan
	_gs.start_earth_freeplay()
	_prepare_stage_view(false, true, true)
	_hud.set_high_score(128)
	_stage.launch_earth_freeplay()
	_hud.set_gameplay_pausable(false)
	_stage._clear_obstacles_only()
	# Position bird at dist = 345.0 (Biome 3 = Skyscraper Metropolitan) so biome stays locked cleanly
	_stage.bird.global_position = Vector3(345.0, 1.0, 0.0)
	_stage.set_freeplay_biome_immediate(3)
	_stage.set_freeplay_weather_immediate(1, true) # COASTAL_RAIN + WEATHER: RAIN SQUALL notice
	for ox in [363.0, 375.0, 387.0]:
		_stage._spawn_freeplay_obstacle(ox, 3)
	_stage._next_obstacle_x = 399.0
	_stage._freeplay_last_dist_score = int(floor(345.0 / 8.0))
	_stage.score = 42
	_stage.score_changed.emit(42)
	for i in range(46):
		if i % 11 == 0 or i == 44:
			_stage.bird.trigger_flap_or_rcs_up()
		_stage.bird.global_position.y = clampf(_stage.bird.global_position.y, 0.2, 2.0)
		_stage.bird.invuln_timer = 1.0
		await process_frame
	_stage.bird.invuln_timer = 0.0
	await _capture_settled("03_freeplay_rain_skyline.png", 4)

	# 4. IASA Aerospace Lab: Translucent glass tower, 3D emerald hologram, engineers & perched bird
	_gs.select_chapter_launch("earth_gale", _gs.LaunchMode.CINEMA_IASA_SEQUENCE)
	_prepare_stage_view(true, false, false)
	_stage.launch_planet("earth_gale", _gs.LaunchMode.CINEMA_IASA_SEQUENCE)
	_hud.hide_cinema_overlay()
	_hud.set_gameplay_pausable(false)
	await _capture_settled("04_iasa_aerospace_lab.png", 34, 11.20)

	# 5. Saturn Rings Flight: Armored EVA Sloppy Bird gliding beneath sweeping sunlit ice rings
	_gs.debug_unlock_all = true
	_gs.select_chapter_launch("saturn", _gs.LaunchMode.PLAY_CHAPTER)
	_prepare_stage_view(false, false, true)
	_hud.set_high_score(310)
	_stage.launch_planet("saturn", _gs.LaunchMode.PLAY_CHAPTER)
	_stage.cinema.enter_gameplay_lock(true)
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(true)
	_hud.set_gameplay_pausable(false)
	_stage.is_running_stage = true
	_stage._clear_obstacles_only()
	for ox in [15.0, 29.0]:
		_stage._spawn_obstacle_pair(ox)
	_stage._next_obstacle_x = 43.0
	_stage.score = 185
	_stage.score_changed.emit(185)
	for i in range(34):
		if i % 10 == 0:
			_stage.bird.trigger_flap_or_rcs_up()
		_stage.bird.global_position.y = clampf(_stage.bird.global_position.y, 0.2, 2.0)
		_stage.bird.invuln_timer = 1.0
		await process_frame
	_stage.bird.invuln_timer = 0.0
	await _capture_settled("05_saturn_rings_flight.png", 4)


func _cap_act4() -> void:
	_hide_debug_overlay_for_promo()
	# 1. Heliopause & IASA-Voyager escort
	_gs.select_chapter_launch("heliopause", _gs.LaunchMode.CINEMA_REENTRY)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("heliopause", _gs.LaunchMode.CINEMA_REENTRY)
	_stage.cinema.enter_gameplay_lock(true)
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(true)
	_hud.set_gameplay_pausable(false)
	_stage.is_running_stage = true
	await _capture_settled("act4_01_heliopause.png", 28)

	# 2. Proxima Centauri b split-horizon twilight + red dwarf sky shader
	_gs.select_chapter_launch("proxima_b", _gs.LaunchMode.CINEMA_REENTRY)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("proxima_b", _gs.LaunchMode.CINEMA_REENTRY)
	_stage.cinema.enter_gameplay_lock(true)
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(true)
	_hud.set_gameplay_pausable(false)
	_stage.is_running_stage = true
	await _capture_settled("act4_02_proxima_b.png", 28)

	# 3. Act IV Boss — Voyager Guardian (Rogue Magnetar Probe)
	_stage._begin_boss_encounter()
	_stage.cinema.enter_gameplay_lock(true)
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(true)
	_stage.is_running_stage = true
	_stage.boss.start_encounter()
	await _capture_settled("act4_03_magnetar_boss.png", 24)


func _cap_act5() -> void:
	_hide_debug_overlay_for_promo()
	# 1. Accretion Spiral — black hole gravitational lensing sky + tidal gravity HUD
	_gs.select_chapter_launch("accretion_spiral", _gs.LaunchMode.CINEMA_REENTRY)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("accretion_spiral", _gs.LaunchMode.CINEMA_REENTRY)
	_stage.cinema.enter_gameplay_lock(true)
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(true)
	_hud.set_gameplay_pausable(false)
	_stage.is_running_stage = true
	await _capture_settled("act5_01_accretion_spiral.png", 28)

	# 2. Photon Sphere & Singularity Core Final Boss
	_gs.select_chapter_launch("photon_sphere", _gs.LaunchMode.BOSS_ENCOUNTER)
	_prepare_stage_view(false, false, true)
	_stage.launch_planet("photon_sphere", _gs.LaunchMode.BOSS_ENCOUNTER)
	_stage.cinema.enter_gameplay_lock(true)
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(true)
	_hud.set_gameplay_pausable(false)
	_stage.is_running_stage = true
	_stage.boss.start_encounter()
	await _capture_settled("act5_02_singularity_boss.png", 26)

	# 3. Grand Finale Epilogue — Pale Blue Dot
	_stage.launch_grand_finale_epilogue()
	_hud.hide_cinema_overlay()
	_hud.set_hud_visible(false)
	_hud.set_gameplay_pausable(false)
	await _capture_settled("act5_03_epilogue.png", 26, 2.2)


func _cap_about() -> void:
	_hide_debug_overlay_for_promo()
	_hud.set_hud_visible(false)
	_main.title_screen.show_landing()
	_main.about_modal.open_modal()
	await _capture_settled("about_modal.png", 18)
