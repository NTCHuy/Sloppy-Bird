class_name StoryActs
extends RefCounted
## Multi-Act emotional roadmap for Sloppy Bird.
## Acts I–III are fully playable.
## Act IV (Kuiper Void) and Final Act (Black Hole Epilogue) are architected with clean
## extensible schemas so future chapters & relativistic time-dilation mechanics plug in
## without refactoring.

const ACTS: Array[Dictionary] = [
	{
		"id": "act_1",
		"roman": "ACT I",
		"title": "Cradle of Gravity",
		"status": "playable",
		"badge": "PLAYABLE",
		"accent_color": Color(0.96, 0.76, 0.44),
		"chapters": ["moon", "earth", "mars"],
		"teaser_log": "From airless silence to warm golden clouds and crimson canyons.",
	},
	{
		"id": "act_2",
		"roman": "ACT II",
		"title": "The Pressure & The Giants",
		"status": "playable",
		"badge": "PLAYABLE",
		"accent_color": Color(0.96, 0.58, 0.32),
		"chapters": ["venus", "jupiter", "saturn"],
		"teaser_log": "Amber furnace skies, crushing 2.5g jet streams, and crystalline rings.",
	},
	{
		"id": "act_3",
		"roman": "ACT III",
		"title": "The Pale Blue Frontier",
		"status": "playable",
		"badge": "PLAYABLE",
		"accent_color": Color(0.40, 0.84, 0.98),
		"chapters": ["uranus", "neptune"],
		"teaser_log": "Sideways cyan crosswinds and supersonic twilight storms at the edge of sun.",
	},
	{
		"id": "act_4",
		"roman": "ACT IV",
		"title": "Interstellar Drift & The Kuiper Void",
		"status": "coming_soon",
		"badge": "COMING SOON",
		"icon_type": "kuiper_silhouette",
		"accent_color": Color(0.56, 0.66, 0.92),
		"chapters": [],
		"planned_chapters": [
			{"id": "pluto_charon", "name": "Pluto & Charon", "gravity_m_s2": 0.62, "pressure_atm": 0.00001},
			{"id": "heliopause", "name": "The Heliopause", "gravity_m_s2": 0.0, "pressure_atm": 0.0},
		],
		"teaser_log": "FIELD LOG #09 [LOCKED] — Beyond Neptune's twilight, sunlight fades to a pale needle. Frozen dwarf worlds drift through silent nitrogen mist toward the heliopause.",
	},
	{
		"id": "act_final",
		"roman": "FINAL ACT",
		"title": "Event Horizon: The Black Hole Epilogue",
		"status": "coming_soon",
		"badge": "COMING SOON",
		"icon_type": "gravitational_lensing",
		"accent_color": Color(0.88, 0.52, 1.0),
		"chapters": [],
		"planned_chapters": [
			{
				"id": "gargantua_horizon",
				"name": "Photon Sphere",
				"gravity_m_s2": 980.0,
				"time_dilation_hook": "sqrt(1 - r_s / r)",
				"schwarzschild_radius_km": 1200.0,
			},
		],
		"teaser_log": "FIELD LOG #10 [LOCKED] — Starlight bends into a golden halo around a singing shadow. Near the photon sphere, every wingbeat stretches across centuries...",
	},
]


static func get_playable_acts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for act in ACTS:
		if act.get("status", "") == "playable":
			out.append(act)
	return out


static func get_coming_soon_acts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for act in ACTS:
		if act.get("status", "") == "coming_soon":
			out.append(act)
	return out


static func get_act_for_planet(planet_id: String) -> Dictionary:
	for act in ACTS:
		var chs: Array = act.get("chapters", [])
		if chs.has(planet_id):
			return act
	return ACTS[0]
