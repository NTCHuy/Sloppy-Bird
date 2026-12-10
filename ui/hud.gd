class_name GameHUD
extends CanvasLayer
## Minimalist Translucent Living Physics HUD (100% hidden throughout Act I),
## Cinema Caption Overlay (Act II+ only), Pause Drawer, and Stage Outcome Modals.

signal retry_requested(from_boss_checkpoint: bool)
signal return_to_title_requested
signal open_chapters_requested
signal launch_next_chapter_requested(planet_id: String)
signal settings_requested

const PlanetsData = preload("res://data/planets.gd")
const StoryActsData = preload("res://data/story_acts.gd")
const ComingSoonArtScript = preload("res://ui/coming_soon_art.gd")

var _act_one_hidden: bool = true
var _can_pause: bool = false

var _hud_root: MarginContainer
var _planet_label: Label
var _score_label: Label
var _hull_container: HBoxContainer
var _progress_bar: ProgressBar
var _boss_label: Label

# Top-right compact numeric physics badges (Act II+ only)
var _gravity_val: Label
var _weight_val: Label
var _pressure_val: Label
var _heat_bar: ProgressBar
var _heat_fill_sb: StyleBoxFlat
var _visor_frame: Control

var _powerup_bar: HBoxContainer
var _moon_hints: Control
var _moon_hint_timer: float = 0.0

# Cinema overlay (Act II+ only)
var _cinema_overlay: Control
var _cinema_subtitle: Label
var _cinema_caption: Label
var _skip_box: Control
var _skip_bar: ProgressBar

# Modal overlays
var _pause_overlay: Control
var _pause_logbook_section: VBoxContainer
var _pause_logbook_list: VBoxContainer
var _ghost_toggle: CheckButton
var _mute_toggle: CheckButton
var _defeat_overlay: Control
var _defeat_title: Label
var _defeat_boss_btn: Button
var _visor_boot_overlay: Control
var _visor_scanline: ColorRect
var _act_one_complete_overlay: Control
var _act_two_unlocked_overlay: Control
var _act_two_complete_overlay: Control
var _act_complete_overlay: Control
var _top_right_pause_overlay: Control
var _fps_badge: PanelContainer
var _fps_label: Label
var _fps_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	set_act_one_mode(true)
	set_hud_visible(false)
	hide_cinema_overlay()
	_pause_overlay.visible = false
	_defeat_overlay.visible = false
	_visor_boot_overlay.visible = false
	_act_one_complete_overlay.visible = false
	_act_two_unlocked_overlay.visible = false
	_act_two_complete_overlay.visible = false
	_act_complete_overlay.visible = false
	_top_right_pause_overlay.visible = false
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _process(delta: float) -> void:
	if _fps_badge and _fps_badge.visible:
		_fps_timer += delta
		if _fps_timer >= 0.25:
			_fps_timer = 0.0
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _moon_hints and _moon_hints.visible and _moon_hint_timer > 0.0:
		_moon_hint_timer -= delta
		if _moon_hint_timer <= 1.2:
			_moon_hints.modulate.a = clampf(_moon_hint_timer / 1.2, 0.0, 1.0)
		if _moon_hint_timer <= 0.0:
			_moon_hints.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _can_pause and not _defeat_overlay.visible and not _act_one_complete_overlay.visible and not _act_two_complete_overlay.visible and not _act_complete_overlay.visible:
		toggle_pause()


func set_act_one_mode(is_act_one: bool) -> void:
	_act_one_hidden = is_act_one
	if is_act_one:
		_hud_root.visible = false
		if _visor_frame:
			_visor_frame.visible = false
		_moon_hints.visible = false
		_cinema_overlay.visible = false


func set_gameplay_pausable(pausable: bool) -> void:
	_can_pause = pausable
	if _top_right_pause_overlay:
		_top_right_pause_overlay.visible = pausable


func _on_settings_changed() -> void:
	if _fps_badge:
		_fps_badge.visible = SettingsManager.show_fps


func set_hud_visible(vis: bool) -> void:
	if _act_one_hidden:
		_hud_root.visible = false
		if _visor_frame:
			_visor_frame.visible = false
		_moon_hints.visible = false
		return
	_hud_root.visible = vis
	if _visor_frame:
		_visor_frame.visible = vis
	if not vis:
		_moon_hints.visible = false


func show_moon_hints_if_needed(is_airless: bool) -> void:
	if _act_one_hidden:
		_moon_hints.visible = false
		return
	if is_airless:
		_moon_hints.visible = true
		_moon_hints.modulate.a = 0.9
		_moon_hint_timer = 5.0
	else:
		_moon_hints.visible = false


func update_telemetry(t: Dictionary) -> void:
	if _act_one_hidden:
		return
	_planet_label.text = str(t.get("planet_name", "Earth")).to_upper()
	var g := float(t.get("gravity", 9.81))
	var w := float(t.get("weight_kg", 10.0))
	var p := float(t.get("pressure_atm", 1.0))
	var h := float(t.get("heat", 0.0))

	_gravity_val.text = "%.2f m/s²" % g
	_weight_val.text = "%.1f kg" % w
	_pressure_val.text = "0 atm" if p < 0.0005 else ("%.3f atm" % p if p < 0.1 else "%.1f atm" % p)
	var clamped_h := clampf(h, 0.0, 1.0)
	_heat_bar.value = clamped_h * 100.0
	if _heat_fill_sb:
		if clamped_h < 0.35:
			_heat_fill_sb.bg_color = Color(0.32, 0.88, 1.0)
		elif clamped_h < 0.72:
			_heat_fill_sb.bg_color = Color(1.0, 0.74, 0.24)
		else:
			_heat_fill_sb.bg_color = Color(1.0, 0.28, 0.20)


func update_hull(current: int, max_h: int) -> void:
	if _act_one_hidden:
		return
	for child in _hull_container.get_children():
		child.queue_free()
	for i in range(max_h):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(18, 10)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(5)
		sb.bg_color = Color(1.0, 0.88, 0.52, 0.96) if i < current else Color(1.0, 1.0, 1.0, 0.18)
		pip.add_theme_stylebox_override("panel", sb)
		_hull_container.add_child(pip)


func update_score(val: int) -> void:
	if _act_one_hidden:
		return
	_score_label.text = "%d" % val


func update_stage_progress(progress: float, in_boss: bool, boss_name: String, boss_phase: int, boss_progress: float) -> void:
	if _act_one_hidden:
		return
	if in_boss:
		_boss_label.visible = true
		_boss_label.text = "%s · P%d" % [boss_name.to_upper(), boss_phase]
		_progress_bar.value = clampf(boss_progress * 100.0, 0.0, 100.0)
	else:
		_boss_label.visible = false
		_progress_bar.value = clampf(progress * 100.0, 0.0, 100.0)


func update_powerups(timers: Dictionary) -> void:
	if _act_one_hidden:
		return
	for child in _powerup_bar.get_children():
		child.queue_free()
	var specs := [
		["aerogel_shield", "SHIELD", Color(0.42, 0.92, 1.0)],
		["gyro_stabilizer", "GYRO", Color(1.0, 0.86, 0.34)],
		["ion_boost", "ION", Color(0.84, 0.56, 1.0)],
	]
	for spec in specs:
		var rem: float = float(timers.get(spec[0], 0.0))
		if rem > 0.05:
			var pill := _make_pill_panel(Color(0.06, 0.10, 0.18, 0.72), spec[2])
			var lbl := Label.new()
			lbl.text = "%s %.0fs" % [spec[1], ceilf(rem)]
			lbl.add_theme_font_size_override("font_size", 13)
			lbl.add_theme_color_override("font_color", spec[2])
			pill.add_child(lbl)
			_powerup_bar.add_child(pill)


func show_cinema_overlay(caption: String, subtitle: String, skippable: bool) -> void:
	if _act_one_hidden:
		_cinema_overlay.visible = false
		return
	_cinema_overlay.visible = true
	_cinema_subtitle.text = subtitle
	_cinema_caption.text = caption
	_skip_box.visible = skippable
	_skip_bar.value = 0.0


func update_skip_progress(p: float) -> void:
	_skip_bar.value = clampf(p * 100.0, 0.0, 100.0)


func hide_cinema_overlay() -> void:
	_cinema_overlay.visible = false


func show_defeat(at_boss_checkpoint: bool) -> void:
	_defeat_title.text = "TRY AGAIN" if _act_one_hidden else "HULL DEPLETED"
	_defeat_overlay.visible = true
	_defeat_boss_btn.visible = at_boss_checkpoint and not _act_one_hidden


func hide_defeat() -> void:
	_defeat_overlay.visible = false


func show_act_one_complete() -> void:
	_act_one_complete_overlay.visible = true


func hide_act_one_complete() -> void:
	_act_one_complete_overlay.visible = false


func show_act_two_unlocked() -> void:
	_act_two_unlocked_overlay.visible = true


func hide_act_two_unlocked() -> void:
	_act_two_unlocked_overlay.visible = false


func show_act_two_complete() -> void:
	_act_two_complete_overlay.visible = true


func hide_act_two_complete() -> void:
	_act_two_complete_overlay.visible = false


func play_visor_boot_animation(telemetry: Dictionary) -> void:
	## Diegetic Visor Reveal: powers on the Living Physics HUD for the very first time!
	_act_one_hidden = false
	update_telemetry(telemetry)
	update_hull(3, 3)
	update_score(0)
	update_stage_progress(1.0, false, "", 0, 0.0)
	_hud_root.visible = true
	_hud_root.modulate.a = 0.0
	_visor_boot_overlay.visible = true
	_visor_boot_overlay.modulate.a = 0.92
	_visor_scanline.position.y = 0.0

	var vp_h := get_viewport().get_visible_rect().size.y
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_hud_root, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_visor_scanline, "position:y", vp_h, 0.95).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_visor_boot_overlay, "modulate:a", 0.0, 1.35).set_delay(0.35)
	tw.chain().tween_callback(func(): _visor_boot_overlay.visible = false)


func show_act_three_complete() -> void:
	_act_complete_overlay.visible = true


func hide_act_three_complete() -> void:
	_act_complete_overlay.visible = false


func toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	_pause_overlay.visible = paused
	if paused:
		_ghost_toggle.visible = not _act_one_hidden
		_pause_logbook_section.visible = not _act_one_hidden
		_ghost_toggle.button_pressed = GameState.ghost_arc_enabled
		_mute_toggle.button_pressed = GameState.audio_muted
		if not _act_one_hidden:
			_populate_logbook_drawer()


func _populate_logbook_drawer() -> void:
	for c in _pause_logbook_list.get_children():
		c.queue_free()
	for pid in PlanetsData.PLAYABLE_ORDER:
		var p := PlanetsData.get_planet(pid)
		var unlocked := GameState.unlocked_logbook.has(pid)
		var card := _make_pill_panel(Color(0.08, 0.11, 0.20, 0.85), Color(1.0, 1.0, 1.0, 0.15))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)

		var title := Label.new()
		title.add_theme_font_size_override("font_size", 14)
		if unlocked:
			var lb: Dictionary = p.get("logbook", {})
			title.text = "%s — %s" % [str(p["name"]), str(lb.get("headline", ""))]
			title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
			vb.add_child(title)
			var fact := Label.new()
			fact.text = "%s %s" % [str(lb.get("weight_note", "")), str(lb.get("physics_fact", ""))]
			fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fact.add_theme_font_size_override("font_size", 12)
			fact.add_theme_color_override("font_color", Color(0.84, 0.88, 0.95))
			vb.add_child(fact)
		else:
			title.text = "%s — Locked" % str(p["name"])
			title.add_theme_color_override("font_color", Color(0.55, 0.60, 0.70))
			vb.add_child(title)
		_pause_logbook_list.add_child(card)


func _build_ui() -> void:
	# 1. Active Gameplay Minimalist Diegetic IASA Visor Telemetry Strip (Act II+ only)
	_visor_frame = Control.new()
	_visor_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_frame.visible = false
	add_child(_visor_frame)

	var top_visor_line := ColorRect.new()
	top_visor_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_visor_line.offset_left = 24
	top_visor_line.offset_right = -24
	top_visor_line.offset_top = 8
	top_visor_line.offset_bottom = 10
	top_visor_line.color = Color(0.36, 0.88, 1.0, 0.24)
	top_visor_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_frame.add_child(top_visor_line)

	_hud_root = MarginContainer.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_theme_constant_override("margin_left", 24)
	_hud_root.add_theme_constant_override("margin_right", 84)
	_hud_root.add_theme_constant_override("margin_top", 18)
	_hud_root.add_theme_constant_override("margin_bottom", 18)
	add_child(_hud_root)

	var main_vb := VBoxContainer.new()
	main_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(main_vb)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 12)
	main_vb.add_child(top_row)

	var left_pill := _make_pill_panel(Color(0.04, 0.09, 0.18, 0.64), Color(0.36, 0.88, 1.0, 0.36))
	top_row.add_child(left_pill)
	var left_hb := HBoxContainer.new()
	left_hb.add_theme_constant_override("separation", 12)
	left_pill.add_child(left_hb)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 4)
	left_hb.add_child(info_vb)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	info_vb.add_child(name_row)

	_planet_label = Label.new()
	_planet_label.text = "EARTH"
	_planet_label.add_theme_font_size_override("font_size", 15)
	_planet_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
	name_row.add_child(_planet_label)

	_hull_container = HBoxContainer.new()
	_hull_container.add_theme_constant_override("separation", 5)
	_hull_container.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_hull_container)

	_score_label = Label.new()
	_score_label.text = "0"
	_score_label.add_theme_font_size_override("font_size", 14)
	_score_label.add_theme_color_override("font_color", Color(0.80, 0.88, 1.0))
	name_row.add_child(_score_label)

	_boss_label = Label.new()
	_boss_label.visible = false
	_boss_label.add_theme_font_size_override("font_size", 11)
	_boss_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	info_vb.add_child(_boss_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(180, 6)
	_progress_bar.show_percentage = false
	info_vb.add_child(_progress_bar)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(spacer)

	var right_pill := _make_pill_panel(Color(0.04, 0.09, 0.18, 0.64), Color(0.36, 0.88, 1.0, 0.36))
	right_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(right_pill)
	var tel_hb := HBoxContainer.new()
	tel_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel_hb.add_theme_constant_override("separation", 14)
	right_pill.add_child(tel_hb)

	_gravity_val = _add_telemetry_cell(tel_hb, "GRAVITY", "9.81 m/s²")
	_weight_val = _add_telemetry_cell(tel_hb, "WEIGHT (10kg)", "10.0 kg")
	_pressure_val = _add_telemetry_cell(tel_hb, "PRESSURE", "1.0 atm")

	var heat_vb := VBoxContainer.new()
	heat_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat_vb.add_theme_constant_override("separation", 4)
	tel_hb.add_child(heat_vb)
	var heat_lbl := Label.new()
	heat_lbl.text = "HEAT"
	heat_lbl.add_theme_font_size_override("font_size", 10)
	heat_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88))
	heat_vb.add_child(heat_lbl)
	_heat_bar = ProgressBar.new()
	_heat_bar.custom_minimum_size = Vector2(74, 10)
	_heat_bar.show_percentage = false
	var heat_bg_sb := StyleBoxFlat.new()
	heat_bg_sb.bg_color = Color(0.08, 0.14, 0.24, 0.85)
	heat_bg_sb.set_corner_radius_all(4)
	_heat_fill_sb = StyleBoxFlat.new()
	_heat_fill_sb.bg_color = Color(0.32, 0.88, 1.0)
	_heat_fill_sb.set_corner_radius_all(4)
	_heat_bar.add_theme_stylebox_override("background", heat_bg_sb)
	_heat_bar.add_theme_stylebox_override("fill", _heat_fill_sb)
	heat_vb.add_child(_heat_bar)

	_powerup_bar = HBoxContainer.new()
	_powerup_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_powerup_bar.add_theme_constant_override("separation", 8)
	main_vb.add_child(_powerup_bar)

	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(bottom_spacer)

	_moon_hints = HBoxContainer.new()
	_moon_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon_hints.visible = false
	main_vb.add_child(_moon_hints)

	var left_hint := _make_pill_panel(Color(0.05, 0.08, 0.16, 0.55), Color(0.75, 0.88, 1.0, 0.3))
	left_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lh_lbl := Label.new()
	lh_lbl.text = "LEFT: RCS BRAKE"
	lh_lbl.add_theme_font_size_override("font_size", 12)
	left_hint.add_child(lh_lbl)
	_moon_hints.add_child(left_hint)

	var mid_sp := Control.new()
	mid_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon_hints.add_child(mid_sp)

	var right_hint := _make_pill_panel(Color(0.05, 0.08, 0.16, 0.55), Color(1.0, 0.88, 0.55, 0.35))
	right_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rh_lbl := Label.new()
	rh_lbl.text = "RIGHT: RCS THRUST"
	rh_lbl.add_theme_font_size_override("font_size", 12)
	right_hint.add_child(rh_lbl)
	_moon_hints.add_child(right_hint)

	# 2. Cinema Caption & Hold-to-Skip Overlay (Act II+ only)
	_cinema_overlay = MarginContainer.new()
	_cinema_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_overlay.add_theme_constant_override("margin_left", 42)
	_cinema_overlay.add_theme_constant_override("margin_right", 96)
	_cinema_overlay.add_theme_constant_override("margin_top", 26)
	_cinema_overlay.add_theme_constant_override("margin_bottom", 34)
	add_child(_cinema_overlay)

	var cin_vb := VBoxContainer.new()
	cin_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_overlay.add_child(cin_vb)

	var skip_row := HBoxContainer.new()
	skip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cin_vb.add_child(skip_row)
	var skip_sp := Control.new()
	skip_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_row.add_child(skip_sp)

	_skip_box = _make_pill_panel(Color(0.04, 0.06, 0.12, 0.65), Color(1.0, 1.0, 1.0, 0.25))
	_skip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_row.add_child(_skip_box)
	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 4)
	_skip_box.add_child(sb_vb)
	var sk_lbl := Label.new()
	sk_lbl.text = "HOLD TO SKIP"
	sk_lbl.add_theme_font_size_override("font_size", 11)
	sk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sb_vb.add_child(sk_lbl)
	_skip_bar = ProgressBar.new()
	_skip_bar.custom_minimum_size = Vector2(96, 5)
	_skip_bar.show_percentage = false
	sb_vb.add_child(_skip_bar)

	var cin_sp := Control.new()
	cin_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cin_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cin_vb.add_child(cin_sp)

	var cap_pill := _make_pill_panel(Color(0.04, 0.06, 0.14, 0.68), Color(1.0, 0.90, 0.68, 0.24))
	cap_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cin_vb.add_child(cap_pill)
	var cap_vb := VBoxContainer.new()
	cap_vb.add_theme_constant_override("separation", 4)
	cap_pill.add_child(cap_vb)

	_cinema_subtitle = Label.new()
	_cinema_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinema_subtitle.add_theme_font_size_override("font_size", 12)
	_cinema_subtitle.add_theme_color_override("font_color", Color(1.0, 0.86, 0.56))
	cap_vb.add_child(_cinema_subtitle)

	_cinema_caption = Label.new()
	_cinema_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinema_caption.add_theme_font_size_override("font_size", 18)
	_cinema_caption.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	cap_vb.add_child(_cinema_caption)

	# 3. Minimalist Pause Overlay
	_pause_overlay = _build_modal_backdrop()
	add_child(_pause_overlay)
	var pause_card := _make_pill_panel(Color(0.06, 0.09, 0.18, 0.95), Color(1.0, 0.90, 0.68, 0.30))
	pause_card.custom_minimum_size = Vector2(460, 200)
	(_pause_overlay.get_meta("center") as CenterContainer).add_child(pause_card)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 14)
	pause_card.add_child(pvb)

	var ptitle := Label.new()
	ptitle.text = "PAUSED"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 22)
	ptitle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	pvb.add_child(ptitle)

	var toggles_row := HBoxContainer.new()
	toggles_row.alignment = BoxContainer.ALIGNMENT_CENTER
	toggles_row.add_theme_constant_override("separation", 20)
	pvb.add_child(toggles_row)

	_ghost_toggle = CheckButton.new()
	_ghost_toggle.text = "Ghost Arc"
	_ghost_toggle.toggled.connect(func(on: bool): GameState.set_ghost_arc(on))
	toggles_row.add_child(_ghost_toggle)

	_mute_toggle = CheckButton.new()
	_mute_toggle.text = "Mute Audio"
	_mute_toggle.toggled.connect(func(on: bool): GameState.set_audio_muted(on))
	toggles_row.add_child(_mute_toggle)

	_pause_logbook_section = VBoxContainer.new()
	_pause_logbook_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_logbook_section.add_theme_constant_override("separation", 6)
	pvb.add_child(_pause_logbook_section)

	var lb_hdr := Label.new()
	lb_hdr.text = "FIELD LOGBOOK"
	lb_hdr.add_theme_font_size_override("font_size", 13)
	lb_hdr.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	_pause_logbook_section.add_child(lb_hdr)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 210)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_logbook_section.add_child(scroll)
	_pause_logbook_list = VBoxContainer.new()
	_pause_logbook_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_logbook_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_pause_logbook_list)

	var pbtns := HBoxContainer.new()
	pbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	pbtns.add_theme_constant_override("separation", 12)
	pvb.add_child(pbtns)

	var resume_btn := _make_action_button("Resume")
	resume_btn.pressed.connect(toggle_pause)
	pbtns.add_child(resume_btn)

	var restart_btn := _make_action_button("Restart")
	restart_btn.pressed.connect(func():
		toggle_pause()
		retry_requested.emit(false)
	)
	pbtns.add_child(restart_btn)

	var gfx_btn := _make_action_button("Graphics")
	gfx_btn.pressed.connect(func(): settings_requested.emit())
	pbtns.add_child(gfx_btn)

	var title_btn := _make_action_button("Title")
	title_btn.pressed.connect(func():
		toggle_pause()
		return_to_title_requested.emit()
	)
	pbtns.add_child(title_btn)

	# 4. Defeat Modal
	_defeat_overlay = _build_modal_backdrop()
	add_child(_defeat_overlay)
	var dcard := _make_pill_panel(Color(0.08, 0.09, 0.17, 0.94), Color(1.0, 0.72, 0.45, 0.45))
	dcard.custom_minimum_size = Vector2(340, 190)
	(_defeat_overlay.get_meta("center") as CenterContainer).add_child(dcard)
	var dvb := VBoxContainer.new()
	dvb.alignment = BoxContainer.ALIGNMENT_CENTER
	dvb.add_theme_constant_override("separation", 12)
	dcard.add_child(dvb)

	_defeat_title = Label.new()
	_defeat_title.text = "TRY AGAIN"
	_defeat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat_title.add_theme_font_size_override("font_size", 22)
	_defeat_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.68))
	dvb.add_child(_defeat_title)

	_defeat_boss_btn = _make_action_button("Retry Boss")
	_defeat_boss_btn.pressed.connect(func():
		hide_defeat()
		retry_requested.emit(true)
	)
	dvb.add_child(_defeat_boss_btn)

	var retry_stage_btn := _make_action_button("Fly Again")
	retry_stage_btn.pressed.connect(func():
		hide_defeat()
		retry_requested.emit(false)
	)
	dvb.add_child(retry_stage_btn)

	var back_title_btn := _make_action_button("Title")
	back_title_btn.pressed.connect(func():
		hide_defeat()
		return_to_title_requested.emit()
	)
	dvb.add_child(back_title_btn)

	# 5. Act I Chapter 1 Complete Modal (Minimalist)
	_act_one_complete_overlay = _build_modal_backdrop()
	add_child(_act_one_complete_overlay)
	var c1_card := _make_pill_panel(Color(0.06, 0.11, 0.20, 0.94), Color(0.45, 0.88, 0.76, 0.55))
	c1_card.custom_minimum_size = Vector2(440, 190)
	(_act_one_complete_overlay.get_meta("center") as CenterContainer).add_child(c1_card)
	var c1_vb := VBoxContainer.new()
	c1_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	c1_vb.add_theme_constant_override("separation", 14)
	c1_card.add_child(c1_vb)

	var c1_lbl := Label.new()
	c1_lbl.text = "COASTAL CLIFFS COMPLETE"
	c1_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c1_lbl.add_theme_font_size_override("font_size", 20)
	c1_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	c1_vb.add_child(c1_lbl)

	var c1_btns := HBoxContainer.new()
	c1_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	c1_btns.add_theme_constant_override("separation", 10)
	c1_vb.add_child(c1_btns)

	var c1_next := _make_action_button("Continue")
	c1_next.pressed.connect(func():
		hide_act_one_complete()
		launch_next_chapter_requested.emit("earth_gale")
	)
	c1_btns.add_child(c1_next)

	var c1_again := _make_action_button("Fly Again")
	c1_again.pressed.connect(func():
		hide_act_one_complete()
		retry_requested.emit(false)
	)
	c1_btns.add_child(c1_again)

	var c1_chap := _make_action_button("Chapters")
	c1_chap.pressed.connect(func():
		hide_act_one_complete()
		open_chapters_requested.emit()
	)
	c1_btns.add_child(c1_chap)

	# 5b. Diegetic Visor Boot-Up Scanline Overlay
	_visor_boot_overlay = Control.new()
	_visor_boot_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor_boot_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_boot_overlay.visible = false
	add_child(_visor_boot_overlay)

	var vframe := ColorRect.new()
	vframe.set_anchors_preset(Control.PRESET_FULL_RECT)
	vframe.color = Color(0.24, 0.85, 1.0, 0.14)
	vframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_boot_overlay.add_child(vframe)

	_visor_scanline = ColorRect.new()
	_visor_scanline.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_visor_scanline.custom_minimum_size = Vector2(0, 6)
	_visor_scanline.color = Color(0.55, 0.96, 1.0, 0.85)
	_visor_scanline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_boot_overlay.add_child(_visor_scanline)

	# 5c. Act II Unlocked Modal (after IASA Suiting Up)
	_act_two_unlocked_overlay = _build_modal_backdrop()
	add_child(_act_two_unlocked_overlay)
	var a2_card := _make_pill_panel(Color(0.05, 0.10, 0.20, 0.95), Color(0.98, 0.78, 0.26, 0.65))
	a2_card.custom_minimum_size = Vector2(440, 200)
	(_act_two_unlocked_overlay.get_meta("center") as CenterContainer).add_child(a2_card)
	var a2_vb := VBoxContainer.new()
	a2_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	a2_vb.add_theme_constant_override("separation", 14)
	a2_card.add_child(a2_vb)

	var a2_lbl := Label.new()
	a2_lbl.text = "ACT II UNLOCKED"
	a2_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	a2_lbl.add_theme_font_size_override("font_size", 22)
	a2_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	a2_vb.add_child(a2_lbl)

	var a2_btns := HBoxContainer.new()
	a2_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	a2_btns.add_theme_constant_override("separation", 10)
	a2_vb.add_child(a2_btns)

	var a2_moon := _make_action_button("Launch Moon")
	a2_moon.pressed.connect(func():
		hide_act_two_unlocked()
		launch_next_chapter_requested.emit("moon")
	)
	a2_btns.add_child(a2_moon)

	var a2_chap := _make_action_button("Chapters")
	a2_chap.pressed.connect(func():
		hide_act_two_unlocked()
		open_chapters_requested.emit()
	)
	a2_btns.add_child(a2_chap)

	var a2_title := _make_action_button("Title")
	a2_title.pressed.connect(func():
		hide_act_two_unlocked()
		return_to_title_requested.emit()
	)
	a2_btns.add_child(a2_title)

	# 5b. Act II Complete Modal (Venus Cleared while Act III is locked)
	_act_two_complete_overlay = _build_modal_backdrop()
	add_child(_act_two_complete_overlay)
	var a2c_card := _make_pill_panel(Color(0.06, 0.09, 0.18, 0.96), Color(0.96, 0.72, 0.40, 0.48))
	a2c_card.custom_minimum_size = Vector2(400, 0)
	(_act_two_complete_overlay.get_meta("center") as CenterContainer).add_child(a2c_card)
	var a2c_vb := VBoxContainer.new()
	a2c_vb.add_theme_constant_override("separation", 16)
	a2c_card.add_child(a2c_vb)

	var a2c_lbl := Label.new()
	a2c_lbl.text = "ACT II COMPLETE"
	a2c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	a2c_lbl.add_theme_font_size_override("font_size", 22)
	a2c_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
	a2c_vb.add_child(a2c_lbl)

	var a2c_btns := HBoxContainer.new()
	a2c_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	a2c_btns.add_theme_constant_override("separation", 10)
	a2c_vb.add_child(a2c_btns)

	var a2c_chap := _make_action_button("Chapters")
	a2c_chap.pressed.connect(func():
		hide_act_two_complete()
		open_chapters_requested.emit()
	)
	a2c_btns.add_child(a2c_chap)

	var a2c_title := _make_action_button("Title")
	a2c_title.pressed.connect(func():
		hide_act_two_complete()
		return_to_title_requested.emit()
	)
	a2c_btns.add_child(a2c_title)

	# 6. Act III Finale -> Coming Soon Roadmap (Debug Unlock Path)
	_act_complete_overlay = _build_modal_backdrop()
	add_child(_act_complete_overlay)
	var acard := _make_pill_panel(Color(0.05, 0.07, 0.16, 0.96), Color(0.58, 0.84, 1.0, 0.4))
	acard.custom_minimum_size = Vector2(640, 420)
	(_act_complete_overlay.get_meta("center") as CenterContainer).add_child(acard)
	var avb := VBoxContainer.new()
	avb.add_theme_constant_override("separation", 12)
	acard.add_child(avb)

	var atitle := Label.new()
	atitle.text = "SOLAR SYSTEM CROSSED"
	atitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atitle.add_theme_font_size_override("font_size", 20)
	atitle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	avb.add_child(atitle)

	for act in StoryActsData.get_coming_soon_acts():
		if str(act.get("status", "")) != "coming_soon":
			continue
		var row_card := _make_pill_panel(Color(0.08, 0.10, 0.22, 0.92), act.get("accent_color", Color.CYAN))
		avb.add_child(row_card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		row_card.add_child(hb)

		var art := ComingSoonArtScript.new()
		art.icon_type = str(act.get("icon_type", "kuiper_silhouette"))
		hb.add_child(art)

		var tvb := VBoxContainer.new()
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.add_theme_constant_override("separation", 4)
		hb.add_child(tvb)

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 10)
		tvb.add_child(hdr)

		var tlbl := Label.new()
		tlbl.text = "%s — %s" % [str(act["roman"]), str(act["title"])]
		tlbl.add_theme_font_size_override("font_size", 15)
		hdr.add_child(tlbl)

		var badge := Label.new()
		badge.text = "COMING SOON"
		badge.add_theme_font_size_override("font_size", 11)
		badge.add_theme_color_override("font_color", act.get("accent_color", Color.CYAN))
		hdr.add_child(badge)

	var done_btn := _make_action_button("Title")
	done_btn.pressed.connect(func():
		hide_act_three_complete()
		return_to_title_requested.emit()
	)
	avb.add_child(done_btn)

	# 7. Safe-Area Top-Right Pause Button (visible during gameplay & cutscenes, even in Act I)
	_top_right_pause_overlay = MarginContainer.new()
	_top_right_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top_right_pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_pause_overlay.add_theme_constant_override("margin_left", 24)
	_top_right_pause_overlay.add_theme_constant_override("margin_right", 24)
	_top_right_pause_overlay.add_theme_constant_override("margin_top", 18)
	_top_right_pause_overlay.add_theme_constant_override("margin_bottom", 18)
	_top_right_pause_overlay.visible = false
	add_child(_top_right_pause_overlay)

	var tr_ctrl := Control.new()
	tr_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_pause_overlay.add_child(tr_ctrl)

	var top_pause := Button.new()
	top_pause.text = "II"
	top_pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_pause.offset_left = -48
	top_pause.offset_top = 0
	top_pause.offset_right = 0
	top_pause.offset_bottom = 48
	top_pause.custom_minimum_size = Vector2(48, 48)
	top_pause.pressed.connect(toggle_pause)
	var tp_sb := StyleBoxFlat.new()
	tp_sb.bg_color = Color(0.05, 0.08, 0.16, 0.62)
	tp_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	tp_sb.set_border_width_all(1)
	tp_sb.set_corner_radius_all(12)
	top_pause.add_theme_stylebox_override("normal", tp_sb)
	top_pause.add_theme_stylebox_override("hover", tp_sb)
	top_pause.add_theme_stylebox_override("pressed", tp_sb)
	tr_ctrl.add_child(top_pause)

	# 8. Optional Compact FPS Counter Badge (Bottom-Left Safe Area)
	var fps_margin := MarginContainer.new()
	fps_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	fps_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_margin.add_theme_constant_override("margin_left", 24)
	fps_margin.add_theme_constant_override("margin_bottom", 18)
	add_child(fps_margin)

	var fps_ctrl := Control.new()
	fps_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_margin.add_child(fps_ctrl)

	_fps_badge = _make_pill_panel(Color(0.05, 0.08, 0.16, 0.65), Color(0.45, 0.90, 0.85, 0.35))
	_fps_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_fps_badge.offset_top = -34
	_fps_badge.offset_bottom = 0
	_fps_badge.offset_right = 88
	_fps_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_badge.visible = false
	fps_ctrl.add_child(_fps_badge)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.add_theme_font_size_override("font_size", 12)
	_fps_label.add_theme_color_override("font_color", Color(0.75, 0.96, 0.92))
	_fps_badge.add_child(_fps_label)


func _add_telemetry_cell(parent: HBoxContainer, label_txt: String, initial: String) -> Label:
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	parent.add_child(vb)
	var top := Label.new()
	top.text = label_txt
	top.add_theme_font_size_override("font_size", 10)
	top.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88))
	vb.add_child(top)
	var val := Label.new()
	val.text = initial
	val.add_theme_font_size_override("font_size", 14)
	val.add_theme_color_override("font_color", Color(0.98, 0.97, 0.92))
	vb.add_child(val)
	return val


func _make_pill_panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_action_button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(130, 44)
	return b


func _build_modal_backdrop() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	root.set_meta("center", cc)
	return root
