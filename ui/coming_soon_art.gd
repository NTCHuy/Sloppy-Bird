class_name ComingSoonArt
extends Control
## Procedural high-DPI vector artwork for locked Coming Soon chapter cards:
## - "kuiper_silhouette": distant frozen dwarf planet & starlight needle
## - "gravitational_lensing": relativistic black hole shadow & bent golden photon ring

@export var icon_type: String = "kuiper_silhouette"


func _ready() -> void:
	custom_minimum_size = Vector2(76, 76)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42

	# Deep space vignette backdrop
	draw_circle(c, r * 1.12, Color(0.05, 0.07, 0.14, 0.92))

	if icon_type == "gravitational_lensing":
		# Outer bent gravitational lensing halo
		draw_arc(c, r * 0.92, 0.0, TAU, 48, Color(0.86, 0.54, 1.0, 0.30), 4.0, true)
		draw_arc(c, r * 0.72, 0.0, TAU, 48, Color(1.0, 0.78, 0.45, 0.85), 2.4, true)
		# Relativistic accretion streak crossing in front
		draw_line(c + Vector2(-r * 1.08, 2.0), c + Vector2(r * 1.08, -2.0), Color(1.0, 0.86, 0.56, 0.92), 3.0, true)
		draw_line(c + Vector2(-r * 0.95, 2.0), c + Vector2(r * 0.95, -2.0), Color(1.0, 0.98, 0.90, 0.95), 1.4, true)
		# Pitch-black Event Horizon shadow
		draw_circle(c, r * 0.52, Color(0.01, 0.01, 0.03, 1.0))
		draw_arc(c, r * 0.52, 0.0, TAU, 40, Color(1.0, 0.88, 0.65, 0.65), 1.3, true)
	else:
		# Kuiper Void silhouette: distant pale sun star + icy dwarf silhouette & ring
		draw_circle(c + Vector2(-r * 0.55, -r * 0.52), 2.5, Color(1.0, 0.96, 0.86, 0.95))
		draw_line(c + Vector2(-r * 0.75, -r * 0.52), c + Vector2(-r * 0.35, -r * 0.52), Color(1.0, 0.96, 0.86, 0.45), 1.2, true)
		draw_line(c + Vector2(-r * 0.55, -r * 0.72), c + Vector2(-r * 0.55, -r * 0.32), Color(1.0, 0.96, 0.86, 0.45), 1.2, true)
		# Silhouette dwarf body with icy twilight crescent
		draw_circle(c + Vector2(3.0, 4.0), r * 0.58, Color(0.11, 0.14, 0.24, 1.0))
		draw_arc(c + Vector2(3.0, 4.0), r * 0.58, -2.35, -0.55, 32, Color(0.58, 0.78, 1.0, 0.85), 2.2, true)
		# Tiny silhouette companion moon
		draw_circle(c + Vector2(r * 0.62, -r * 0.28), r * 0.17, Color(0.18, 0.24, 0.38, 1.0))
		draw_arc(c + Vector2(r * 0.62, -r * 0.28), r * 0.17, -2.4, -0.4, 20, Color(0.72, 0.86, 1.0, 0.75), 1.4, true)
