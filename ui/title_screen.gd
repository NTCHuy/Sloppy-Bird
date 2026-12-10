class_name TitleScreen
extends CanvasLayer
## Minimalist Sky-inspired Title Screen floating over the live 3D Earth-Moon scene,
## featuring Chapter & Cinema Select (all 8 playable chapters + Re-Entry/Boss quick launch
## + locked Act IV & Final Act COMING SOON cards) and Field Logbook viewer.

signal play_story_requested
signal continue_story_requested
signal chapter_launch_requested(planet_id: String, mode: GameState.LaunchMode)

const PlanetsData = preload("res://data/planets.gd")
const StoryActsData = preload("res://data/story_acts.gd")
const ComingSoonArtScript = preload("res://ui/coming_soon_art.gd")

var _landing_root: Control
var _continue_btn: Button
var _chapters_modal: Control
var _chapters_list: VBoxContainer
var _logbook_modal: Control
var _logbook_list: VBoxContainer


func _ready() -> void:
	_build_ui()
	refresh()


func refresh() -> void:
	if _continue_btn:
		_continue_btn.visible = GameState.has_saved_story()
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
	# 1. Clean Floating Landing Screen over Live 3D Backdrop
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

	var title := Label.new()
	title.text = "SLOPPY BIRD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	lvb.add_child(title)

	var sub := Label.new()
	sub.text = "SOLAR SYSTEM ODYSSEY"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.80, 0.88, 1.0, 0.88))
	lvb.add_child(sub)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 18)
	lvb.add_child(sp)

	var btn_col := VBoxContainer.new()
	btn_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_col.add_theme_constant_override("separation", 12)
	lvb.add_child(btn_col)

	_continue_btn = _make_menu_button("Continue Journey", true)
	_continue_btn.pressed.connect(func(): continue_story_requested.emit())
	btn_col.add_child(_continue_btn)

	var play_btn := _make_menu_button("New Journey", true)
	play_btn.pressed.connect(func(): play_story_requested.emit())
	btn_col.add_child(play_btn)

	var chap_btn := _make_menu_button("Chapters & Cinema", false)
	chap_btn.pressed.connect(open_chapters)
	btn_col.add_child(chap_btn)

	var log_btn := _make_menu_button("Field Logbook", false)
	log_btn.pressed.connect(func():
		_rebuild_logbook()
		_landing_root.visible = false
		_logbook_modal.visible = true
	)
	btn_col.add_child(log_btn)

	# 2. Chapter & Cinema Select Modal
	_chapters_modal = _build_overlay_shell("CHAPTERS & CINEMA", func(): show_landing())
	add_child(_chapters_modal)
	_chapters_list = _chapters_modal.get_meta("list_container") as VBoxContainer

	# 3. Field Logbook Modal
	_logbook_modal = _build_overlay_shell("SLOPPY FIELD LOGBOOK", func(): show_landing())
	add_child(_logbook_modal)
	_logbook_list = _logbook_modal.get_meta("list_container") as VBoxContainer


func _rebuild_chapters() -> void:
	if _chapters_list == null:
		return
	for c in _chapters_list.get_children():
		c.queue_free()

	for act in StoryActsData.ACTS:
		var is_coming := str(act.get("status", "")) == "coming_soon"
		var accent: Color = act.get("accent_color", Color.WHITE)

		var act_hdr := HBoxContainer.new()
		act_hdr.add_theme_constant_override("separation", 10)
		_chapters_list.add_child(act_hdr)

		var albl := Label.new()
		albl.text = "%s — %s" % [str(act["roman"]), str(act["title"])]
		albl.add_theme_font_size_override("font_size", 16)
		albl.add_theme_color_override("font_color", accent)
		act_hdr.add_child(albl)

		var badge := Label.new()
		badge.text = str(act.get("badge", ""))
		badge.add_theme_font_size_override("font_size", 11)
		badge.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 0.85))
		act_hdr.add_child(badge)

		if is_coming:
			# Locked COMING SOON Roadmap Card with procedural silhouette / lensing icon
			var card := _make_card(Color(0.08, 0.10, 0.20, 0.90), accent)
			_chapters_list.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 14)
			card.add_child(hb)

			var art := ComingSoonArtScript.new()
			art.icon_type = str(act.get("icon_type", "kuiper_silhouette"))
			hb.add_child(art)

			var tvb := VBoxContainer.new()
			tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tvb.add_theme_constant_override("separation", 4)
			hb.add_child(tvb)

			var lock_lbl := Label.new()
			lock_lbl.text = "LOCKED · COMING SOON"
			lock_lbl.add_theme_font_size_override("font_size", 12)
			lock_lbl.add_theme_color_override("font_color", accent)
			tvb.add_child(lock_lbl)

			var teaser := Label.new()
			teaser.text = str(act.get("teaser_log", ""))
			teaser.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			teaser.add_theme_font_size_override("font_size", 13)
			teaser.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96))
			tvb.add_child(teaser)
		else:
			var chs: Array = act.get("chapters", [])
			for pid in chs:
				var p := PlanetsData.get_planet(str(pid))
				var card := _make_card(Color(0.07, 0.10, 0.19, 0.88), Color(1.0, 1.0, 1.0, 0.16))
				_chapters_list.add_child(card)
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 12)
				card.add_child(hb)

				# Planet color swatch
				var swatch := ColorRect.new()
				swatch.custom_minimum_size = Vector2(14, 42)
				swatch.color = p.get("planet_primary", Color.WHITE)
				hb.add_child(swatch)

				var ivb := VBoxContainer.new()
				ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ivb.add_theme_constant_override("separation", 2)
				hb.add_child(ivb)

				var g := float(p.get("gravity_m_s2", 9.81))
				var w := GameState.get_bird_weight_kg(g)
				var pr := float(p.get("pressure_atm", 1.0))
				var cleared := " ✓" if GameState.completed_planets.has(pid) else ""

				var pname := Label.new()
				pname.text = "Ch.%d %s%s" % [int(p["chapter"]), str(p["name"]), cleared]
				pname.add_theme_font_size_override("font_size", 16)
				pname.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
				ivb.add_child(pname)

				var pr_str := "0" if pr < 0.0005 else ("%.3f" % pr if pr < 0.1 else "%.1f" % pr)
				var stats := Label.new()
				stats.text = "%.2f m/s² · Weight %.1f kg · %s atm · %s" % [
					g, w, pr_str, str(p.get("finale_name", "")),
				]
				stats.add_theme_font_size_override("font_size", 12)
				stats.add_theme_color_override("font_color", Color(0.76, 0.84, 0.96))
				ivb.add_child(stats)

				# Direct launch pills: Play / Re-Entry / Boss (or Finale)
				var fly_btn := _make_pill_btn("Fly")
				var cap_pid := str(pid)
				fly_btn.pressed.connect(func():
					var m := GameState.LaunchMode.STORY_PROLOGUE if cap_pid == "moon" else GameState.LaunchMode.PLAY_CHAPTER
					chapter_launch_requested.emit(cap_pid, m)
				)
				hb.add_child(fly_btn)

				var reentry_btn := _make_pill_btn("Re-Entry")
				reentry_btn.pressed.connect(func():
					chapter_launch_requested.emit(cap_pid, GameState.LaunchMode.CINEMA_REENTRY)
				)
				hb.add_child(reentry_btn)

				var boss_lbl := "Boss" if bool(p.get("has_boss", false)) else "Finale"
				var boss_btn := _make_pill_btn(boss_lbl)
				boss_btn.pressed.connect(func():
					chapter_launch_requested.emit(cap_pid, GameState.LaunchMode.BOSS_ENCOUNTER)
				)
				hb.add_child(boss_btn)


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
			hdr.text = "Ch.%d %s — Undiscovered" % [int(p["chapter"]), str(p["name"])]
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

	var panel := _make_card(Color(0.04, 0.06, 0.14, 0.92), Color(1.0, 0.92, 0.72, 0.28))
	shell.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var tlbl := Label.new()
	tlbl.text = title_text
	tlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tlbl.add_theme_font_size_override("font_size", 22)
	tlbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	hdr.add_child(tlbl)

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
	b.custom_minimum_size = Vector2(260, 48)
	b.add_theme_font_size_override("font_size", 17 if primary else 15)
	return b


func _make_pill_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(82, 40)
	return b
