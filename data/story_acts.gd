class_name StoryActs
extends RefCounted
## Multi-Act Story Roadmap aligned with Storyline.odt.
## Act I Chapter 1 (Earth: Coastal Cliffs) is unlocked by default.
## Chapters 2–8 and Acts IV–Final display as locked / COMING SOON cards
## (with a hidden F12 debug unlock for Chapters 3–8 testing).

const ACTS: Array[Dictionary] = [
	{
		"id": "act_1",
		"roman": "ACT I",
		"title": "Bare Wings",
		"status": "playable",
		"badge": "ACT I",
		"accent_color": Color(0.32, 0.82, 0.72),
		"chapters": ["earth", "earth_gale"],
		"teaser_log": "Coastal updrafts, storm squalls, and the IASA discovery.",
	},
	{
		"id": "act_2",
		"roman": "ACT II",
		"title": "Cradle of Gravity",
		"status": "playable",
		"badge": "ACT II",
		"accent_color": Color(0.96, 0.72, 0.40),
		"chapters": ["moon", "mars", "venus"],
		"teaser_log": "Moon, Mars, and Venus.",
	},
	{
		"id": "act_3",
		"roman": "ACT III",
		"title": "Lords of the Storm",
		"status": "playable",
		"badge": "ACT III",
		"accent_color": Color(0.42, 0.80, 0.98),
		"chapters": ["jupiter", "saturn", "uranus"],
		"teaser_log": "Jupiter, Saturn, Uranus, and Neptune.",
	},
	{
		"id": "act_4",
		"roman": "ACT IV",
		"title": "The Golden Plaque",
		"status": "playable",
		"badge": "ACT IV",
		"accent_color": Color(0.98, 0.78, 0.34),
		"chapters": ["heliopause", "proxima_b"],
		"teaser_log": "IASA-Voyager, Heliopause bow-shock, and Proxima Centauri b.",
	},
	{
		"id": "act_5",
		"roman": "ACT V",
		"title": "Singularity",
		"status": "playable",
		"badge": "ACT V",
		"accent_color": Color(0.88, 0.56, 1.0),
		"chapters": ["accretion_spiral", "photon_sphere"],
		"teaser_log": "Accretion Spiral, Photon Sphere, and Event Horizon escape.",
	},
]


static func get_coming_soon_acts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for act in ACTS:
		if str(act.get("status", "")) != "playable":
			out.append(act)
	return out


static func get_act_for_planet(planet_id: String) -> Dictionary:
	for act in ACTS:
		var chs: Array = act.get("chapters", [])
		if chs.has(planet_id):
			return act
	return ACTS[0]


static func get_act_by_id(act_id: String) -> Dictionary:
	for act in ACTS:
		if str(act.get("id", "")) == act_id:
			return act
	return ACTS[0]


static func get_act_by_number(act_num: int) -> Dictionary:
	var id_map := {1: "act_1", 2: "act_2", 3: "act_3", 4: "act_4", 5: "act_5"}
	return get_act_by_id(str(id_map.get(act_num, "act_1")))
