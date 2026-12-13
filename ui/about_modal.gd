class_name AboutModal
extends CanvasLayer
## Minimalist flat-vector About & Contact modal featuring the GitHub repository
## (with crisp vector Octocat emblem) and Developer contact links.

const GITHUB_URL := "https://github.com/ntchuy/Sloppy-Bird"
const FACEBOOK_URL := "https://www.facebook.com/nguyentranconghuy09/"
const DISCORD_URL := "https://discord.com/users/561504993870479364"
const X_URL := "https://x.com/huy161209"


class _GitHubLogo extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(36, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		# Outer circle badge
		draw_circle(c, r, Color(0.95, 0.97, 1.0, 0.96))
		var ink := Color(0.06, 0.09, 0.17, 1.0)
		# Ears
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-r * 0.46, -r * 0.14),
			c + Vector2(-r * 0.50, -r * 0.56),
			c + Vector2(-r * 0.18, -r * 0.36),
		]), ink)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(r * 0.46, -r * 0.14),
			c + Vector2(r * 0.50, -r * 0.56),
			c + Vector2(r * 0.18, -r * 0.36),
		]), ink)
		# Head silhouette
		draw_circle(c + Vector2(0.0, -r * 0.04), r * 0.46, ink)
		# Shoulders / body
		draw_rect(Rect2(c.x - r * 0.24, c.y + r * 0.30, r * 0.48, r * 0.62), ink, true)
		# Curved tail accent
		draw_arc(c + Vector2(-r * 0.32, r * 0.50), r * 0.24, 0.1, 2.2, 12, ink, 3.0, true)


class _BadgeIcon extends Control:
	var bg_col: Color = Color(0.18, 0.48, 0.96)
	var glyph: String = "f"

	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 13.5, bg_col)
		var font := ThemeDB.fallback_font
		var sz := 14
		var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string(font, Vector2(c.x - tw * 0.5, c.y + 5.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(1.0, 1.0, 1.0, 0.98))


var _backdrop: ColorRect


func _ready() -> void:
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close_modal()
		get_viewport().set_input_as_handled()


func open_modal() -> void:
	visible = true


func close_modal() -> void:
	visible = false


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.04, 0.10, 0.72)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.05, 0.08, 0.17, 0.97)
	card_sb.border_color = Color(0.45, 0.88, 0.98, 0.38)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(16)
	card_sb.content_margin_left = 22
	card_sb.content_margin_right = 22
	card_sb.content_margin_top = 18
	card_sb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", card_sb)
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	# Header
	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var title := Label.new()
	title.text = "ABOUT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	hdr.add_child(title)

	var done_btn := Button.new()
	done_btn.text = "Done"
	done_btn.custom_minimum_size = Vector2(88, 40)
	done_btn.pressed.connect(close_modal)
	hdr.add_child(done_btn)

	# GitHub Repository Row
	var gh_card := _make_row_card(Color(0.09, 0.14, 0.25, 0.94), Color(0.88, 0.92, 1.0, 0.24))
	vb.add_child(gh_card)
	var gh_hb := HBoxContainer.new()
	gh_hb.add_theme_constant_override("separation", 12)
	gh_card.add_child(gh_hb)

	gh_hb.add_child(_GitHubLogo.new())

	var gh_vb := VBoxContainer.new()
	gh_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh_vb.add_theme_constant_override("separation", 2)
	gh_hb.add_child(gh_vb)

	var gh_title := Label.new()
	gh_title.text = "GitHub · Sloppy Bird"
	gh_title.add_theme_font_size_override("font_size", 15)
	gh_title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	gh_vb.add_child(gh_title)

	var gh_sub := Label.new()
	gh_sub.text = "ntchuy/Sloppy-Bird"
	gh_sub.add_theme_font_size_override("font_size", 12)
	gh_sub.add_theme_color_override("font_color", Color(0.56, 0.84, 1.0))
	gh_vb.add_child(gh_sub)

	var gh_btn := _make_link_btn("Open")
	gh_btn.pressed.connect(func(): OS.shell_open(GITHUB_URL))
	gh_hb.add_child(gh_btn)

	# Developer Section Header
	var dev_lbl := Label.new()
	dev_lbl.text = "Developer: Huy Nguyen"
	dev_lbl.add_theme_font_size_override("font_size", 14)
	dev_lbl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.44))
	vb.add_child(dev_lbl)

	# Contact Links
	vb.add_child(_make_contact_row("f", Color(0.09, 0.46, 0.95), "Facebook", "Nguyễn Trần Công Huy", FACEBOOK_URL))
	vb.add_child(_make_contact_row("D", Color(0.35, 0.40, 0.95), "Discord", "huy1612", DISCORD_URL))
	vb.add_child(_make_contact_row("X", Color(0.14, 0.16, 0.22), "X", "Huy Nguyen", X_URL))

	var ver_lbl := Label.new()
	ver_lbl.text = "MIT License · Godot 4.3"
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.add_theme_font_size_override("font_size", 11)
	ver_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.84, 0.75))
	vb.add_child(ver_lbl)


func _make_contact_row(glyph: String, badge_col: Color, platform: String, handle: String, url: String) -> PanelContainer:
	var row := _make_row_card(Color(0.08, 0.12, 0.22, 0.90), Color(1.0, 1.0, 1.0, 0.12))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)

	var icon := _BadgeIcon.new()
	icon.bg_col = badge_col
	icon.glyph = glyph
	hb.add_child(icon)

	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.add_theme_constant_override("separation", 1)
	hb.add_child(ivb)

	var p_lbl := Label.new()
	p_lbl.text = platform
	p_lbl.add_theme_font_size_override("font_size", 12)
	p_lbl.add_theme_color_override("font_color", Color(0.72, 0.82, 0.96))
	ivb.add_child(p_lbl)

	var h_lbl := Label.new()
	h_lbl.text = handle
	h_lbl.add_theme_font_size_override("font_size", 14)
	h_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	ivb.add_child(h_lbl)

	var btn := _make_link_btn("Open")
	btn.pressed.connect(func(): OS.shell_open(url))
	hb.add_child(btn)
	return row


func _make_row_card(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _make_link_btn(lbl: String) -> Button:
	var btn := Button.new()
	btn.text = lbl
	btn.custom_minimum_size = Vector2(76, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.62, 0.68, 0.92)
	sb.border_color = Color(0.55, 0.95, 1.0, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn
