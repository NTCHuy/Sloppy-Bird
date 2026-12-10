class_name ComingSoonArt
extends Control
## Procedural flat-vector artwork for locked Coming Soon chapter cards:
## - "kuiper_silhouette": distant frozen dwarf planet & starlight needle
## - "stellar_graveyard": luminous nebula pillars & pulsing neutron star
## - "gravitational_lensing": black hole shadow & bent golden photon ring

@export var icon_type: String = "kuiper_silhouette"


func _ready() -> void:
	custom_minimum_size = Vector2(68, 68)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42

	draw_circle(c, r * 1.10, Color(0.05, 0.08, 0.16, 0.94))

	if icon_type == "gravitational_lensing":
		draw_arc(c, r * 0.92, 0.0, TAU, 48, Color(0.86, 0.54, 1.0, 0.34), 4.0, true)
		draw_arc(c, r * 0.72, 0.0, TAU, 48, Color(1.0, 0.78, 0.45, 0.88), 2.4, true)
		draw_line(c + Vector2(-r * 1.06, 2.0), c + Vector2(r * 1.06, -2.0), Color(1.0, 0.86, 0.56, 0.92), 3.0, true)
		draw_circle(c, r * 0.50, Color(0.01, 0.01, 0.03, 1.0))
		draw_arc(c, r * 0.50, 0.0, TAU, 40, Color(1.0, 0.88, 0.65, 0.68), 1.3, true)
	elif icon_type == "stellar_graveyard":
		# Twin geometric nebula pillars + pulsing pulsar beam
		draw_rect(Rect2(c.x - r * 0.52, c.y - r * 0.25, r * 0.34, r * 0.88), Color(0.88, 0.44, 0.72, 0.75))
		draw_rect(Rect2(c.x + r * 0.14, c.y - r * 0.45, r * 0.38, r * 1.08), Color(0.54, 0.52, 0.96, 0.75))
		draw_line(c + Vector2(-r * 0.85, -r * 0.45), c + Vector2(r * 0.85, r * 0.45), Color(0.65, 0.95, 1.0, 0.85), 2.2, true)
		draw_circle(c, r * 0.20, Color(1.0, 0.96, 0.86, 1.0))
	else:
		draw_circle(c + Vector2(-r * 0.55, -r * 0.52), 2.5, Color(1.0, 0.96, 0.86, 0.95))
		draw_circle(c + Vector2(3.0, 4.0), r * 0.56, Color(0.12, 0.16, 0.28, 1.0))
		draw_arc(c + Vector2(3.0, 4.0), r * 0.56, -2.35, -0.55, 32, Color(0.58, 0.78, 1.0, 0.85), 2.2, true)
		draw_circle(c + Vector2(r * 0.60, -r * 0.26), r * 0.16, Color(0.20, 0.26, 0.42, 1.0))
		draw_arc(c + Vector2(r * 0.60, -r * 0.26), r * 0.16, -2.4, -0.4, 20, Color(0.72, 0.86, 1.0, 0.75), 1.4, true)
