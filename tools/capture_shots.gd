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
	await _capture_settled("iasa_01_lab.png", 32, 10.60)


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
