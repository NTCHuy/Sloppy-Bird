extends Node
## Persistent progression, strict Act I locking (with hidden F12 debug toggle),
## bare vs IASA-suited visual state, and audio/arc settings.

signal state_changed
signal logbook_unlocked(planet_id: String)
signal ghost_arc_toggled(enabled: bool)
signal audio_muted_changed(muted: bool)
signal debug_unlock_changed(unlocked: bool)
signal suit_state_changed(state: int)
signal act_two_unlocked_changed(unlocked: bool)
signal act_four_preview_unlocked_changed(unlocked: bool)
signal high_scores_changed

const SAVE_PATH := "user://save.json"
const SAVE_CFG_PATH := "user://save_data.cfg"
const BIRD_MASS_KG := 10.0

enum LaunchMode {
	STORY_PROLOGUE,
	PLAY_CHAPTER,
	CINEMA_REENTRY,
	BOSS_ENCOUNTER,
	CINEMA_IASA_SEQUENCE,
}

enum SuitState {
	BARE,
	IASA_SUITED,
	ARMORED_EVA,
}

var current_planet_id: String = "earth"
var launch_mode: LaunchMode = LaunchMode.PLAY_CHAPTER
var suit_state: SuitState = SuitState.BARE
var equipment_tier: String = "bare"
var story_furthest_chapter: int = 1
var completed_planets: Dictionary = {}
var unlocked_logbook: Dictionary = {}
var best_scores: Dictionary = {}
var high_scores: Dictionary = {}
var act_two_unlocked: bool = false
var act_four_preview_unlocked: bool = false
var campaign_completed: bool = false
var is_freeplay_mode: bool = false
var pipelines_prewarmed: bool = false

# Hidden debug toggle (F12): never saved, never active by default.
var debug_unlock_all: bool = false
var debug_pace_multiplier: float = 1.0

# Player preferences
var ghost_arc_enabled: bool = true
var audio_muted: bool = false

# Active run state (reset per stage)
var active_hull: int = 3
var max_hull: int = 3
var active_score: int = 0
var checkpoint_at_boss: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save()
	load_high_scores()
	if unlocked_logbook.is_empty():
		unlocked_logbook["earth"] = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		debug_unlock_all = not debug_unlock_all
		debug_unlock_changed.emit(debug_unlock_all)
		state_changed.emit()


func is_planet_unlocked(planet_id: String) -> bool:
	if planet_id in ["earth", "earth_gale", "moon", "mars", "venus", "jupiter", "saturn", "uranus", "neptune", "heliopause", "proxima_b", "accretion_spiral", "photon_sphere"]:
		return true
	return debug_unlock_all


func unlock_act_two() -> void:
	act_two_unlocked = true
	set_suit_state(SuitState.IASA_SUITED)
	save_game()
	act_two_unlocked_changed.emit(true)
	state_changed.emit()


func unlock_act_four_preview() -> void:
	if act_four_preview_unlocked:
		return
	act_four_preview_unlocked = true
	save_game()
	act_four_preview_unlocked_changed.emit(true)
	state_changed.emit()


func is_act_one(planet_id: String = "") -> bool:
	var pid := current_planet_id if planet_id.is_empty() else planet_id
	var Planets = load("res://data/planets.gd")
	var p: Dictionary = Planets.get_planet(pid)
	return int(p.get("act", 1)) == 1


func get_loading_theme_for_planet(planet_id: String, freeplay: bool = false) -> String:
	if freeplay:
		return "freeplay"
	var Planets = load("res://data/planets.gd")
	var p: Dictionary = Planets.get_planet(planet_id)
	var act_num := int(p.get("act", 1))
	if act_num <= 1:
		return "act1"
	elif act_num == 2:
		return "act2"
	elif act_num == 3:
		return "act3"
	elif act_num == 4:
		return "act4"
	return "act5"


func is_debug_build() -> bool:
	return OS.has_feature("debug")


func get_effective_pace_multiplier() -> float:
	return debug_pace_multiplier if OS.has_feature("debug") else 1.0


func set_debug_pace_multiplier(val: float) -> void:
	if not OS.has_feature("debug"):
		return
	debug_pace_multiplier = clampf(val, 0.5, 4.0)


func get_suit_state_for_planet(planet_id: String) -> SuitState:
	if is_act_one(planet_id):
		return SuitState.BARE
	if planet_id in ["moon", "venus", "jupiter", "saturn", "uranus", "neptune", "heliopause", "proxima_b", "accretion_spiral", "photon_sphere"]:
		return SuitState.ARMORED_EVA
	return SuitState.IASA_SUITED


func suit_state_to_tier(state: SuitState) -> String:
	match state:
		SuitState.IASA_SUITED:
			return "iasa_suited"
		SuitState.ARMORED_EVA:
			return "armored_eva"
		_:
			return "bare"


func set_suit_state(state: SuitState) -> void:
	suit_state = state
	equipment_tier = suit_state_to_tier(state)
	suit_state_changed.emit(suit_state)


func get_suit_tier_for_planet(planet_id: String) -> int:
	match planet_id:
		"earth":
			return 0
		"moon":
			return 1
		"mars":
			return 2
		"venus":
			return 2
		"jupiter", "saturn":
			return 3
		"uranus", "neptune":
			return 4
		"heliopause", "proxima_b":
			return 4
		"accretion_spiral", "photon_sphere":
			return 5
		_:
			return 0


func mark_campaign_completed() -> void:
	campaign_completed = true
	save_game()
	state_changed.emit()


func get_bird_weight_kg(gravity_m_s2: float) -> float:
	return BIRD_MASS_KG * (gravity_m_s2 / 9.807)


func start_story_from_beginning() -> void:
	is_freeplay_mode = false
	current_planet_id = "earth"
	launch_mode = LaunchMode.STORY_PROLOGUE
	set_suit_state(SuitState.BARE)
	checkpoint_at_boss = false
	reset_run_stats()
	unlock_logbook("earth")
	state_changed.emit()


func start_earth_freeplay() -> void:
	is_freeplay_mode = true
	current_planet_id = "earth"
	launch_mode = LaunchMode.PLAY_CHAPTER
	set_suit_state(SuitState.BARE)
	checkpoint_at_boss = false
	reset_run_stats()
	state_changed.emit()


func continue_story() -> void:
	is_freeplay_mode = false
	var Planets = load("res://data/planets.gd")
	var order: Array[String] = Planets.PLAYABLE_ORDER
	var idx := clampi(story_furthest_chapter - 1, 0, order.size() - 1)
	var target_id: String = order[idx]
	while idx > 0 and not is_planet_unlocked(target_id):
		idx -= 1
		target_id = order[idx]
	current_planet_id = target_id
	launch_mode = LaunchMode.STORY_PROLOGUE if (target_id == "earth" and not completed_planets.has("earth")) else LaunchMode.PLAY_CHAPTER
	set_suit_state(get_suit_state_for_planet(current_planet_id))
	checkpoint_at_boss = false
	reset_run_stats()
	unlock_logbook(current_planet_id)
	state_changed.emit()


func select_chapter_launch(planet_id: String, mode: LaunchMode) -> void:
	is_freeplay_mode = false
	if not is_planet_unlocked(planet_id):
		current_planet_id = "earth"
		launch_mode = LaunchMode.PLAY_CHAPTER
	else:
		current_planet_id = planet_id
		launch_mode = mode
	set_suit_state(get_suit_state_for_planet(current_planet_id))
	checkpoint_at_boss = (launch_mode == LaunchMode.BOSS_ENCOUNTER)
	reset_run_stats()
	unlock_logbook(current_planet_id)
	state_changed.emit()


func reset_run_stats() -> void:
	max_hull = 3
	active_hull = max_hull
	active_score = 0


func mark_planet_completed(planet_id: String, score: int) -> void:
	completed_planets[planet_id] = true
	unlock_logbook(planet_id)
	var prev_best: int = int(best_scores.get(planet_id, 0))
	if score > prev_best:
		best_scores[planet_id] = score
	var Planets = load("res://data/planets.gd")
	var idx: int = Planets.PLAYABLE_ORDER.find(planet_id)
	if idx >= 0 and idx + 2 > story_furthest_chapter:
		story_furthest_chapter = mini(idx + 2, Planets.PLAYABLE_ORDER.size())
	save_game()
	state_changed.emit()


func unlock_logbook(planet_id: String) -> void:
	if not unlocked_logbook.has(planet_id):
		unlocked_logbook[planet_id] = true
		save_game()
		logbook_unlocked.emit(planet_id)


func set_ghost_arc(enabled: bool) -> void:
	ghost_arc_enabled = enabled
	save_game()
	ghost_arc_toggled.emit(enabled)


func set_audio_muted(muted: bool) -> void:
	audio_muted = muted
	AudioServer.set_bus_mute(0, muted)
	save_game()
	audio_muted_changed.emit(muted)


func has_saved_story() -> bool:
	return story_furthest_chapter > 1 or not completed_planets.is_empty()


func get_high_score(world_key: String) -> int:
	return maxi(int(high_scores.get(world_key, 0)), int(best_scores.get(world_key, 0)))


func record_high_score(world_key: String, new_score: int) -> bool:
	var prev := get_high_score(world_key)
	if new_score > prev:
		high_scores[world_key] = new_score
		best_scores[world_key] = new_score
		save_high_scores()
		save_game()
		high_scores_changed.emit()
		return true
	return false


func save_high_scores() -> void:
	var cfg := ConfigFile.new()
	for k in high_scores.keys():
		cfg.set_value("high_scores", str(k), int(high_scores[k]))
	cfg.save(SAVE_CFG_PATH)


func load_high_scores() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_CFG_PATH) == OK and cfg.has_section("high_scores"):
		for k in cfg.get_section_keys("high_scores"):
			var v: int = int(cfg.get_value("high_scores", k, 0))
			high_scores[str(k)] = v
			if v > int(best_scores.get(str(k), 0)):
				best_scores[str(k)] = v
	for bk in best_scores.keys():
		var bv: int = int(best_scores[bk])
		if bv > int(high_scores.get(str(bk), 0)):
			high_scores[str(bk)] = bv


func save_game() -> void:
	var payload := {
		"story_furthest_chapter": story_furthest_chapter,
		"completed_planets": completed_planets,
		"unlocked_logbook": unlocked_logbook,
		"best_scores": best_scores,
		"act_two_unlocked": act_two_unlocked,
		"act_four_preview_unlocked": act_four_preview_unlocked,
		"campaign_completed": campaign_completed,
		"ghost_arc_enabled": ghost_arc_enabled,
		"audio_muted": audio_muted,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	story_furthest_chapter = int(parsed.get("story_furthest_chapter", 1))
	if parsed.get("completed_planets") is Dictionary:
		completed_planets = parsed["completed_planets"]
	if parsed.get("unlocked_logbook") is Dictionary:
		unlocked_logbook = parsed["unlocked_logbook"]
	if parsed.get("best_scores") is Dictionary:
		best_scores = parsed["best_scores"]
	act_two_unlocked = bool(parsed.get("act_two_unlocked", false))
	act_four_preview_unlocked = bool(parsed.get("act_four_preview_unlocked", false))
	campaign_completed = bool(parsed.get("campaign_completed", false))
	ghost_arc_enabled = bool(parsed.get("ghost_arc_enabled", true))
	audio_muted = bool(parsed.get("audio_muted", false))
	AudioServer.set_bus_mute(0, audio_muted)
