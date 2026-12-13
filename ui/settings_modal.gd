class_name SettingsModal
extends CanvasLayer
## Minimalist flat-vector Graphics Settings modal with Low/Medium/High presets
## and individual overrides optimized for mid-range Android devices.

signal about_requested

var _backdrop: ColorRect
var _preset_btns: Dictionary = {}
var _scale_btns: Dictionary = {}
var _msaa_btns: Dictionary = {}
var _glow_btns: Dictionary = {}
var _particle_btns: Dictionary = {}
var _fps_btns: Dictionary = {}
var _fps_counter_toggle: CheckButton

var _active_style: StyleBoxFlat
var _inactive_style: StyleBoxFlat


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_styles()
	_build_ui()
	SettingsManager.settings_changed.connect(_refresh_highlights)
	_refresh_highlights()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close_modal()
		get_viewport().set_input_as_handled()


func open_modal() -> void:
	_refresh_highlights()
	visible = true


func close_modal() -> void:
	visible = false


func _build_styles() -> void:
	_active_style = StyleBoxFlat.new()
	_active_style.bg_color = Color(0.22, 0.70, 0.66, 0.96)
	_active_style.border_color = Color(0.55, 0.96, 0.88, 0.85)
	_active_style.set_border_width_all(1)
	_active_style.set_corner_radius_all(10)

	_inactive_style = StyleBoxFlat.new()
	_inactive_style.bg_color = Color(0.11, 0.16, 0.28, 0.88)
	_inactive_style.border_color = Color(1.0, 1.0, 1.0, 0.14)
	_inactive_style.set_border_width_all(1)
	_inactive_style.set_corner_radius_all(10)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.04, 0.10, 0.68)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.05, 0.08, 0.17, 0.96)
	card_sb.border_color = Color(0.50, 0.86, 0.92, 0.35)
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

	# Header row
	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var title := Label.new()
	title.text = "GRAPHICS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	hdr.add_child(title)

	var about_btn := Button.new()
	about_btn.text = "About"
	about_btn.custom_minimum_size = Vector2(88, 42)
	about_btn.pressed.connect(func():
		close_modal()
		about_requested.emit()
	)
	hdr.add_child(about_btn)

	var done_btn := Button.new()
	done_btn.text = "Done"
	done_btn.custom_minimum_size = Vector2(92, 42)
	done_btn.pressed.connect(close_modal)
	hdr.add_child(done_btn)

	# Preset segmented pills (Low / Medium / High)
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 10)
	vb.add_child(preset_row)
	for p_spec in [
		[SettingsManager.Preset.LOW, "Low"],
		[SettingsManager.Preset.MEDIUM, "Medium"],
		[SettingsManager.Preset.HIGH, "High"],
	]:
		var p_id: int = p_spec[0]
		var btn := _make_pill_btn(str(p_spec[1]), 46)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): SettingsManager.apply_preset(p_id))
		preset_row.add_child(btn)
		_preset_btns[p_id] = btn

	# Individual override rows
	_add_option_row(vb, "3D Scale", [
		["0.65", "65%", func(): SettingsManager.set_render_scale(0.65)],
		["0.80", "80%", func(): SettingsManager.set_render_scale(0.80)],
		["1.00", "100%", func(): SettingsManager.set_render_scale(1.0)],
	], _scale_btns)

	_add_option_row(vb, "MSAA", [
		[Viewport.MSAA_DISABLED, "Off", func(): SettingsManager.set_msaa_mode(Viewport.MSAA_DISABLED)],
		[Viewport.MSAA_2X, "2x", func(): SettingsManager.set_msaa_mode(Viewport.MSAA_2X)],
	], _msaa_btns)

	_add_option_row(vb, "Glow", [
		[SettingsManager.GlowQuality.OFF, "Off", func(): SettingsManager.set_glow_quality(SettingsManager.GlowQuality.OFF)],
		[SettingsManager.GlowQuality.LOW, "Low", func(): SettingsManager.set_glow_quality(SettingsManager.GlowQuality.LOW)],
		[SettingsManager.GlowQuality.ON, "On", func(): SettingsManager.set_glow_quality(SettingsManager.GlowQuality.ON)],
	], _glow_btns)

	_add_option_row(vb, "Particles", [
		["0.35", "35%", func(): SettingsManager.set_particle_density(0.35)],
		["0.65", "65%", func(): SettingsManager.set_particle_density(0.65)],
		["1.00", "100%", func(): SettingsManager.set_particle_density(1.0)],
	], _particle_btns)

	_add_option_row(vb, "Max FPS", [
		[30, "30", func(): SettingsManager.set_target_fps(30)],
		[60, "60", func(): SettingsManager.set_target_fps(60)],
	], _fps_btns)

	# FPS Counter toggle
	var fps_row := HBoxContainer.new()
	vb.add_child(fps_row)
	var fps_lbl := Label.new()
	fps_lbl.text = "FPS Counter"
	fps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_lbl.add_theme_font_size_override("font_size", 15)
	fps_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	fps_row.add_child(fps_lbl)

	_fps_counter_toggle = CheckButton.new()
	_fps_counter_toggle.custom_minimum_size = Vector2(0, 40)
	_fps_counter_toggle.toggled.connect(func(on: bool): SettingsManager.set_show_fps(on))
	fps_row.add_child(_fps_counter_toggle)


func _add_option_row(parent: VBoxContainer, label_txt: String, items: Array, store: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(120, 0)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	row.add_child(lbl)

	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)

	for item in items:
		var key = item[0]
		var btn := _make_pill_btn(str(item[1]), 40)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cb: Callable = item[2]
		btn.pressed.connect(cb)
		hb.add_child(btn)
		store[key] = btn


func _make_pill_btn(txt: String, min_h: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(76, min_h)
	b.add_theme_font_size_override("font_size", 14)
	return b


func _refresh_highlights() -> void:
	_set_group_active(_preset_btns, SettingsManager.current_preset)
	_set_group_active(_scale_btns, "%.2f" % SettingsManager.render_scale)
	_set_group_active(_msaa_btns, SettingsManager.msaa_mode)
	_set_group_active(_glow_btns, SettingsManager.glow_quality)
	_set_group_active(_particle_btns, "%.2f" % SettingsManager.particle_density)
	_set_group_active(_fps_btns, SettingsManager.target_fps)
	if _fps_counter_toggle:
		_fps_counter_toggle.set_pressed_no_signal(SettingsManager.show_fps)


func _set_group_active(group: Dictionary, active_key) -> void:
	for k in group:
		var btn := group[k] as Button
		if btn == null:
			continue
		var is_on: bool = (k == active_key)
		var sb := _active_style if is_on else _inactive_style
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if is_on else Color(0.76, 0.84, 0.94))
