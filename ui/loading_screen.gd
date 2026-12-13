class_name LoadingScreen
extends CanvasLayer
## Sky: Children of the Light inspired loading screen with destination-tailored
## flat-vector atmospheric framing, centered white Sloppy Bird emblem, lightbulb tip pill,
## bottom-edge progress bar, ResourceLoader threaded preload, and 2-frame Vulkan
## shader & GPUParticles3D pipeline pre-warming.

signal transition_completed

const SHADER_PATHS := [
	"res://shaders/atmosphere.gdshader",
	"res://shaders/coastal_sky.gdshader",
	"res://shaders/reentry_plasma.gdshader",
	"res://shaders/stylized_planet.gdshader",
	"res://shaders/visor_vignette.gdshader",
	"res://shaders/proxima_twilight.gdshader",
	"res://shaders/singularity_sky.gdshader",
]

const LOADING_TIPS := {
	"act1": [
		"Rhythmic flaps ride coastal thermals with less effort.",
		"Storm gusts push your wings—lean into the wind with steady taps.",
		"Hold anywhere during a cutscene to skip ahead.",
	],
	"act2": [
		"Tap the left side on the Moon to fire cold-gas RCS brakes.",
		"Aerogel Shields reset extreme heat and block 1 hit for 12s.",
		"Gyro Stabilizers nullify wind gusts and boss vortex pull.",
		"Climb into upper Venus clouds to slow ambient heat buildup.",
	],
	"act3": [
		"Jupiter's upper jet streams boost forward speed—lower bands push back.",
		"Aerogel Cryo Shields lock deep-freeze insulation at 0% for 12s.",
		"Watch the visor's dashed target-lock lines to dodge boss volleys.",
	],
	"act4": [
		"In Heliopause microgravity, gentle RCS puffs conserve velocity.",
		"Use basalt rock arches or Aerogel Shields to survive Proxima flares.",
		"Engage Gyro Stabilizer to nullify cosmic-ray bow-shock pushes.",
	],
	"act5": [
		"Tidal gravity grows stronger the lower you fly near the accretion disk.",
		"Stay higher along the photon sphere for lighter apparent weight.",
		"Calm the Singularity Core's resonance rings to slingshot home.",
	],
	"freeplay": [
		"Grab the rare IASA Full Suit orb to smash obstacles past Mach 1.",
		"Earth Freeplay cycles seamlessly across six coastal and city biomes.",
		"Hold anywhere during the intro flight to skip straight to gameplay.",
	],
}


class _SkyBackdropCanvas extends Control:
	var theme_id: String = "act1"
	var progress: float = 0.0
	var tip_text: String = ""
	var anim_time: float = 0.0

	func _draw() -> void:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			return

		match theme_id:
			"act2":
				_draw_act2_space_mars(vp)
			"act3":
				_draw_act3_giants(vp)
			"act4":
				_draw_act4_interstellar(vp)
			"act5":
				_draw_act5_singularity(vp)
			"freeplay":
				_draw_freeplay_panorama(vp)
			_:
				_draw_act1_coastal(vp)

		_draw_bird_emblem(vp * 0.5 + Vector2(0.0, -18.0 + sin(anim_time * 2.4) * 5.0))
		_draw_tip_pill(vp)
		_draw_bottom_progress(vp)

	func _draw_sky_gradient(vp: Vector2, c_top: Color, c_mid: Color, c_bot: Color, mid_ratio: float = 0.56) -> void:
		var y_mid := vp.y * mid_ratio
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(vp.x, 0), Vector2(vp.x, y_mid), Vector2(0, y_mid)]),
			PackedColorArray([c_top, c_top, c_mid, c_mid])
		)
		draw_polygon(
			PackedVector2Array([Vector2(0, y_mid), Vector2(vp.x, y_mid), Vector2(vp.x, vp.y), Vector2(0, vp.y)]),
			PackedColorArray([c_mid, c_mid, c_bot, c_bot])
		)

	func _draw_act1_coastal(vp: Vector2) -> void:
		_draw_sky_gradient(vp, Color(0.14, 0.42, 0.78), Color(0.46, 0.76, 0.88), Color(1.0, 0.78, 0.52), 0.52)
		# Glowing sun halo
		var sun_c := Vector2(vp.x * 0.72, vp.y * 0.34)
		draw_circle(sun_c, 74.0, Color(1.0, 0.94, 0.76, 0.16))
		draw_circle(sun_c, 46.0, Color(1.0, 0.96, 0.84, 0.30))
		draw_circle(sun_c, 28.0, Color(1.0, 0.98, 0.90, 0.86))
		# Ocean horizon band
		var sea_y := vp.y * 0.74
		draw_rect(Rect2(0.0, sea_y, vp.x, vp.y - sea_y), Color(0.11, 0.48, 0.68), true)
		for i in range(5):
			var sy := sea_y + 14.0 + float(i) * 16.0
			var sw := 120.0 - float(i) * 14.0
			draw_line(Vector2(sun_c.x - sw * 0.5, sy), Vector2(sun_c.x + sw * 0.5, sy), Color(1.0, 0.94, 0.76, 0.32), 2.0, true)
		# Layered sunlit coastal cliffs
		draw_polygon(PackedVector2Array([
			Vector2(0.0, vp.y), Vector2(0.0, vp.y * 0.62), Vector2(vp.x * 0.18, vp.y * 0.56),
			Vector2(vp.x * 0.34, vp.y * 0.68), Vector2(vp.x * 0.52, sea_y + 6.0), Vector2(vp.x * 0.52, vp.y),
		]), PackedColorArray([Color(0.16, 0.44, 0.48), Color(0.16, 0.44, 0.48), Color(0.16, 0.44, 0.48), Color(0.16, 0.44, 0.48), Color(0.16, 0.44, 0.48), Color(0.16, 0.44, 0.48)]))
		draw_polygon(PackedVector2Array([
			Vector2(vp.x * 0.62, vp.y), Vector2(vp.x * 0.68, vp.y * 0.66), Vector2(vp.x * 0.86, vp.y * 0.58),
			Vector2(vp.x, vp.y * 0.62), Vector2(vp.x, vp.y),
		]), PackedColorArray([Color(0.10, 0.34, 0.38), Color(0.10, 0.34, 0.38), Color(0.10, 0.34, 0.38), Color(0.10, 0.34, 0.38), Color(0.10, 0.34, 0.38)]))
		# Minimalist coastal wind turbine silhouette
		var tx := vp.x * 0.20
		var ty := vp.y * 0.56
		draw_line(Vector2(tx, ty), Vector2(tx, ty - 54.0), Color(0.96, 0.98, 1.0, 0.86), 2.4, true)
		var hub := Vector2(tx, ty - 54.0)
		for b in range(3):
			var ang := anim_time * 1.4 + float(b) * TAU / 3.0
			draw_line(hub, hub + Vector2(cos(ang), sin(ang)) * 22.0, Color(0.96, 0.98, 1.0, 0.88), 2.0, true)

	func _draw_act2_space_mars(vp: Vector2) -> void:
		_draw_sky_gradient(vp, Color(0.03, 0.05, 0.14), Color(0.14, 0.12, 0.24), Color(0.58, 0.24, 0.16), 0.64)
		# Crisp starfield
		for i in range(36):
			var sx := fmod(float(i * 197 + 41), 1000.0) / 1000.0 * vp.x
			var sy := fmod(float(i * 313 + 83), 1000.0) / 1000.0 * (vp.y * 0.66)
			var tw := 0.45 + 0.55 * sin(anim_time * 2.2 + float(i))
			draw_circle(Vector2(sx, sy), 1.4 if i % 3 == 0 else 1.0, Color(0.94, 0.97, 1.0, 0.72 * tw))
		# Sunlit Earth & Moon pair on upper-left
		var earth_c := Vector2(vp.x * 0.20, vp.y * 0.28)
		draw_circle(earth_c, 58.0, Color(0.32, 0.72, 1.0, 0.18))
		draw_circle(earth_c, 42.0, Color(0.18, 0.54, 0.88, 0.96))
		draw_arc(earth_c, 42.0, -PI * 0.75, PI * 0.25, 24, Color(0.70, 0.92, 1.0, 0.75), 3.0, true)
		var moon_c := Vector2(vp.x * 0.30, vp.y * 0.22)
		draw_circle(moon_c, 15.0, Color(0.84, 0.86, 0.90, 0.95))
		draw_circle(moon_c + Vector2(-4.0, -3.0), 3.2, Color(0.68, 0.70, 0.76, 0.85))
		# Crimson Mars canyon horizon across bottom
		draw_polygon(PackedVector2Array([
			Vector2(0.0, vp.y), Vector2(0.0, vp.y * 0.76), Vector2(vp.x * 0.24, vp.y * 0.70),
			Vector2(vp.x * 0.54, vp.y * 0.74), Vector2(vp.x * 0.78, vp.y * 0.62), Vector2(vp.x, vp.y * 0.66), Vector2(vp.x, vp.y),
		]), PackedColorArray([Color(0.52, 0.20, 0.14), Color(0.52, 0.20, 0.14), Color(0.52, 0.20, 0.14), Color(0.52, 0.20, 0.14), Color(0.52, 0.20, 0.14), Color(0.52, 0.20, 0.14), Color(0.52, 0.20, 0.14)]))
		draw_polygon(PackedVector2Array([
			Vector2(0.0, vp.y), Vector2(0.0, vp.y * 0.84), Vector2(vp.x * 0.36, vp.y * 0.78),
			Vector2(vp.x * 0.70, vp.y * 0.82), Vector2(vp.x, vp.y * 0.75), Vector2(vp.x, vp.y),
		]), PackedColorArray([Color(0.32, 0.12, 0.10), Color(0.32, 0.12, 0.10), Color(0.32, 0.12, 0.10), Color(0.32, 0.12, 0.10), Color(0.32, 0.12, 0.10), Color(0.32, 0.12, 0.10)]))

	func _draw_act3_giants(vp: Vector2) -> void:
		_draw_sky_gradient(vp, Color(0.03, 0.06, 0.18), Color(0.10, 0.18, 0.36), Color(0.36, 0.24, 0.20), 0.62)
		for i in range(40):
			var sx := fmod(float(i * 233 + 19), 1000.0) / 1000.0 * vp.x
			var sy := fmod(float(i * 389 + 57), 1000.0) / 1000.0 * (vp.y * 0.72)
			draw_circle(Vector2(sx, sy), 1.2, Color(0.90, 0.96, 1.0, 0.65))
		# Banded Jupiter curve sweeping lower-left
		var jup_c := Vector2(vp.x * 0.12, vp.y * 0.92)
		draw_circle(jup_c, vp.y * 0.56, Color(0.82, 0.56, 0.34, 0.95))
		draw_arc(jup_c, vp.y * 0.52, -PI * 0.62, 0.05, 32, Color(0.96, 0.86, 0.70, 0.70), 16.0, true)
		draw_arc(jup_c, vp.y * 0.44, -PI * 0.62, 0.05, 32, Color(0.68, 0.30, 0.20, 0.75), 14.0, true)
		draw_circle(jup_c + Vector2(vp.y * 0.24, -vp.y * 0.24), 24.0, Color(0.84, 0.28, 0.18, 0.85))
		# Diagonally ringed Saturn on upper-right
		var sat_c := Vector2(vp.x * 0.78, vp.y * 0.30)
		draw_set_transform(sat_c, -0.34, Vector2(1.0, 0.28))
		draw_arc(Vector2.ZERO, 88.0, 0.0, TAU, 36, Color(0.95, 0.88, 0.68, 0.65), 14.0, true)
		draw_arc(Vector2.ZERO, 68.0, 0.0, TAU, 36, Color(0.86, 0.78, 0.56, 0.55), 8.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(sat_c, 36.0, Color(0.92, 0.82, 0.58, 0.98))

	func _draw_act4_interstellar(vp: Vector2) -> void:
		_draw_sky_gradient(vp, Color(0.02, 0.03, 0.09), Color(0.16, 0.10, 0.24), Color(0.68, 0.24, 0.14), 0.62)
		for i in range(42):
			var sx := fmod(float(i * 197 + 19), 1000.0) / 1000.0 * vp.x
			var sy := fmod(float(i * 313 + 53), 1000.0) / 1000.0 * (vp.y * 0.72)
			var tw := 0.45 + 0.55 * sin(anim_time * 2.0 + float(i))
			draw_circle(Vector2(sx, sy), 1.4 if i % 4 == 0 else 1.0, Color(0.95, 0.96, 1.0, 0.78 * tw))
		# Huge crimson red dwarf star near right horizon
		var rd_c := Vector2(vp.x * 0.76, vp.y * 0.58)
		draw_circle(rd_c, 128.0, Color(1.0, 0.34, 0.16, 0.16))
		draw_circle(rd_c, 82.0, Color(1.0, 0.48, 0.22, 0.32))
		draw_circle(rd_c, 52.0, Color(1.0, 0.74, 0.42, 0.92))
		# Golden Plaque Voyager silhouette on upper left
		var vc := Vector2(vp.x * 0.24, vp.y * 0.30)
		draw_arc(vc, 26.0, -PI * 0.75, PI * 0.25, 20, Color(0.92, 0.96, 1.0, 0.88), 3.0, true)
		draw_rect(Rect2(vc + Vector2(-8.0, 8.0), Vector2(18.0, 12.0)), Color(0.98, 0.80, 0.30, 0.95), true)
		draw_line(vc + Vector2(-24.0, 26.0), vc + Vector2(22.0, -18.0), Color(0.76, 0.86, 0.96, 0.65), 1.8, true)

	func _draw_act5_singularity(vp: Vector2) -> void:
		_draw_sky_gradient(vp, Color(0.02, 0.01, 0.06), Color(0.14, 0.06, 0.24), Color(0.46, 0.20, 0.10), 0.58)
		var bh_c := Vector2(vp.x * 0.50, vp.y * 0.44)
		# Doppler-shifted accretion disk glow
		draw_set_transform(bh_c, -0.18, Vector2(2.6, 0.42))
		draw_arc(Vector2.ZERO, 96.0, PI * 0.5, PI * 1.5, 28, Color(1.0, 0.68, 0.20, 0.82), 14.0, true)
		draw_arc(Vector2.ZERO, 96.0, -PI * 0.5, PI * 0.5, 28, Color(0.60, 0.30, 1.0, 0.78), 14.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Einstein photon ring & black hole shadow
		draw_circle(bh_c, 78.0, Color(1.0, 0.72, 0.30, 0.18))
		draw_arc(bh_c, 62.0, 0.0, TAU, 36, Color(1.0, 0.92, 0.72, 0.94), 3.6, true)
		draw_circle(bh_c, 58.0, Color(0.01, 0.008, 0.02, 1.0))

	func _draw_freeplay_panorama(vp: Vector2) -> void:
		_draw_sky_gradient(vp, Color(0.14, 0.46, 0.84), Color(0.46, 0.78, 0.92), Color(1.0, 0.82, 0.52), 0.54)
		var sun_c := Vector2(vp.x * 0.50, vp.y * 0.34)
		draw_circle(sun_c, 82.0, Color(1.0, 0.95, 0.78, 0.18))
		draw_circle(sun_c, 36.0, Color(1.0, 0.98, 0.90, 0.55))
		# Left: alpine mountain peaks & forest silhouette
		draw_polygon(PackedVector2Array([
			Vector2(0.0, vp.y), Vector2(0.0, vp.y * 0.66), Vector2(vp.x * 0.12, vp.y * 0.50),
			Vector2(vp.x * 0.25, vp.y * 0.68), Vector2(vp.x * 0.38, vp.y * 0.58), Vector2(vp.x * 0.52, vp.y * 0.74), Vector2(vp.x * 0.52, vp.y),
		]), PackedColorArray([Color(0.16, 0.44, 0.36), Color(0.16, 0.44, 0.36), Color(0.16, 0.44, 0.36), Color(0.16, 0.44, 0.36), Color(0.16, 0.44, 0.36), Color(0.16, 0.44, 0.36), Color(0.16, 0.44, 0.36)]))
		# Right: flat-vector skyscraper skyline silhouette
		var bx := vp.x * 0.56
		var heights := [0.24, 0.34, 0.28, 0.40, 0.26, 0.32, 0.22]
		for i in range(heights.size()):
			var bw := vp.x * 0.055
			var bh: float = vp.y * float(heights[i])
			var rect := Rect2(bx, vp.y - bh, bw - 4.0, bh)
			draw_rect(rect, Color(0.14, 0.24, 0.40, 0.92), true)
			draw_rect(Rect2(rect.position.x + 6.0, rect.position.y + 12.0, rect.size.x - 12.0, 3.0), Color(1.0, 0.90, 0.62, 0.72), true)
			bx += bw
		# Foreground rolling meadow baseline
		draw_rect(Rect2(0.0, vp.y * 0.80, vp.x, vp.y * 0.20), Color(0.10, 0.34, 0.26), true)

	func _draw_bird_emblem(c: Vector2) -> void:
		var pulse := 0.78 + 0.22 * sin(anim_time * 2.8)
		draw_circle(c, 52.0, Color(1.0, 0.98, 0.92, 0.08 * pulse))
		draw_circle(c, 34.0, Color(1.0, 0.98, 0.92, 0.14 * pulse))
		var col := Color(1.0, 1.0, 1.0, 0.96)
		# Crisp geometric white Sloppy Bird silhouette (body + swept wing + head + beak + tail)
		var body_pts := PackedVector2Array([
			c + Vector2(-28.0, 4.0), c + Vector2(-12.0, -10.0), c + Vector2(14.0, -8.0),
			c + Vector2(24.0, 2.0), c + Vector2(8.0, 14.0), c + Vector2(-14.0, 12.0),
		])
		draw_colored_polygon(body_pts, col)
		# Uplifted swept flat-wedge wing
		var wing_pts := PackedVector2Array([
			c + Vector2(-4.0, -4.0), c + Vector2(-24.0, -30.0), c + Vector2(-6.0, -24.0), c + Vector2(10.0, -4.0),
		])
		draw_colored_polygon(wing_pts, col)
		# Distinct round head + crest + sharp triangular beak
		draw_circle(c + Vector2(18.0, -12.0), 11.0, col)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(27.0, -16.0), c + Vector2(40.0, -11.0), c + Vector2(27.0, -7.0),
		]), col)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-24.0, 2.0), c + Vector2(-40.0, -6.0), c + Vector2(-34.0, 9.0),
		]), col)

	func _draw_tip_pill(vp: Vector2) -> void:
		if tip_text.is_empty():
			return
		var font := ThemeDB.fallback_font
		var fsize := 13
		var txt_w := font.get_string_size(tip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var pill_w := clampf(txt_w + 64.0, 260.0, vp.x - 48.0)
		var pill_h := 38.0
		var px := (vp.x - pill_w) * 0.5
		var py := vp.y - 68.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.06, 0.12, 0.72)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.18)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(19)
		draw_style_box(sb, Rect2(px, py, pill_w, pill_h))

		# Minimalist drawn lightbulb icon
		var bc := Vector2(px + 24.0, py + pill_h * 0.5 - 2.0)
		draw_circle(bc, 8.5, Color(1.0, 0.88, 0.44, 0.22))
		draw_circle(bc, 5.2, Color(1.0, 0.90, 0.46, 0.95))
		draw_rect(Rect2(bc.x - 2.6, bc.y + 4.8, 5.2, 3.6), Color(0.84, 0.88, 0.94, 0.92), true)
		draw_line(Vector2(bc.x - 2.0, bc.y + 9.4), Vector2(bc.x + 2.0, bc.y + 9.4), Color(0.75, 0.80, 0.88, 0.85), 1.4, true)

		draw_string(font, Vector2(px + 42.0, py + 24.0), tip_text, HORIZONTAL_ALIGNMENT_LEFT, pill_w - 54.0, fsize, Color(0.95, 0.97, 1.0, 0.94))

	func _draw_bottom_progress(vp: Vector2) -> void:
		var bar_h := 4.0
		draw_rect(Rect2(0.0, vp.y - bar_h, vp.x, bar_h), Color(1.0, 1.0, 1.0, 0.16), true)
		var fill_w := vp.x * clampf(progress, 0.0, 1.0)
		if fill_w > 1.0:
			draw_rect(Rect2(0.0, vp.y - bar_h, fill_w, bar_h), Color(1.0, 0.94, 0.72, 0.95), true)


var _backdrop: _SkyBackdropCanvas
var _is_transitioning: bool = false
var _tip_index: int = 0
var _warmup_vp: SubViewport


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_backdrop = _SkyBackdropCanvas.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.modulate.a = 0.0
	add_child(_backdrop)
	visible = false


func _process(delta: float) -> void:
	if visible and _backdrop:
		_backdrop.anim_time += delta
		_backdrop.queue_redraw()


func is_active() -> bool:
	return _is_transitioning


func begin_transition(theme: String, target_resource_path: String, on_ready_cb: Callable) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	var tips: Array = LOADING_TIPS.get(theme, LOADING_TIPS["act1"])
	_backdrop.theme_id = theme
	_backdrop.tip_text = str(tips[_tip_index % tips.size()])
	_tip_index += 1
	_backdrop.progress = 0.04
	_backdrop.modulate.a = 0.0
	visible = true

	var is_headless := (DisplayServer.get_name() == "headless")
	if is_headless:
		_backdrop.modulate.a = 1.0
	else:
		var tw_in := create_tween()
		tw_in.tween_property(_backdrop, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
		await tw_in.finished

	# Phase 1: Threaded resource request (stage scene + shaders)
	var req_paths: Array[String] = []
	if not target_resource_path.is_empty():
		req_paths.append(target_resource_path)
	for sp in SHADER_PATHS:
		req_paths.append(sp)
	for rp in req_paths:
		ResourceLoader.load_threaded_request(rp)

	var safety_frames := 0
	while safety_frames < 90:
		var done_count := 0
		for rp in req_paths:
			var st := ResourceLoader.load_threaded_get_status(rp)
			if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				done_count += 1
		_backdrop.progress = lerpf(0.08, 0.48, float(done_count) / maxf(float(req_paths.size()), 1.0))
		_backdrop.queue_redraw()
		if done_count >= req_paths.size():
			break
		safety_frames += 1
		await get_tree().process_frame

	# Phase 2: 2-frame hidden off-screen Vulkan Shader & GPUParticles3D Pipeline Pre-Warming
	if not GameState.pipelines_prewarmed:
		await _run_vulkan_pipeline_warmup()
		GameState.pipelines_prewarmed = true
	else:
		_backdrop.progress = 0.82
		_backdrop.queue_redraw()
		await get_tree().process_frame

	_backdrop.progress = 0.92
	_backdrop.queue_redraw()

	# Phase 3: Execute destination launch callback while screen is masked
	if on_ready_cb.is_valid():
		on_ready_cb.call()

	await get_tree().process_frame
	_backdrop.progress = 1.0
	_backdrop.queue_redraw()

	if not is_headless:
		await get_tree().create_timer(0.18).timeout
		var tw_out := create_tween()
		tw_out.tween_property(_backdrop, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE)
		await tw_out.finished

	visible = false
	_is_transitioning = false
	transition_completed.emit()


func _run_vulkan_pipeline_warmup() -> void:
	# Instantiate a tiny hidden SubViewport and render 2 full frames of all custom shaders
	# and GPUParticles3D archetypes so Vulkan compiles pipelines up front with zero mid-flight hitches.
	_warmup_vp = SubViewport.new()
	_warmup_vp.size = Vector2i(64, 64)
	_warmup_vp.own_world_3d = true
	_warmup_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_warmup_vp.transparent_bg = false
	add_child(_warmup_vp)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.0, 6.0)
	_warmup_vp.add_child(cam)

	var sun := DirectionalLight3D.new()
	_warmup_vp.add_child(sun)

	# Warm up coastal_sky.gdshader inside WorldEnvironment
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/coastal_sky.gdshader")
	sky.sky_material = sky_mat
	env.sky = sky
	env_node.environment = env
	_warmup_vp.add_child(env_node)

	# Warm up atmosphere, reentry_plasma, stylized_planet shaders + Prandtl-Glauert vapor cone
	var shader_list := [
		"res://shaders/atmosphere.gdshader",
		"res://shaders/reentry_plasma.gdshader",
		"res://shaders/stylized_planet.gdshader",
	]
	for i in range(shader_list.size()):
		var mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.45
		sph.height = 0.9
		mi.mesh = sph
		mi.position = Vector3(-1.4 + float(i) * 1.4, 0.6, 0.0)
		var sm := ShaderMaterial.new()
		sm.shader = load(shader_list[i])
		mi.material_override = sm
		_warmup_vp.add_child(mi)

	# Warm up visor_vignette.gdshader (CanvasItem shader)
	var vig_rect := ColorRect.new()
	vig_rect.size = Vector2(32, 32)
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/visor_vignette.gdshader")
	vig_rect.material = vmat
	_warmup_vp.add_child(vig_rect)

	# Warm up Prandtl-Glauert vapor cone & translucent unshaded/toon pipelines
	var cone_mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.85
	cone.height = 1.0
	cone.cap_top = false
	cone.cap_bottom = false
	cone_mi.mesh = cone
	cone_mi.position = Vector3(0.0, -0.5, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.albedo_color = Color(0.84, 0.96, 1.0, 0.4)
	cone_mi.material_override = cmat
	_warmup_vp.add_child(cone_mi)

	# Warm up GPUParticles3D archetypes: thruster flame, rain streaks, plasma embers, debris & boss orbs
	var particle_specs := [
		{"col": Color(1.0, 0.64, 0.16, 0.95), "mesh": SphereMesh.new()}, # Supersonic flame & plasma embers
		{"col": Color(0.76, 0.90, 1.0, 0.55), "mesh": QuadMesh.new()},   # Storm rain & seasonal petals
		{"col": Color(0.88, 0.82, 0.68, 1.0), "mesh": BoxMesh.new()},    # Obstacle smash debris
	]
	for idx in range(particle_specs.size()):
		var spec: Dictionary = particle_specs[idx]
		var gp := GPUParticles3D.new()
		gp.amount = 6
		gp.lifetime = 0.5
		gp.emitting = true
		var pm := ParticleProcessMaterial.new()
		pm.gravity = Vector3(0.0, -2.0, 0.0)
		pm.color = spec["col"]
		gp.process_material = pm
		var pmesh: PrimitiveMesh = spec["mesh"]
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.albedo_color = spec["col"]
		pmesh.material = pmat
		gp.draw_pass_1 = pmesh
		gp.position = Vector3(-1.0 + float(idx), -1.1, 0.0)
		_warmup_vp.add_child(gp)

	# Render 2 full hidden off-screen warmup frames so Vulkan compiles all pipelines
	_backdrop.progress = 0.66
	_backdrop.queue_redraw()
	await get_tree().process_frame
	_backdrop.progress = 0.84
	_backdrop.queue_redraw()
	await get_tree().process_frame

	if is_instance_valid(_warmup_vp):
		_warmup_vp.queue_free()
	_warmup_vp = null
