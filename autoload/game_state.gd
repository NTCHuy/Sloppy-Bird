extends Node
## Persistent progression, chapter/cinema launch state, diegetic suit tier, and settings.

signal state_changed
signal logbook_unlocked(planet_id: String)
signal ghost_arc_toggled(enabled: bool)
signal audio_muted_changed(muted: bool)

const SAVE_PATH := "user://save.json"
const BIRD_MASS_KG := 10.0

enum LaunchMode {
	STORY_PROLOGUE,
	PLAY_CHAPTER,
	CINEMA_REENTRY,
	BOSS_ENCOUNTER,
}

var current_planet_id: String = "moon"
var launch_mode: LaunchMode = LaunchMode.STORY_PROLOGUE
var story_furthest_chapter: int = 1
var completed_planets: Dictionary = {}
var unlocked_logbook: Dictionary = {}
var best_scores: Dictionary = {}

# Player preferences
var ghost_arc_enabled: bool = true
var audio_muted: bool = false

# Active run state (reset per stage)
var active_hull: int = 3
var max_hull: int = 3
var active_score: int = 0
var checkpoint_at_boss: bool = false


func _ready() -> void:
	load_save()
	# Moon field logbook card starts discovered when prologue launches, others unlock on arrival/clear.
	if unlocked_logbook.is_empty():
		unlocked_logbook["moon"] = true


func get_suit_tier_for_planet(planet_id: String) -> int:
	## Diegetic suit upgrade tier (0..4) progressing organically across the Solar System.
	match planet_id:
		"moon":
			return 0 # Cold-gas RCS pack & lunar visor
		"earth", "mars":
			return 1 # Golden-weave solar wings & dust filter
		"venus":
			return 2 # White ceramic aerogel plates & amber heat visor
		"jupiter", "saturn":
			return 3 # Heavy-G golden exo-halo & reinforced wing spars
		"uranus", "neptune":
			return 4 # Deep-space cryo-visor, luminous cyan scarf & ion stabilizer rings
		_:
			return 4


func get_bird_weight_kg(gravity_m_s2: float) -> float:
	## Apparent weight in Earth-equivalent kilograms for a 10 kg Sloppy Bird.
	return BIRD_MASS_KG * (gravity_m_s2 / 9.807)


func start_story_from_beginning() -> void:
	current_planet_id = "moon"
	launch_mode = LaunchMode.STORY_PROLOGUE
	checkpoint_at_boss = false
	reset_run_stats()
	unlock_logbook("moon")
	state_changed.emit()


func continue_story() -> void:
	var Planets = load("res://data/planets.gd")
	var order: Array[String] = Planets.PLAYABLE_ORDER
	var idx := clampi(story_furthest_chapter - 1, 0, order.size() - 1)
	current_planet_id = order[idx]
	launch_mode = LaunchMode.STORY_PROLOGUE if idx == 0 and not completed_planets.has("moon") else LaunchMode.PLAY_CHAPTER
	checkpoint_at_boss = false
	reset_run_stats()
	unlock_logbook(current_planet_id)
	state_changed.emit()


func select_chapter_launch(planet_id: String, mode: LaunchMode) -> void:
	current_planet_id = planet_id
	launch_mode = mode
	checkpoint_at_boss = (mode == LaunchMode.BOSS_ENCOUNTER)
	reset_run_stats()
	unlock_logbook(planet_id)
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


func save_game() -> void:
	var payload := {
		"story_furthest_chapter": story_furthest_chapter,
		"completed_planets": completed_planets,
		"unlocked_logbook": unlocked_logbook,
		"best_scores": best_scores,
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
	ghost_arc_enabled = bool(parsed.get("ghost_arc_enabled", true))
	audio_muted = bool(parsed.get("audio_muted", false))
	AudioServer.set_bus_mute(0, audio_muted)
