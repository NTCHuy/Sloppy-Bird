extends Node
## Root coordinator wiring the unified 3D PlanetStage, CinemaDirector, HUD,
## and Title / Chapter Select into a seamless single-scene flow.

const SettingsModalScript = preload("res://ui/settings_modal.gd")
const AboutModalScript = preload("res://ui/about_modal.gd")
const DebugOverlayScript = preload("res://ui/debug_overlay.gd")
const LoadingScreenScript = preload("res://ui/loading_screen.gd")

@onready var stage: PlanetStage = $PlanetStage
@onready var hud: GameHUD = $HUD
@onready var title_screen: TitleScreen = $TitleScreen
@onready var settings_modal: SettingsModalScript = $SettingsModal
@onready var loading_screen: LoadingScreenScript = $LoadingScreen
var about_modal: AboutModalScript


func _ready() -> void:
	about_modal = AboutModalScript.new()
	about_modal.name = "AboutModal"
	add_child(about_modal)

	title_screen.play_story_requested.connect(_on_play_story)
	title_screen.freeplay_requested.connect(_on_freeplay_requested)
	title_screen.continue_story_requested.connect(_on_continue_story)
	title_screen.chapter_launch_requested.connect(_on_chapter_launch)
	title_screen.settings_requested.connect(settings_modal.open_modal)
	title_screen.about_requested.connect(about_modal.open_modal)
	settings_modal.about_requested.connect(about_modal.open_modal)

	stage.bird.telemetry_updated.connect(hud.update_telemetry)
	stage.bird.hull_changed.connect(hud.update_hull)
	stage.bird.powerup_changed.connect(hud.update_powerups)
	stage.bird.powerup_collected.connect(hud.show_powerup_callout)
	stage.bird.gyro_wind_deflected.connect(hud.show_gyro_deflect_flash)
	stage.bird.thermal_saturation_pulse.connect(hud.show_thermal_saturation_warning)
	stage.bird.critical_crosswind_alert.connect(hud.set_critical_crosswind)
	stage.score_changed.connect(hud.update_score)
	stage.stage_progress_changed.connect(hud.update_stage_progress)
	stage.visor_overlay_updated.connect(hud.update_visor_overlay)
	stage.freeplay_biome_changed.connect(hud.set_freeplay_biome)
	stage.freeplay_weather_changed.connect(hud.show_freeplay_weather_notice)
	stage.critical_crosswind_changed.connect(hud.set_critical_crosswind)
	stage.stage_failed.connect(_on_stage_failed)
	stage.freeplay_failed.connect(_on_freeplay_failed)
	stage.stage_cleared.connect(_on_stage_cleared)

	stage.cinema.cutscene_started.connect(_on_cutscene_started)
	stage.cinema.skip_progress_changed.connect(hud.update_skip_progress)
	stage.cinema.cutscene_finished.connect(_on_cutscene_finished)
	stage.cinema.visor_hud_boot_triggered.connect(_on_visor_hud_boot_triggered)
	stage.cinema.act_title_card_requested.connect(hud.show_act_title_card)

	if OS.has_feature("debug"):
		var dbg: Node = DebugOverlayScript.new()
		add_child(dbg)
		dbg.skip_to_boss_requested.connect(stage.debug_skip_to_boss)
		dbg.skip_chapter_requested.connect(stage.debug_skip_chapter)
		dbg.jump_to_act_requested.connect(_on_debug_jump_to_act)

	hud.retry_requested.connect(_on_retry)
	hud.return_to_title_requested.connect(_return_to_title)
	hud.open_chapters_requested.connect(_open_chapters_from_hud)
	hud.launch_next_chapter_requested.connect(_on_launch_next_chapter)
	hud.settings_requested.connect(settings_modal.open_modal)

	_return_to_title()


func _on_play_story() -> void:
	GameState.start_story_from_beginning()
	_launch_current_state()


func _on_freeplay_requested() -> void:
	GameState.start_earth_freeplay()
	loading_screen.begin_transition("freeplay", "res://scenes/world/planet_stage.tscn", func():
		title_screen.visible = false
		hud.hide_defeat()
		hud.hide_freeplay_summary()
		hud.hide_act_one_complete()
		hud.hide_act_two_unlocked()
		hud.hide_act_two_complete()
		hud.hide_act_three_complete()
		hud.hide_cinema_overlay()
		hud.set_hud_mode(false, true)
		hud.set_high_score(GameState.get_high_score("freeplay_earth"))
		stage.launch_earth_freeplay()
		hud.set_gameplay_pausable(true)
		hud.set_hud_visible(true)
	)


func _on_continue_story() -> void:
	GameState.continue_story()
	_launch_current_state()


func _on_chapter_launch(planet_id: String, mode: GameState.LaunchMode) -> void:
	GameState.select_chapter_launch(planet_id, mode)
	_launch_current_state()


func _launch_current_state() -> void:
	var theme := GameState.get_loading_theme_for_planet(GameState.current_planet_id, false)
	loading_screen.begin_transition(theme, "res://scenes/world/planet_stage.tscn", func():
		title_screen.visible = false
		hud.hide_defeat()
		hud.hide_freeplay_summary()
		hud.hide_act_one_complete()
		hud.hide_act_two_unlocked()
		hud.hide_act_two_complete()
		hud.hide_act_three_complete()
		hud.set_hud_mode(GameState.is_act_one(GameState.current_planet_id), false)
		hud.set_high_score(GameState.get_high_score(GameState.current_planet_id))
		hud.set_gameplay_pausable(false)
		hud.set_hud_visible(false)
		stage.launch_planet(GameState.current_planet_id, GameState.launch_mode)
	)


func _on_cutscene_started(_kind: String, caption: String, subtitle: String, skippable: bool) -> void:
	hud.set_gameplay_pausable(true)
	hud.set_hud_visible(false)
	hud.show_cinema_overlay(caption, subtitle, skippable)


func _on_cutscene_finished(kind: String) -> void:
	if stage.cinema.mode == CinemaDirector.Mode.GAMEPLAY:
		hud.hide_cinema_overlay()
	if kind in ["inter_act_transit", "act_three_finale", "grand_finale"]:
		hud.hide_act_title_card()
	if kind in ["prologue", "story_prologue", "stage_intro", "freeplay_intro", "lunar_retro_descent", "reentry_burn", "boss_intro"]:
		hud.set_gameplay_pausable(true)
		hud.set_hud_visible(true)
		hud.show_moon_hints_if_needed(bool(stage.current_planet.get("airless", false)))


func _on_stage_failed(_planet_id: String, at_boss_checkpoint: bool) -> void:
	hud.set_gameplay_pausable(false)
	hud.show_defeat(at_boss_checkpoint)


func _on_freeplay_failed(final_score: int, hi_score: int, is_new_record: bool, distance_m: int, biomes_visited: int) -> void:
	hud.set_gameplay_pausable(false)
	hud.show_freeplay_summary(final_score, hi_score, is_new_record, distance_m, biomes_visited)


func _on_visor_hud_boot_triggered() -> void:
	hud.play_visor_boot_animation({
		"planet_name": "Earth",
		"gravity": 9.81,
		"weight_kg": 10.0,
		"pressure_atm": 1.0,
		"heat": 0.0,
	})


func _on_launch_next_chapter(planet_id: String) -> void:
	GameState.select_chapter_launch(planet_id, GameState.LaunchMode.PLAY_CHAPTER)
	if planet_id == "moon":
		loading_screen.begin_transition("act2", "res://scenes/world/planet_stage.tscn", func():
			title_screen.visible = false
			hud.hide_defeat()
			hud.hide_act_one_complete()
			hud.hide_act_two_unlocked()
			hud.hide_act_two_complete()
			hud.hide_act_three_complete()
			hud.set_act_one_mode(false)
			hud.set_gameplay_pausable(false)
			hud.set_hud_visible(false)
			stage.launch_inter_act_transition("moon")
		)
	else:
		_launch_current_state()


func _on_debug_jump_to_act(act_num: int) -> void:
	if not OS.has_feature("debug"):
		return
	get_tree().paused = false
	if act_num <= 1:
		GameState.select_chapter_launch("earth", GameState.LaunchMode.PLAY_CHAPTER)
		_launch_current_state()
	elif act_num == 2:
		GameState.unlock_act_two()
		GameState.select_chapter_launch("moon", GameState.LaunchMode.PLAY_CHAPTER)
		loading_screen.begin_transition("act2", "res://scenes/world/planet_stage.tscn", func():
			title_screen.visible = false
			hud.hide_defeat()
			hud.hide_freeplay_summary()
			hud.hide_act_one_complete()
			hud.hide_act_two_unlocked()
			hud.hide_act_two_complete()
			hud.hide_act_three_complete()
			hud.hide_act_title_card()
			hud.set_hud_mode(false, false)
			hud.set_high_score(GameState.get_high_score("moon"))
			hud.set_gameplay_pausable(false)
			hud.set_hud_visible(false)
			stage.launch_inter_act_transition("moon")
		)
	elif act_num == 3:
		GameState.debug_unlock_all = true
		GameState.select_chapter_launch("jupiter", GameState.LaunchMode.PLAY_CHAPTER)
		loading_screen.begin_transition("act3", "res://scenes/world/planet_stage.tscn", func():
			title_screen.visible = false
			hud.hide_defeat()
			hud.hide_freeplay_summary()
			hud.hide_act_one_complete()
			hud.hide_act_two_unlocked()
			hud.hide_act_two_complete()
			hud.hide_act_three_complete()
			hud.hide_campaign_credits()
			hud.hide_act_title_card()
			hud.set_hud_mode(false, false)
			hud.set_high_score(GameState.get_high_score("jupiter"))
			hud.set_gameplay_pausable(false)
			hud.set_hud_visible(false)
			stage.launch_inter_act_transition("jupiter")
		)
	elif act_num == 4:
		GameState.debug_unlock_all = true
		GameState.select_chapter_launch("heliopause", GameState.LaunchMode.PLAY_CHAPTER)
		loading_screen.begin_transition("act4", "res://scenes/world/planet_stage.tscn", func():
			title_screen.visible = false
			hud.hide_defeat()
			hud.hide_freeplay_summary()
			hud.hide_act_one_complete()
			hud.hide_act_two_unlocked()
			hud.hide_act_two_complete()
			hud.hide_act_three_complete()
			hud.hide_campaign_credits()
			hud.hide_act_title_card()
			hud.set_hud_mode(false, false)
			hud.set_high_score(GameState.get_high_score("heliopause"))
			hud.set_gameplay_pausable(false)
			hud.set_hud_visible(false)
			stage.launch_inter_act_transition("heliopause")
		)
	else:
		GameState.debug_unlock_all = true
		GameState.select_chapter_launch("accretion_spiral", GameState.LaunchMode.PLAY_CHAPTER)
		loading_screen.begin_transition("act5", "res://scenes/world/planet_stage.tscn", func():
			title_screen.visible = false
			hud.hide_defeat()
			hud.hide_freeplay_summary()
			hud.hide_act_one_complete()
			hud.hide_act_two_unlocked()
			hud.hide_act_two_complete()
			hud.hide_act_three_complete()
			hud.hide_campaign_credits()
			hud.hide_act_title_card()
			hud.set_hud_mode(false, false)
			hud.set_high_score(GameState.get_high_score("accretion_spiral"))
			hud.set_gameplay_pausable(false)
			hud.set_hud_visible(false)
			stage.launch_inter_act_transition("accretion_spiral")
		)


func _on_stage_cleared(planet_id: String, _score: int, has_next: bool) -> void:
	if not has_next:
		hud.set_gameplay_pausable(false)
		hud.set_hud_visible(false)
		hud.hide_cinema_overlay()
		if planet_id == "earth_gale":
			hud.show_act_two_unlocked()
		elif planet_id == "venus":
			hud.show_act_two_complete()
		elif planet_id == "photon_sphere":
			hud.show_campaign_credits()
		elif GameState.is_act_one(planet_id):
			hud.show_act_one_complete()
		else:
			hud.show_act_three_complete()


func _on_retry(from_boss_checkpoint: bool) -> void:
	if stage.is_freeplay:
		hud.hide_freeplay_summary()
		hud.hide_cinema_overlay()
		stage.retry_current_stage(false)
		hud.set_gameplay_pausable(true)
		hud.set_hud_visible(true)
	else:
		hud.set_gameplay_pausable(false)
		hud.set_hud_visible(false)
		stage.retry_current_stage(from_boss_checkpoint)


func _return_to_title() -> void:
	get_tree().paused = false
	hud.set_gameplay_pausable(false)
	hud.set_hud_visible(false)
	hud.hide_cinema_overlay()
	hud.hide_act_title_card()
	hud.hide_defeat()
	hud.hide_freeplay_summary()
	hud.hide_act_one_complete()
	hud.hide_act_two_unlocked()
	hud.hide_act_two_complete()
	hud.hide_act_three_complete()
	hud.hide_campaign_credits()
	stage.start_title_backdrop()
	title_screen.show_landing()


func _open_chapters_from_hud() -> void:
	get_tree().paused = false
	hud.set_gameplay_pausable(false)
	hud.set_hud_visible(false)
	hud.hide_cinema_overlay()
	hud.hide_act_title_card()
	hud.hide_defeat()
	hud.hide_freeplay_summary()
	hud.hide_act_one_complete()
	hud.hide_act_two_unlocked()
	hud.hide_act_two_complete()
	hud.hide_act_three_complete()
	hud.hide_campaign_credits()
	stage.start_title_backdrop()
	title_screen.open_chapters()
