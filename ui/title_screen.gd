class_name TitleScreen
extends CanvasLayer
## Minimalist Flat-Vector Title Screen & Strict Act I Chapter Select.
## Only Chapter 1 (Earth: Coastal Cliffs) is unlocked by default.
## Chapters 2–8 and Acts IV–Final render as locked COMING SOON cards
## unless the hidden F12 debug unlock toggle is pressed.

signal play_story_requested
signal freeplay_requested
signal continue_story_requested
signal chapter_launch_requested(planet_id: String, mode: GameState.LaunchMode)
signal settings_requested
signal about_requested


class _GearIcon extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.95, 0.97, 1.0, 0.92)
		for i in range(8):
			var a := float(i) * (TAU / 8.0)
			var p0 := c + Vector2(cos(a), sin(a)) * 8.0
			var p1 := c + Vector2(cos(a), sin(a)) * 12.5
			draw_line(p0, p1, col, 3.6, true)
		draw_arc(c, 8.2, 0.0, TAU, 24, col, 3.2, true)
		draw_circle(c, 3.2, Color(0.05, 0.08, 0.16, 0.95))

const PlanetsData = preload("res://data/planets.gd")
const StoryActsData = preload("res://data/story_acts.gd")
const ComingSoonArtScript = preload("res://ui/coming_soon_art.gd")

var _landing_root: Control
var _continue_btn: Button
var _freeplay_btn: Button
var _logbook_btn: Button
var _chapters_modal: Control
var _chapters_header_tag: Label
var _chapters_list: VBoxContainer
var _logbook_modal: Control
var _logbook_list: VBoxContainer


func _ready() -> void:
	_build_ui()
	GameState.debug_unlock_changed.connect(_on_debug_unlock_changed)
	GameState.act_two_unlocked_changed.connect(_on_debug_unlock_changed)
	GameState.act_four_preview_unlocked_changed.connect(_on_debug_unlock_changed)
	GameState.high_scores_changed.connect(refresh)
	refresh()


func _on_debug_unlock_changed(_unlocked: bool) -> void:
	refresh()


func refresh() -> void:
	if _continue_btn:
		_continue_btn.visible = GameState.has_saved_story()
	if _freeplay_btn:
		var fp_hi := GameState.get_high_score("freeplay_earth")
		_freeplay_btn.text = "FREEPLAY MODE · HI %d" % fp_hi if fp_hi > 0 else "FREEPLAY MODE"
	if _logbook_btn:
		_logbook_btn.visible = true
	if _chapters_header_tag:
		_chapters_header_tag.visible = GameState.debug_unlock_all
	_rebuild_chapters()
	_rebuild_logbook()


func open_chapters() -> void:
	visible = true
	refresh()
	_landing_root.visible = false
	_logbook_modal.visible = false
	_chapters_modal.visible = true


func show_landing() -> void:
	visible = true
	refresh()
	_landing_root.visible = true
	_chapters_modal.visible = false
	_logbook_modal.visible = false


func _build_ui() -> void:
	_landing_root = MarginContainer.new()
	_landing_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_landing_root.add_theme_constant_override("margin_left", 48)
	_landing_root.add_theme_constant_override("margin_right", 48)
	_landing_root.add_theme_constant_override("margin_top", 44)
	_landing_root.add_theme_constant_override("margin_bottom", 44)
	add_child(_landing_root)

	var lvb := VBoxContainer.new()
	lvb.alignment = BoxContainer.ALIGNMENT_CENTER
	lvb.add_theme_constant_override("separation", 18)
	_landing_root.add_child(lvb)

	# Sleek Top-Right Gear Icon Button (safe-area aligned)
	var gear_wrap := Control.new()
	gear_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_landing_root.add_child(gear_wrap)

	var gear_btn := Button.new()
	gear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear_btn.offset_left = -48
	gear_btn.offset_top = 0
	gear_btn.offset_right = 0
	gear_btn.offset_bottom = 48
	gear_btn.custom_minimum_size = Vector2(48, 48)
	gear_btn.pressed.connect(func(): settings_requested.emit())
	var gear_sb := StyleBoxFlat.new()
	gear_sb.bg_color = Color(0.06, 0.10, 0.20, 0.62)
	gear_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	gear_sb.set_border_width_all(1)
	gear_sb.set_corner_radius_all(12)
	gear_btn.add_theme_stylebox_override("normal", gear_sb)
	gear_btn.add_theme_stylebox_override("hover", gear_sb)
	gear_btn.add_theme_stylebox_override("pressed", gear_sb)
	gear_wrap.add_child(gear_btn)

	var g_icon := _GearIcon.new()
	g_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	g_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_btn.add_child(g_icon)

	var title := Label.new()
	title.text = "SLOPPY BIRD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	lvb.add_child(title)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	lvb.add_child(sp)

	var btn_col := VBoxContainer.new()
	btn_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_col.add_theme_constant_override("separation", 12)
	lvb.add_child(btn_col)

	_continue_btn = _make_menu_button("Continue", true)
	_continue_btn.pressed.connect(func(): continue_story_requested.emit())
	btn_col.add_child(_continue_btn)

	var play_btn := _make_menu_button("STORY MODE", true)
	play_btn.pressed.connect(func(): play_story_requested.emit())
	btn_col.add_child(play_btn)

	_freeplay_btn = _make_menu_button("FREEPLAY MODE", true)
	_freeplay_btn.pressed.connect(func(): freeplay_requested.emit())
	btn_col.add_child(_freeplay_btn)

	var chap_btn := _make_menu_button("Chapters", false)
	chap_btn.pressed.connect(open_chapters)
	btn_col.add_child(chap_btn)

	_logbook_btn = _make_menu_button("Field Logbook", false)
	_logbook_btn.pressed.connect(func():
		_rebuild_logbook()
		_landing_root.visible = false
		_logbook_modal.visible = true
	)
	btn_col.add_child(_logbook_btn)

	var about_btn := _make_menu_button("About", false)
	about_btn.pressed.connect(func(): about_requested.emit())
	btn_col.add_child(about_btn)

	# Chapters Modal
	_chapters_modal = _build_overlay_shell("CHAPTERS", func(): show_landing())
	add_child(_chapters_modal)
	_chapters_list = _chapters_modal.get_meta("list_container") as VBoxContainer
	_chapters_header_tag = _chapters_modal.get_meta("header_tag") as Label

	# Field Logbook Modal (F12 debug / Act II+ only)
	_logbook_modal = _build_overlay_shell("FIELD LOGBOOK", func(): show_landing())
	add_child(_logbook_modal)
	_logbook_list = _logbook_modal.get_meta("list_container") as VBoxContainer


func _rebuild_chapters() -> void:
	if _chapters_list == null:
		return
	for c in _chapters_list.get_children():
		c.queue_free()

	for act in StoryActsData.ACTS:
		var status := str(act.get("status", "coming_soon"))
		var accent: Color = act.get("accent_color", Color.WHITE)
		var is_deep_coming := (status == "coming_soon")
		var act_id := str(act.get("id", ""))
		var act_unlocked := (status == "playable") or (act_id == "act_2" and GameState.act_two_unlocked) or (status == "locked_preview" and GameState.debug_unlock_all)

		var act_hdr := HBoxContainer.new()
		act_hdr.add_theme_constant_override("separation", 10)
		_chapters_list.add_child(act_hdr)

		var albl := Label.new()
		albl.text = "%s — %s" % [str(act["roman"]), str(act["title"])]
		albl.add_theme_font_size_override("font_size", 16)
		albl.add_theme_color_override("font_color", accent)
		act_hdr.add_child(albl)

		var badge := Label.new()
		badge.text = "PLAYABLE" if act_unlocked else "COMING SOON"
		badge.add_theme_font_size_override("font_size", 11)
		badge.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 0.85))
		act_hdr.add_child(badge)

		if is_deep_coming:
			_add_coming_soon_card(act, accent)
			continue

		var chs: Array = act.get("chapters", [])
		for pid in chs:
			var p := PlanetsData.get_planet(str(pid))
			var unlocked := GameState.is_planet_unlocked(str(pid))
			if unlocked:
				_add_playable_chapter_card(str(pid), p)
			else:
				_add_locked_chapter_card(
					"Ch.%d · %s" % [int(p["chapter"]), str(p["name"])],
					str(p.get("subtitle", "")),
					accent
				)

		# Locked Act I Chapter 2 (Stratospheric Gale)
		var locked_chs: Array = act.get("locked_chapters", [])
		for lch in locked_chs:
			_add_locked_chapter_card(
				"Ch.%d · %s" % [int(lch["chapter"]), str(lch["name"])],
				str(lch.get("subtitle", "")),
				accent
			)


func _add_playable_chapter_card(pid: String, p: Dictionary) -> void:
	var card := _make_card(Color(0.07, 0.12, 0.22, 0.90), Color(0.45, 0.88, 0.78, 0.35))
	_chapters_list.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(12, 38)
	swatch.color = p.get("planet_primary", Color.WHITE)
	hb.add_child(swatch)

	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.add_theme_constant_override("separation", 2)
	hb.add_child(ivb)

	var cleared := " ✓" if GameState.completed_planets.has(pid) else ""
	var pname := Label.new()
	if pid == "uranus":
		var ch8_done := " ✓" if GameState.completed_planets.has("neptune") else ""
		pname.text = "Ch.8 · The Ice Giants — Uranus & Neptune%s" % ch8_done
	else:
		pname.text = "Ch.%d · %s — %s%s" % [int(p["chapter"]), str(p["name"]), str(p.get("subtitle", "")), cleared]
	pname.add_theme_font_size_override("font_size", 16)
	pname.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	ivb.add_child(pname)

	if GameState.debug_unlock_all or not GameState.is_act_one(pid):
		var g := float(p.get("gravity_m_s2", 9.81))
		var patm := float(p.get("pressure_atm", 1.0))
		var p_txt := "0" if patm < 0.0005 else ("%.3f" % patm if patm < 0.1 else "%.1f" % patm)
		var stats := Label.new()
		stats.text = "8.69 → 11.15 m/s² · Cryo" if pid == "uranus" else ("%.2f m/s² · %s atm" % [g, p_txt])
		stats.add_theme_font_size_override("font_size", 12)
		stats.add_theme_color_override("font_color", Color(0.76, 0.84, 0.96))
		ivb.add_child(stats)

	var play_btn := _make_pill_btn("Play")
	play_btn.pressed.connect(func():
		var lm := GameState.LaunchMode.STORY_PROLOGUE if pid == "earth" else GameState.LaunchMode.PLAY_CHAPTER
		chapter_launch_requested.emit(pid, lm)
	)
	hb.add_child(play_btn)

	if GameState.debug_unlock_all:
		if pid == "earth_gale":
			var cut_btn := _make_pill_btn("Cutscene")
			cut_btn.pressed.connect(func():
				chapter_launch_requested.emit(pid, GameState.LaunchMode.CINEMA_IASA_SEQUENCE)
			)
			hb.add_child(cut_btn)
		elif pid != "earth":
			var entry_lbl := "Descent" if pid == "moon" else "Re-Entry"
			var reentry_btn := _make_pill_btn(entry_lbl)
			reentry_btn.pressed.connect(func():
				chapter_launch_requested.emit(pid, GameState.LaunchMode.CINEMA_REENTRY)
			)
			hb.add_child(reentry_btn)
		if pid != "earth_gale":
			var boss_lbl := "Boss" if (bool(p.get("has_boss", false)) or pid == "uranus") else "Finale"
			var boss_btn := _make_pill_btn(boss_lbl)
			boss_btn.pressed.connect(func():
				chapter_launch_requested.emit(pid, GameState.LaunchMode.BOSS_ENCOUNTER)
			)
			hb.add_child(boss_btn)


func _add_locked_chapter_card(title_txt: String, sub_txt: String, accent: Color) -> void:
	var card := _make_card(Color(0.06, 0.08, 0.16, 0.78), Color(1.0, 1.0, 1.0, 0.10))
	_chapters_list.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.add_theme_constant_override("separation", 2)
	hb.add_child(ivb)

	var pname := Label.new()
	pname.text = title_txt if sub_txt.is_empty() else "%s — %s" % [title_txt, sub_txt]
	pname.add_theme_font_size_override("font_size", 15)
	pname.add_theme_color_override("font_color", Color(0.66, 0.72, 0.82))
	ivb.add_child(pname)

	var lock_badge := Label.new()
	lock_badge.text = "COMING SOON"
	lock_badge.add_theme_font_size_override("font_size", 11)
	lock_badge.add_theme_color_override("font_color", accent)
	hb.add_child(lock_badge)


func _add_coming_soon_card(act: Dictionary, accent: Color) -> void:
	var is_act4_preview := (str(act.get("id", "")) == "act_4" and GameState.act_four_preview_unlocked)
	var border_col := Color(1.0, 0.84, 0.34, 0.82) if is_act4_preview else accent
	var card := _make_card(Color(0.07, 0.09, 0.18, 0.84), border_col)
	_chapters_list.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	card.add_child(hb)

	var art := ComingSoonArtScript.new()
	art.icon_type = str(act.get("icon_type", "kuiper_silhouette"))
	hb.add_child(art)

	var tvb := VBoxContainer.new()
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override("separation", 4)
	hb.add_child(tvb)

	var lock_lbl := Label.new()
	lock_lbl.text = "PREVIEW UNLOCKED · COMING SOON" if is_act4_preview else "COMING SOON"
	lock_lbl.add_theme_font_size_override("font_size", 11)
	lock_lbl.add_theme_color_override("font_color", border_col)
	tvb.add_child(lock_lbl)

	var teaser := Label.new()
	teaser.text = "IASA-Voyager awaits at the Kuiper edge — Pluto & Heliopause." if is_act4_preview else str(act.get("teaser_log", ""))
	teaser.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	teaser.add_theme_font_size_override("font_size", 13)
	teaser.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92))
	tvb.add_child(teaser)


func _rebuild_logbook() -> void:
	if _logbook_list == null:
		return
	for c in _logbook_list.get_children():
		c.queue_free()
	for pid in PlanetsData.PLAYABLE_ORDER:
		var p := PlanetsData.get_planet(pid)
		var unlocked := GameState.unlocked_logbook.has(pid)
		var lb: Dictionary = p.get("logbook", {})
		var card := _make_card(Color(0.07, 0.10, 0.19, 0.90), p.get("atmo_color", Color.CYAN))
		_logbook_list.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var hdr := Label.new()
		hdr.add_theme_font_size_override("font_size", 16)
		if unlocked:
			hdr.text = "Ch.%d %s — %s" % [int(p["chapter"]), str(p["name"]), str(lb.get("headline", ""))]
			hdr.add_theme_color_override("font_color", Color(1.0, 0.92, 0.66))
			vb.add_child(hdr)
			var w_lbl := Label.new()
			w_lbl.text = str(lb.get("weight_note", ""))
			w_lbl.add_theme_font_size_override("font_size", 13)
			w_lbl.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
			vb.add_child(w_lbl)
			var f_lbl := Label.new()
			f_lbl.text = str(lb.get("physics_fact", ""))
			f_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			f_lbl.add_theme_font_size_override("font_size", 13)
			f_lbl.add_theme_color_override("font_color", Color(0.88, 0.90, 0.96))
			vb.add_child(f_lbl)
		else:
			hdr.text = "Ch.%d %s — Locked" % [int(p["chapter"]), str(p["name"])]
			hdr.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72))
			vb.add_child(hdr)


func _build_overlay_shell(title_text: String, on_close: Callable) -> Control:
	var shell := MarginContainer.new()
	shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	shell.visible = false
	shell.add_theme_constant_override("margin_left", 42)
	shell.add_theme_constant_override("margin_right", 42)
	shell.add_theme_constant_override("margin_top", 28)
	shell.add_theme_constant_override("margin_bottom", 28)

	var panel := _make_card(Color(0.04, 0.07, 0.15, 0.92), Color(1.0, 0.92, 0.72, 0.28))
	shell.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var tlbl := Label.new()
	tlbl.text = title_text
	tlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tlbl.add_theme_font_size_override("font_size", 22)
	tlbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	hdr.add_child(tlbl)

	var tag := Label.new()
	tag.text = "DEV"
	tag.visible = false
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(0.45, 0.95, 0.75))
	hdr.add_child(tag)

	var back_btn := _make_pill_btn("Back")
	back_btn.pressed.connect(on_close)
	hdr.add_child(back_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	shell.set_meta("list_container", list)
	shell.set_meta("header_tag", tag)
	return shell


func _make_card(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_menu_button(txt: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(230, 48)
	b.add_theme_font_size_override("font_size", 17 if primary else 15)
	return b


func _make_pill_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(82, 40)
	return b
