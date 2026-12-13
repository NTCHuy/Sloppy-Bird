class_name DebugOverlay
extends CanvasLayer
## Collapsible Debug Drawer (stripped/disabled 100% in release builds).

signal skip_to_boss_requested
signal skip_chapter_requested
signal jump_to_act_requested(act_num: int)

var _drawer_panel: PanelContainer
var _pace_label: Label
var _pace_slider: HSlider


func _ready() -> void:
	if not OS.has_feature("debug"):
		queue_free()
		return
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.alignment = BoxContainer.ALIGNMENT_END
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	root.add_child(col)

	_drawer_panel = PanelContainer.new()
	_drawer_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.90)
	sb.border_color = Color(0.32, 0.88, 1.0, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_drawer_panel.add_theme_stylebox_override("panel", sb)
	col.add_child(_drawer_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_drawer_panel.add_child(vb)

	_pace_label = Label.new()
	_pace_label.text = "Pace: %.2fx" % GameState.debug_pace_multiplier
	_pace_label.add_theme_font_size_override("font_size", 12)
	_pace_label.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0))
	vb.add_child(_pace_label)

	_pace_slider = HSlider.new()
	_pace_slider.custom_minimum_size = Vector2(180, 20)
	_pace_slider.min_value = 0.5
	_pace_slider.max_value = 4.0
	_pace_slider.step = 0.25
	_pace_slider.value = GameState.debug_pace_multiplier
	_pace_slider.value_changed.connect(func(v: float):
		GameState.set_debug_pace_multiplier(v)
		_pace_label.text = "Pace: %.2fx" % v
	)
	vb.add_child(_pace_slider)

	var skip_row := HBoxContainer.new()
	skip_row.add_theme_constant_override("separation", 6)
	vb.add_child(skip_row)

	var boss_btn := _make_btn("Skip to Boss")
	boss_btn.pressed.connect(func(): skip_to_boss_requested.emit())
	skip_row.add_child(boss_btn)

	var chap_btn := _make_btn("Skip Chapter")
	chap_btn.pressed.connect(func(): skip_chapter_requested.emit())
	skip_row.add_child(chap_btn)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	vb.add_child(act_row)

	for act_num in [1, 2, 3, 4, 5]:
		var abtn := _make_btn("Act %s" % ["I", "II", "III", "IV", "V"][act_num - 1])
		abtn.pressed.connect(func():
			_drawer_panel.visible = false
			jump_to_act_requested.emit(act_num)
		)
		act_row.add_child(abtn)

	var toggle_row := HBoxContainer.new()
	toggle_row.alignment = BoxContainer.ALIGNMENT_END
	toggle_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(toggle_row)

	var dbg_btn := Button.new()
	dbg_btn.text = "DBG"
	dbg_btn.custom_minimum_size = Vector2(52, 34)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.06, 0.10, 0.20, 0.72)
	bsb.border_color = Color(0.32, 0.88, 1.0, 0.40)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(10)
	dbg_btn.add_theme_stylebox_override("normal", bsb)
	dbg_btn.add_theme_stylebox_override("hover", bsb)
	dbg_btn.add_theme_stylebox_override("pressed", bsb)
	dbg_btn.pressed.connect(func():
		_drawer_panel.visible = not _drawer_panel.visible
	)
	toggle_row.add_child(dbg_btn)


func _make_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(58, 30)
	b.add_theme_font_size_override("font_size", 11)
	return b
