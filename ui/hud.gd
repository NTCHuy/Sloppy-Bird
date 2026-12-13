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
const VISOR_VIGNETTE_SHADER = preload("res://shaders/visor_vignette.gdshader")


class _VisorCanvas extends Control:
	var show_iasa_visor: bool = false
	var show_spacex_hud: bool = true
	var is_freeplay: bool = false
	var planet_name: String = "MOON"
	var gravity: float = 1.62
	var weight_kg: float = 1.7
	var pressure_atm: float = 0.0
	var speed_kmh: float = 52.0
	var target_speed_kmh: float = 52.0
	var speed_max_kmh: float = 120.0
	var target_speed_max_kmh: float = 120.0
	var altitude_km: float = 6.2
	var heat: float = 0.0
	var thermal_mode: String = "none"
	var thermal_saturated: bool = false
	var saturation_pulse: float = 0.0
	var hull: int = 3
	var max_hull: int = 3
	var score: int = 0
	var hi_score: int = 0
	var mission_elapsed: float = 0.0
	var freeplay_biome_idx: int = 0
	var freeplay_biome_name: String = "RURAL"
	var freeplay_distance_m: int = 0
	var critical_crosswind_active: bool = false
	var critical_crosswind_strength: float = 0.0
	var stage_progress: float = 0.0
	var in_boss: bool = false
	var boss_name: String = ""
	var boss_phase: int = 1
	var boss_progress: float = 0.0
	var powerup_tags: Array[Dictionary] = []

	var bird_screen: Vector2 = Vector2(280.0, 320.0)
	var spring_pos: Vector2 = Vector2(216.0, 342.0)
	var spring_vel: Vector2 = Vector2.ZERO
	var spring_initialized: bool = false

	var boss_screen: Vector2 = Vector2(-999.0, -999.0)
	var boss_radius_px: float = 72.0
	var boss_tag: String = ""
	var telegraphs: Array = []
	var hazards: Array = []
	var near_obstacles: Array = []
	var anim_time: float = 0.0
	var callout_text: String = ""
	var callout_color: Color = Color(0.298, 0.910, 1.0)
	var callout_timer: float = 0.0
	var callout_duration: float = 1.6
	var heart_shake_timer: float = 0.0
	var last_lost_heart_idx: int = -1
	var weather_notice_text: String = ""
	var weather_notice_timer: float = 0.0
	var weather_notice_duration: float = 3.2

	func step_spring(delta: float) -> void:
		anim_time += delta
		mission_elapsed += delta
		speed_kmh = lerpf(speed_kmh, target_speed_kmh, clampf(delta * 8.0, 0.0, 1.0))
		speed_max_kmh = lerpf(speed_max_kmh, target_speed_max_kmh, clampf(delta * 5.0, 0.0, 1.0))
		if callout_timer > 0.0:
			callout_timer = maxf(callout_timer - delta, 0.0)
		if weather_notice_timer > 0.0:
			weather_notice_timer = maxf(weather_notice_timer - delta, 0.0)
		if saturation_pulse > 0.0:
			saturation_pulse = maxf(saturation_pulse - delta * 1.8, 0.0)
		if heart_shake_timer > 0.0:
			heart_shake_timer = maxf(heart_shake_timer - delta * 2.4, 0.0)
		var vp := get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			return
		var target := bird_screen + Vector2(-64.0, 22.0)
		target.x = clampf(target.x, 128.0, vp.x - 190.0)
		target.y = clampf(target.y, 92.0, vp.y - 184.0)
		if not spring_initialized:
			spring_pos = target
			spring_vel = Vector2.ZERO
			spring_initialized = true
		else:
			var force := (target - spring_pos) * 78.0 - spring_vel * 16.0
			spring_vel += force * delta
			spring_pos += spring_vel * delta
		queue_redraw()

	func _draw() -> void:
		var vp := get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			return
		var heat_t := clampf((heat - 0.22) / 0.55, 0.0, 1.0)
		var extreme_target := Color(0.56, 0.96, 1.0) if thermal_mode == "cryo" else Color(1.0, 0.620, 0.173)
		var base_col := Color(0.298, 0.910, 1.0).lerp(extreme_target, heat_t)
		var hud_col := Color(base_col.r, base_col.g, base_col.b, 0.68)
		var dim_col := Color(base_col.r, base_col.g, base_col.b, 0.22)
		var font := ThemeDB.fallback_font
		var is_bare := (GameState.equipment_tier == "bare")

		if show_iasa_visor and not is_bare:
			# 1. Peripheral Visor Frame: curved corner brackets & subtle lens curvature arcs
			var pad := 16.0
			var brk := 26.0
			var c_pts := [
				[Vector2(pad, pad + brk), Vector2(pad, pad), Vector2(pad + brk, pad)],
				[Vector2(vp.x - pad - brk, pad), Vector2(vp.x - pad, pad), Vector2(vp.x - pad, pad + brk)],
				[Vector2(pad, vp.y - pad - brk), Vector2(pad, vp.y - pad), Vector2(pad + brk, vp.y - pad)],
				[Vector2(vp.x - pad - brk, vp.y - pad), Vector2(vp.x - pad, vp.y - pad), Vector2(vp.x - pad, vp.y - pad - brk)],
			]
			for corner in c_pts:
				draw_line(corner[0], corner[1], hud_col, 1.6, true)
				draw_line(corner[1], corner[2], hud_col, 1.6, true)

			# Subtle top & bottom curved lens arcs
			draw_arc(Vector2(vp.x * 0.5, vp.y * 1.48), vp.y * 1.46, -PI * 0.59, -PI * 0.41, 24, dim_col, 1.2, true)
			draw_arc(Vector2(vp.x * 0.5, -vp.y * 0.48), vp.y * 1.46, PI * 0.41, PI * 0.59, 24, dim_col, 1.2, true)

			# Faint side altitude ticks
			for ti in range(5):
				var ty := lerpf(vp.y * 0.28, vp.y * 0.72, float(ti) / 4.0)
				var tick_w := 8.0 if ti == 2 else 4.5
				draw_line(Vector2(pad + 4.0, ty), Vector2(pad + 4.0 + tick_w, ty), dim_col, 1.0, true)
				draw_line(Vector2(vp.x - pad - 4.0 - tick_w, ty), Vector2(vp.x - pad - 4.0, ty), dim_col, 1.0, true)

			# 3. Focal-Zone Curved Telemetry Arcs (behind/below bird)
			var arc_c := spring_pos
			var thm_start := deg_to_rad(132.0)
			var thm_end := deg_to_rad(228.0)
			draw_arc(arc_c, 48.0, thm_start, thm_end, 16, dim_col, 3.0, true)
			var heat_clamped := clampf(heat, 0.0, 1.0)
			if heat_clamped > 0.01:
				var thm_fill := lerpf(thm_start, thm_end, heat_clamped)
				var sat_blink := (0.65 + 0.35 * sin(anim_time * 16.0)) if thermal_saturated else 1.0
				var thm_col := Color(0.298, 0.910, 1.0, 0.82)
				if thermal_mode == "cryo":
					thm_col = Color(0.298, 0.910, 1.0, 0.84).lerp(Color(0.72, 0.96, 1.0, 0.95), clampf((heat_clamped - 0.45) / 0.55, 0.0, 1.0))
				else:
					thm_col = Color(1.0, 0.722, 0.302, 0.86) if heat_clamped < 0.75 else Color(1.0, 0.26, 0.20, 0.94)
				thm_col.a = clampf(thm_col.a * sat_blink + saturation_pulse * 0.2, 0.0, 1.0)
				draw_arc(arc_c, 48.0, thm_start, thm_fill, 14, thm_col, 3.4, true)
			var arc_lbl := "HEAT" if thermal_mode == "heat" else ("CRYO" if thermal_mode == "cryo" else "THM")
			_draw_text_shadow(font, arc_c + Vector2(-60.0, -34.0), arc_lbl, 9, hud_col)

			# Hull Integrity Arc Segments
			var hull_r := 36.0
			var seg_span := deg_to_rad(84.0) / maxf(float(max_hull), 1.0)
			var gap_rad := deg_to_rad(5.0)
			for hi in range(max_hull):
				var a0 := deg_to_rad(138.0) + float(hi) * seg_span + gap_rad * 0.5
				var a1 := deg_to_rad(138.0) + float(hi + 1) * seg_span - gap_rad * 0.5
				var seg_col := Color(1.0, 0.88, 0.48, 0.82) if hi < hull else dim_col
				draw_arc(arc_c, hull_r, a0, a1, 8, seg_col, 3.2, true)

			# Crisp floating monospace telemetry readout
			var p_txt := "0 atm" if pressure_atm < 0.0005 else ("%.3f atm" % pressure_atm if pressure_atm < 0.1 else "%.1f atm" % pressure_atm)
			var tel_txt := "g: %.2f m/s² | WT: %.1f kg | %s" % [gravity, weight_kg, p_txt]
			var leader_a := arc_c + Vector2(-34.0, 38.0)
			var leader_b := arc_c + Vector2(-18.0, 50.0)
			draw_line(leader_a, leader_b, dim_col, 1.0, true)
			_draw_text_shadow(font, leader_b + Vector2(4.0, 4.0), tel_txt, 11, Color(base_col.r, base_col.g, base_col.b, 0.78))

			# Docked active power-up stack directly underneath the focal telemetry readout
			var badge_pos := leader_b + Vector2(4.0, 10.0)
			for pu in powerup_tags:
				var pcol: Color = pu["color"]
				var ratio := clampf(float(pu.get("ratio", 1.0)), 0.0, 1.0)
				var b_rect := Rect2(badge_pos, Vector2(154.0, 17.0))
				draw_rect(b_rect, Color(0.03, 0.08, 0.14, 0.34), true)
				draw_rect(b_rect, Color(pcol.r, pcol.g, pcol.b, 0.56), false, 1.0)
				_draw_text_shadow(font, badge_pos + Vector2(6.0, 12.0), str(pu.get("label", "")), 10, Color(pcol.r, pcol.g, pcol.b, 0.88))
				var fill_y := badge_pos.y + 14.5
				draw_line(Vector2(badge_pos.x + 2.0, fill_y), Vector2(badge_pos.x + 2.0 + 150.0 * ratio, fill_y), Color(pcol.r, pcol.g, pcol.b, 0.84), 2.0, true)
				badge_pos.y += 21.0

			# Brief 1.6s holographic callout just above the visor arc
			if callout_timer > 0.0 and not callout_text.is_empty():
				var age := callout_duration - callout_timer
				var env := clampf(age / 0.15, 0.0, 1.0) * clampf(callout_timer / 0.35, 0.0, 1.0)
				var c_col := Color(callout_color.r, callout_color.g, callout_color.b, 0.92 * env)
				_draw_text_shadow(font, arc_c + Vector2(-50.0, -56.0), callout_text, 11, c_col)

			# 4. Target-Lock Brackets & 0.8s Boss Projectile Telegraph Lines
			for ob in near_obstacles:
				var top_pt: Vector2 = ob["top"]
				var bot_pt: Vector2 = ob["bot"]
				var ob_col := Color(base_col.r, base_col.g, base_col.b, 0.30)
				draw_line(top_pt + Vector2(-8.0, 0.0), top_pt + Vector2(8.0, 0.0), ob_col, 1.2, true)
				draw_line(bot_pt + Vector2(-8.0, 0.0), bot_pt + Vector2(8.0, 0.0), ob_col, 1.2, true)

			if in_boss and boss_screen.x > -100.0:
				_draw_target_brackets(boss_screen, boss_radius_px, Color(1.0, 0.62, 0.18, 0.62), 14.0)
				_draw_text_shadow(font, boss_screen + Vector2(-boss_radius_px, -boss_radius_px - 8.0), boss_tag, 11, Color(1.0, 0.76, 0.34, 0.78))

			for h_pt in hazards:
				if h_pt is Vector2:
					_draw_target_brackets(h_pt, 18.0, Color(1.0, 0.56, 0.20, 0.76), 6.0)

			for tg in telegraphs:
				var from_pt: Vector2 = tg["from"]
				var to_pt: Vector2 = tg["to"]
				var prog: float = float(tg["progress"])
				var pulse := 0.55 + 0.45 * sin(anim_time * 24.0)
				var warn_col := Color(1.0, 0.48, 0.18, clampf(0.45 + prog * 0.45, 0.0, 0.90) * pulse)
				draw_dashed_line(from_pt, to_pt, warn_col, 1.6, 8.0, true)
				var lock_r := lerpf(28.0, 12.0, prog)
				_draw_target_brackets(from_pt, lock_r, warn_col, 6.0)

		# 5. SpaceX-Adapted Lower Mission Telemetry Console (All Playable Modes)
		if show_spacex_hud:
			_draw_spacex_telemetry_hud(vp, font, base_col, hud_col, dim_col)

		# 6. Critical Crosswind Visor Alert Banner
		if critical_crosswind_active:
			var pulse := 0.60 + 0.40 * sin(anim_time * 18.0)
			var alert_col := Color(1.0, 0.28, 0.20, 0.94 * pulse)
			var box_w := 252.0
			var box_r := Rect2(Vector2(vp.x * 0.5 - box_w * 0.5, 22.0), Vector2(box_w, 28.0))
			draw_rect(box_r, Color(0.18, 0.03, 0.04, 0.74 * pulse), true)
			draw_rect(box_r, alert_col, false, 1.6)
			_draw_text_shadow(font, Vector2(box_r.position.x + 26.0, box_r.position.y + 19.0), "CRITICAL CROSSWIND", 14, alert_col)

	func _draw_spacex_telemetry_hud(vp: Vector2, font: Font, base_col: Color, hud_col: Color, dim_col: Color) -> void:
		var is_bare := (GameState.equipment_tier == "bare")

		# 1. Subtle 70px soft bottom vignette gradient (alpha 0.0 -> 0.28, zero intrusive dark bar)
		var vig_top := vp.y - 70.0
		var vig_pts := PackedVector2Array([
			Vector2(0.0, vig_top),
			Vector2(vp.x, vig_top),
			Vector2(vp.x, vp.y),
			Vector2(0.0, vp.y),
		])
		var vig_cols := PackedColorArray([
			Color(0.02, 0.04, 0.08, 0.0),
			Color(0.02, 0.04, 0.08, 0.0),
			Color(0.02, 0.04, 0.08, 0.28),
			Color(0.02, 0.04, 0.08, 0.28),
		])
		draw_polygon(vig_pts, vig_cols)

		# 2. Lower-Center Massive Score & HI-SCORE (Always Visible in Bare & Suited Modes)
		var center_x := vp.x * 0.5
		var score_str := "%04d" % score
		var score_w := font.get_string_size(score_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		_draw_text_shadow(font, Vector2(center_x - score_w * 0.5, vp.y - 34.0), score_str, 36, Color(0.98, 0.99, 1.0, 0.98))

		var hi_str := "HI %04d" % hi_score
		var hi_w := font.get_string_size(hi_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_draw_text_shadow(font, Vector2(center_x - hi_w * 0.5, vp.y - 14.0), hi_str, 11, Color(0.76, 0.92, 1.0, 0.84))

		# Strict equipment gating: in bare mode, hide all IASA instruments & telemetry
		var safe_x := clampf(vp.x * 0.02, 20.0, 38.0)
		if is_bare:
			if is_freeplay:
				var fp_hdr := "EARTH FREEPLAY  ·  HI %04d" % hi_score
				_draw_text_shadow(font, Vector2(safe_x, 32.0), fp_hdr, 14, Color(0.95, 0.98, 1.0, 0.92))
				for hi in range(max_hull):
					var is_lost_anim := (heart_shake_timer > 0.0 and hi == last_lost_heart_idx)
					var shake_x := sin(heart_shake_timer * 34.0) * 3.5 * heart_shake_timer if is_lost_anim else 0.0
					var hc := Vector2(safe_x + 10.0 + float(hi) * 28.0 + shake_x, 54.0)
					_draw_heart_icon(hc, 10.0, hi < hull, heart_shake_timer if is_lost_anim else 0.0)
				if weather_notice_timer > 0.0 and not weather_notice_text.is_empty():
					var w_age := weather_notice_duration - weather_notice_timer
					var w_env := clampf(w_age / 0.35, 0.0, 1.0) * clampf(weather_notice_timer / 0.65, 0.0, 1.0)
					_draw_text_shadow(font, Vector2(safe_x, 82.0), "WEATHER: %s" % weather_notice_text, 11, Color(0.84, 0.95, 1.0, 0.90 * w_env))
			return

		# Top-Left Compact World + HI-SCORE Header (Suited Mode)
		var hdr_txt := "%s  ·  HI %04d" % [("EARTH FREEPLAY" if is_freeplay else planet_name), hi_score]
		_draw_text_shadow(font, Vector2(safe_x, 32.0), hdr_txt, 14, Color(0.92, 0.96, 1.0, 0.90))
		if in_boss and not boss_name.is_empty():
			_draw_text_shadow(font, Vector2(safe_x, 52.0), "%s · P%d" % [boss_name.to_upper(), boss_phase], 11, Color(1.0, 0.76, 0.32, 0.90))
		elif is_freeplay:
			_draw_text_shadow(font, Vector2(safe_x, 52.0), "%s · %d M" % [freeplay_biome_name.to_upper(), freeplay_distance_m], 11, Color(0.55, 0.92, 1.0, 0.88))
			if weather_notice_timer > 0.0 and not weather_notice_text.is_empty():
				var w_age2 := weather_notice_duration - weather_notice_timer
				var w_env2 := clampf(w_age2 / 0.35, 0.0, 1.0) * clampf(weather_notice_timer / 0.65, 0.0, 1.0)
				_draw_text_shadow(font, Vector2(safe_x, 70.0), "WEATHER: %s" % weather_notice_text, 11, Color(0.84, 0.95, 1.0, 0.90 * w_env2))

		# 3. Left True 180-degree Half-Circle Gauges (Upper semi-circles PI -> TAU)
		var baseline_y := vp.y - 24.0
		var spd_c := Vector2(safe_x + 42.0, baseline_y)
		var alt_c := Vector2(safe_x + 144.0, baseline_y)
		var spd_ratio := clampf(speed_kmh / maxf(speed_max_kmh, 60.0), 0.0, 1.0)
		var is_mach := (speed_kmh >= 1235.0)
		var spd_unit := "MACH %.2f" % (speed_kmh / 1234.8) if is_mach else "KM/H"
		var spd_col := Color(1.0, 0.80, 0.24) if is_mach else Color(0.32, 0.92, 1.0)
		_draw_half_dome_gauge(font, spd_c, 42.0, spd_ratio, "%d" % int(round(speed_kmh)), spd_unit, "SPEED", spd_col)
		_draw_half_dome_gauge(font, alt_c, 42.0, clampf(altitude_km / 24.0, 0.0, 1.0), "%.1f" % altitude_km, "KM", "ALTITUDE", Color(0.45, 0.96, 0.78))

		# Supersonic / Freeplay-Suited Callout Banner (when full JARVIS visor is off)
		if (not show_iasa_visor) and callout_timer > 0.0 and not callout_text.is_empty():
			var age_fp := callout_duration - callout_timer
			var env_fp := clampf(age_fp / 0.15, 0.0, 1.0) * clampf(callout_timer / 0.35, 0.0, 1.0)
			var cw := font.get_string_size(callout_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			_draw_text_shadow(font, Vector2(center_x - cw * 0.5, 42.0), callout_text, 13, Color(callout_color.r, callout_color.g, callout_color.b, 0.96 * env_fp))

		# 4. Clean Uninterrupted Stage Progress Arc Framing Lower-Center Score
		var arc_span := clampf(vp.x - 460.0, 210.0, 420.0)
		var arc_r := 340.0
		var arc_center := Vector2(center_x, vp.y + arc_r - 78.0)
		var half_ang := clampf((arc_span * 0.5) / arc_r, 0.24, 0.62)
		var a_start := -PI * 0.5 - half_ang
		var a_end := -PI * 0.5 + half_ang
		draw_arc(arc_center, arc_r, a_start, a_end, 28, Color(1.0, 1.0, 1.0, 0.25), 2.0, true)
		var prog := clampf(fmod(float(freeplay_distance_m), 520.0) / 520.0, 0.0, 1.0) if is_freeplay else clampf(stage_progress, 0.0, 1.0)
		if prog > 0.01:
			draw_arc(arc_center, arc_r, a_start, lerpf(a_start, a_end, prog), 24, Color(0.58, 0.96, 1.0, 0.90), 2.8, true)
		var has_boss_end := (not is_freeplay) and bool(PlanetsData.get_planet(GameState.current_planet_id).get("has_boss", false))
		if has_boss_end:
			var boss_pt := arc_center + Vector2(cos(a_end), sin(a_end)) * arc_r
			var boss_lit := in_boss or prog >= 0.95
			draw_circle(boss_pt, 3.2, Color(1.0, 0.78, 0.32, 0.96) if boss_lit else Color(0.75, 0.92, 1.0, 0.72))
			var blw := font.get_string_size("BOSS", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			_draw_text_shadow(font, boss_pt + Vector2(-blw * 0.5, -7.0), "BOSS", 8, Color(1.0, 0.84, 0.42, 0.95 if boss_lit else 0.72))

		# 5. Right-Side Borderless Translucent Telemetry (Nudged left of DBG button)
		var rx := vp.x - 84.0
		var p_txt := "0 atm" if pressure_atm < 0.0005 else ("%.3f atm" % pressure_atm if pressure_atm < 0.1 else "%.1f atm" % pressure_atm)
		var line1 := "%s  ·  G %.2f m/s²  |  WT %.1f kg" % [("EARTH" if is_freeplay else planet_name), gravity, weight_kg]
		var line2 := "PRESS %s  |  HULL %d/%d" % [p_txt, hull, max_hull]
		var status_txt := "NOMINAL"
		var status_col := Color(0.55, 0.96, 0.82, 0.92)
		if not powerup_tags.is_empty():
			status_txt = str(powerup_tags[0].get("label", "ACTIVE"))
			status_col = powerup_tags[0].get("color", status_col)
		elif critical_crosswind_active:
			status_txt = "CROSSWIND BUFFET"
			status_col = Color(1.0, 0.42, 0.28, 0.96)
		var line3 := "SYS: %s" % status_txt

		_draw_right_aligned_shadow(font, Vector2(rx, vp.y - 52.0), line1, 10, Color(0.72, 0.94, 1.0, 0.88))
		_draw_right_aligned_shadow(font, Vector2(rx, vp.y - 36.0), line2, 10, Color(0.94, 0.97, 1.0, 0.86))
		_draw_right_aligned_shadow(font, Vector2(rx, vp.y - 20.0), line3, 10, status_col)

	func _draw_half_dome_gauge(font: Font, center: Vector2, r: float, ratio: float, val_txt: String, unit_txt: String, title_txt: String, col: Color) -> void:
		# True 180-degree upper semi-circle (PI = 180 deg left -> 1.5*PI top -> TAU = 360 deg right)
		draw_line(center + Vector2(-r, 0.0), center + Vector2(r, 0.0), Color(1.0, 1.0, 1.0, 0.20), 1.2, true)
		draw_arc(center, r, PI, TAU, 24, Color(1.0, 1.0, 1.0, 0.25), 3.2, true)
		if ratio > 0.01:
			draw_arc(center, r, PI, lerpf(PI, TAU, clampf(ratio, 0.0, 1.0)), 22, col, 4.0, true)
		var vw := font.get_string_size(val_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_draw_text_shadow(font, center + Vector2(-vw * 0.5, -14.0), val_txt, 16, Color(0.98, 0.99, 1.0, 0.98))
		var uw := font.get_string_size(unit_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		_draw_text_shadow(font, center + Vector2(-uw * 0.5, -3.0), unit_txt, 8, Color(0.76, 0.92, 1.0, 0.84))
		var tw := font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		_draw_text_shadow(font, center + Vector2(-tw * 0.5, 13.0), title_txt, 9, Color(col.r, col.g, col.b, 0.90))

	func _draw_right_aligned_shadow(font: Font, right_pos: Vector2, txt: String, sz: int, col: Color) -> void:
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		_draw_text_shadow(font, Vector2(right_pos.x - w, right_pos.y), txt, sz, col)

	func _draw_target_brackets(center: Vector2, half_sz: float, col: Color, arm: float) -> void:
		var tl := center + Vector2(-half_sz, -half_sz)
		var tr := center + Vector2(half_sz, -half_sz)
		var bl := center + Vector2(-half_sz, half_sz)
		var br := center + Vector2(half_sz, half_sz)
		draw_line(tl, tl + Vector2(arm, 0.0), col, 1.4, true)
		draw_line(tl, tl + Vector2(0.0, arm), col, 1.4, true)
		draw_line(tr, tr + Vector2(-arm, 0.0), col, 1.4, true)
		draw_line(tr, tr + Vector2(0.0, arm), col, 1.4, true)
		draw_line(bl, bl + Vector2(arm, 0.0), col, 1.4, true)
		draw_line(bl, bl + Vector2(0.0, -arm), col, 1.4, true)
		draw_line(br, br + Vector2(-arm, 0.0), col, 1.4, true)
		draw_line(br, br + Vector2(0.0, -arm), col, 1.4, true)

	func _draw_heart_icon(center: Vector2, sz: float, filled: bool, flash: float) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0.0, sz * 0.95),
			center + Vector2(-sz * 1.02, sz * 0.12),
			center + Vector2(-sz * 1.05, -sz * 0.42),
			center + Vector2(-sz * 0.55, -sz * 0.85),
			center + Vector2(0.0, -sz * 0.40),
			center + Vector2(sz * 0.55, -sz * 0.85),
			center + Vector2(sz * 1.05, -sz * 0.42),
			center + Vector2(sz * 1.02, sz * 0.12),
		])
		if filled:
			var sh_pts := PackedVector2Array()
			for p in pts:
				sh_pts.append(p + Vector2(1.2, 1.4))
			draw_colored_polygon(sh_pts, Color(0.04, 0.08, 0.14, 0.45))
			draw_colored_polygon(pts, Color(0.98, 0.34, 0.38, 0.98))
			draw_circle(center + Vector2(-sz * 0.42, -sz * 0.40), sz * 0.19, Color(1.0, 0.92, 0.94, 0.85))
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(0.18, 0.08, 0.12, 0.72), 1.5, true)
		else:
			if flash > 0.01:
				draw_colored_polygon(pts, Color(1.0, 0.44, 0.44, 0.52 * flash))
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(1.0, 0.52, 0.52, 0.85) if flash > 0.01 else Color(1.0, 1.0, 1.0, 0.42), 1.5, true)


	func _draw_text_shadow(font: Font, pos: Vector2, txt: String, sz: int, col: Color) -> void:
		draw_string(font, pos + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.02, 0.04, 0.08, col.a * 0.72))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


var _act_one_hidden: bool = true
var _can_pause: bool = false

var _hud_root: MarginContainer
var _visor_vignette: ColorRect
var _visor_vignette_mat: ShaderMaterial
var _visor_canvas: _VisorCanvas
var _moon_hints: Control
var _moon_hint_timer: float = 0.0

# Cinema overlay (Act II+ & Freeplay Intro Hold-to-Skip)
var _cinema_overlay: Control
var _cinema_cap_pill: PanelContainer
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
var _freeplay_summary_overlay: Control
var _fp_summary_record_lbl: Label
var _fp_summary_stats_lbl: Label
var _visor_boot_overlay: Control
var _visor_scanline: ColorRect
var _act_one_complete_overlay: Control
var _act_two_unlocked_overlay: Control
var _act_two_complete_overlay: Control
var _act_complete_overlay: Control
var _campaign_credits_overlay: Control
var _act_title_overlay: Control
var _act_roman_lbl: Label
var _act_title_lbl: Label
var _act_badge_lbl: Label
var _act_title_tween: Tween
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
	_freeplay_summary_overlay.visible = false
	_visor_boot_overlay.visible = false
	_act_one_complete_overlay.visible = false
	_act_two_unlocked_overlay.visible = false
	_act_two_complete_overlay.visible = false
	_act_complete_overlay.visible = false
	if _campaign_credits_overlay:
		_campaign_credits_overlay.visible = false
	_act_title_overlay.visible = false
	_top_right_pause_overlay.visible = false
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _process(delta: float) -> void:
	if _visor_canvas and _visor_canvas.visible:
		_visor_canvas.step_spring(delta)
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
	set_hud_mode(is_act_one, false)


func set_hud_mode(is_act_one: bool, is_freeplay: bool) -> void:
	_act_one_hidden = is_act_one
	if _visor_canvas:
		_visor_canvas.show_iasa_visor = not is_act_one and not is_freeplay
		_visor_canvas.show_spacex_hud = true
		_visor_canvas.is_freeplay = is_freeplay
		_visor_canvas.mission_elapsed = 0.0
		_visor_canvas.critical_crosswind_active = false
		_visor_canvas.weather_notice_timer = 0.0
	if is_act_one or is_freeplay:
		if _visor_vignette:
			_visor_vignette.visible = false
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
	_hud_root.visible = vis
	if _visor_vignette:
		_visor_vignette.visible = vis and _visor_canvas != null and _visor_canvas.show_iasa_visor
	if _visor_canvas:
		_visor_canvas.visible = vis
		if vis:
			_visor_canvas.spring_initialized = false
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
	if _visor_canvas == null:
		return
	_visor_canvas.planet_name = str(t.get("planet_name", "Earth")).to_upper()
	_visor_canvas.gravity = float(t.get("gravity", 9.81))
	_visor_canvas.weight_kg = float(t.get("weight_kg", 10.0))
	_visor_canvas.pressure_atm = float(t.get("pressure_atm", 1.0))
	_visor_canvas.target_speed_kmh = float(t.get("speed_kmh", 52.0))
	_visor_canvas.target_speed_max_kmh = float(t.get("speed_max_kmh", 120.0))
	_visor_canvas.altitude_km = float(t.get("altitude_km", 6.2))
	var h := clampf(float(t.get("heat", 0.0)), 0.0, 1.0)
	var t_mode := str(t.get("thermal_mode", "none"))
	_visor_canvas.heat = h
	_visor_canvas.thermal_mode = t_mode
	_visor_canvas.thermal_saturated = bool(t.get("thermal_saturated", false))
	if _visor_vignette_mat and _visor_canvas.show_iasa_visor:
		_visor_vignette_mat.set_shader_parameter("heat_ratio", h)
		_visor_vignette_mat.set_shader_parameter("cryo_mode", 1.0 if t_mode == "cryo" else 0.0)


func update_visor_overlay(data: Dictionary) -> void:
	if _visor_canvas == null:
		return
	_visor_canvas.bird_screen = data.get("bird_screen", _visor_canvas.bird_screen)
	_visor_canvas.near_obstacles = data.get("near_obstacles", [])
	_visor_canvas.boss_screen = data.get("boss_screen", Vector2(-999.0, -999.0))
	_visor_canvas.boss_radius_px = float(data.get("boss_radius_px", 72.0))
	_visor_canvas.boss_tag = str(data.get("boss_tag", ""))
	_visor_canvas.telegraphs = data.get("telegraphs", [])
	_visor_canvas.hazards = data.get("hazards", [])


func update_hull(current: int, max_h: int) -> void:
	if _visor_canvas == null:
		return
	if current < _visor_canvas.hull:
		_visor_canvas.heart_shake_timer = 1.0
		_visor_canvas.last_lost_heart_idx = current
	_visor_canvas.hull = current
	_visor_canvas.max_hull = max_h


func update_score(val: int) -> void:
	if _visor_canvas == null:
		return
	_visor_canvas.score = val
	if val > _visor_canvas.hi_score:
		_visor_canvas.hi_score = val


func set_high_score(val: int) -> void:
	if _visor_canvas:
		_visor_canvas.hi_score = val


func set_freeplay_biome(biome_idx: int, biome_label: String, distance_m: int) -> void:
	if _visor_canvas:
		_visor_canvas.freeplay_biome_idx = biome_idx
		_visor_canvas.freeplay_biome_name = biome_label
		_visor_canvas.freeplay_distance_m = distance_m


func show_freeplay_weather_notice(weather_label: String) -> void:
	if _visor_canvas:
		_visor_canvas.weather_notice_text = weather_label.to_upper()
		_visor_canvas.weather_notice_timer = _visor_canvas.weather_notice_duration


func set_critical_crosswind(active: bool, strength: float) -> void:
	if _visor_canvas:
		_visor_canvas.critical_crosswind_active = active
		_visor_canvas.critical_crosswind_strength = strength


func update_stage_progress(progress: float, in_boss: bool, boss_name: String, boss_phase: int, boss_progress: float) -> void:
	if _visor_canvas == null:
		return
	_visor_canvas.stage_progress = progress
	_visor_canvas.in_boss = in_boss
	_visor_canvas.boss_name = boss_name
	_visor_canvas.boss_phase = boss_phase
	_visor_canvas.boss_progress = boss_progress


func update_powerups(timers: Dictionary) -> void:
	if _visor_canvas == null:
		return
	var tags: Array[Dictionary] = []
	var is_cryo := (_visor_canvas.thermal_mode == "cryo")
	var aero_lbl := "AEROGEL • CRYO SHIELD" if is_cryo else "AEROGEL • HEAT SHIELD"
	var aero_col := Color(0.431, 0.922, 1.0) if is_cryo else Color(1.0, 0.722, 0.302)
	var specs := [
		["iasa_full_suit", "IASA SUIT • MACH 1+", 8.0, Color(1.0, 0.80, 0.24)],
		["gyro_stabilizer", "GYRO • WIND LOCK", 10.0, Color(0.298, 0.910, 1.0)],
		["aerogel_shield", aero_lbl, 12.0, aero_col],
		["ion_boost", "ION BOOST • +LIFT", 8.5, Color(0.361, 1.0, 0.694)],
	]
	for spec in specs:
		var rem: float = float(timers.get(spec[0], 0.0))
		if rem > 0.05:
			tags.append({
				"label": spec[1],
				"ratio": clampf(rem / float(spec[2]), 0.0, 1.0),
				"color": spec[3],
			})
	_visor_canvas.powerup_tags = tags


func show_powerup_callout(kind: String) -> void:
	if _act_one_hidden or _visor_canvas == null:
		return
	var txt := ""
	var col := Color(0.298, 0.910, 1.0)
	var dur := 1.6
	match kind:
		"gyro_stabilizer":
			txt = "GYRO ONLINE: WIND & SUCTION NULLIFIED"
			col = Color(0.298, 0.910, 1.0)
		"aerogel_shield":
			txt = "AEROGEL ONLINE: THERMAL INSULATION LOCKED"
			col = Color(0.431, 0.922, 1.0) if _visor_canvas.thermal_mode == "cryo" else Color(1.0, 0.722, 0.302)
			dur = 1.5
		"ion_boost":
			txt = "ION ONLINE: HIGH-LIFT THRUST"
			col = Color(0.361, 1.0, 0.694)
		"nanobot_patch":
			txt = "NANOBOT: +1 HULL"
			col = Color(0.420, 1.0, 0.584)
		"iasa_full_suit":
			txt = "IASA FULL SUIT • MACH 1+ SUPERSONIC"
			col = Color(1.0, 0.80, 0.24)
			dur = 2.0
	if not txt.is_empty():
		_visor_canvas.callout_text = txt
		_visor_canvas.callout_color = col
		_visor_canvas.callout_duration = dur
		_visor_canvas.callout_timer = dur


func show_thermal_saturation_warning(is_cryo: bool) -> void:
	if _act_one_hidden or _visor_canvas == null:
		return
	_visor_canvas.saturation_pulse = 1.0
	if _visor_canvas.callout_timer <= 0.05:
		_visor_canvas.callout_text = "CRYO SATURATION • HULL DRAIN" if is_cryo else "HEAT SATURATION • HULL DRAIN"
		_visor_canvas.callout_color = Color(0.486, 0.933, 1.0) if is_cryo else Color(1.0, 0.306, 0.204)
		_visor_canvas.callout_duration = 1.2
		_visor_canvas.callout_timer = 1.2


func show_gyro_deflect_flash() -> void:
	if _act_one_hidden or _visor_canvas == null:
		return
	if _visor_canvas.callout_timer <= 0.05:
		_visor_canvas.callout_text = "WIND DEFLECTED"
		_visor_canvas.callout_color = Color(0.298, 0.910, 1.0)
		_visor_canvas.callout_duration = 0.85
		_visor_canvas.callout_timer = 0.85


func show_cinema_overlay(caption: String, subtitle: String, skippable: bool) -> void:
	var has_text := not (caption.is_empty() and subtitle.is_empty())
	if _act_one_hidden and not skippable:
		_cinema_overlay.visible = false
		return
	if not has_text and not skippable:
		_cinema_overlay.visible = false
		return
	_cinema_overlay.visible = true
	if _cinema_cap_pill:
		_cinema_cap_pill.visible = has_text and not _act_one_hidden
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


func show_freeplay_summary(final_score: int, hi_score: int, is_new_record: bool, distance_m: int, biomes_count: int) -> void:
	_fp_summary_record_lbl.visible = is_new_record
	_fp_summary_stats_lbl.text = "SCORE: %04d  ·  HI-SCORE: %04d\nDISTANCE: %d m  ·  BIOMES: %d" % [final_score, hi_score, distance_m, biomes_count]
	_freeplay_summary_overlay.visible = true


func hide_freeplay_summary() -> void:
	_freeplay_summary_overlay.visible = false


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
	## Diegetic Visor Reveal: powers on the Curved Holographic Visor for the very first time!
	_act_one_hidden = false
	update_telemetry(telemetry)
	update_hull(3, 3)
	update_score(0)
	update_stage_progress(1.0, false, "", 0, 0.0)
	_hud_root.visible = true
	_visor_vignette.visible = true
	_visor_vignette.modulate.a = 0.0
	_visor_canvas.visible = true
	_visor_canvas.modulate.a = 0.0
	_visor_canvas.queue_redraw()
	_visor_boot_overlay.visible = true
	_visor_boot_overlay.modulate.a = 0.92
	_visor_scanline.position.y = 0.0

	var vp_h := get_viewport().get_visible_rect().size.y
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_visor_vignette, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_visor_canvas, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_visor_scanline, "position:y", vp_h, 0.95).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_visor_boot_overlay, "modulate:a", 0.0, 1.35).set_delay(0.35)
	tw.chain().tween_callback(func(): _visor_boot_overlay.visible = false)


func show_act_three_complete() -> void:
	_act_complete_overlay.visible = true


func hide_act_three_complete() -> void:
	_act_complete_overlay.visible = false


func show_campaign_credits() -> void:
	if _campaign_credits_overlay == null:
		_build_campaign_credits_overlay()
	_campaign_credits_overlay.visible = true


func hide_campaign_credits() -> void:
	if _campaign_credits_overlay:
		_campaign_credits_overlay.visible = false


func _build_campaign_credits_overlay() -> void:
	_campaign_credits_overlay = ColorRect.new()
	_campaign_credits_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_campaign_credits_overlay as ColorRect).color = Color(0.02, 0.03, 0.08, 0.86)
	add_child(_campaign_credits_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_campaign_credits_overlay.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.96)
	sb.border_color = Color(0.98, 0.80, 0.36, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var t1 := Label.new()
	t1.text = "JOURNEY COMPLETE"
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_font_size_override("font_size", 32)
	t1.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
	vb.add_child(t1)

	var t2 := Label.new()
	t2.text = "Acts I–V Cleared · Home to Earth"
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.add_theme_font_size_override("font_size", 15)
	t2.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0))
	vb.add_child(t2)

	var t3 := Label.new()
	t3.text = "Created by Huy Nguyen\nGodot 4.3 · MIT License"
	t3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t3.add_theme_font_size_override("font_size", 14)
	t3.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	vb.add_child(t3)

	var btn := Button.new()
	btn.text = "Return to Title"
	btn.custom_minimum_size = Vector2(200, 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func():
		hide_campaign_credits()
		return_to_title_requested.emit()
	)
	vb.add_child(btn)


func show_act_title_card(act_roman: String, act_subtitle: String, badge_text: String = "") -> void:
	if _act_title_overlay == null:
		return
	if _act_title_tween and _act_title_tween.is_valid():
		_act_title_tween.kill()
	_act_roman_lbl.text = act_roman
	_act_title_lbl.text = act_subtitle
	if _act_badge_lbl:
		_act_badge_lbl.text = badge_text
		_act_badge_lbl.visible = not badge_text.is_empty()
	_act_title_overlay.visible = true
	_act_title_overlay.modulate.a = 0.0
	_act_title_tween = create_tween()
	_act_title_tween.tween_property(_act_title_overlay, "modulate:a", 1.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_act_title_tween.tween_interval(2.0)
	_act_title_tween.tween_property(_act_title_overlay, "modulate:a", 0.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_act_title_tween.tween_callback(func(): _act_title_overlay.visible = false)


func play_act_title_card(roman: String, title: String, badge_text: String = "") -> void:
	show_act_title_card(roman, title, badge_text)


func hide_act_title_card() -> void:
	if _act_title_tween and _act_title_tween.is_valid():
		_act_title_tween.kill()
	if _act_title_overlay:
		_act_title_overlay.visible = false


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
	# 1. Diegetic Iron Man / JARVIS Curved Holographic Visor (Act II+ only; zero opaque boxes)
	_visor_vignette = ColorRect.new()
	_visor_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_vignette_mat = ShaderMaterial.new()
	_visor_vignette_mat.shader = VISOR_VIGNETTE_SHADER
	_visor_vignette.material = _visor_vignette_mat
	_visor_vignette.visible = false
	add_child(_visor_vignette)

	_visor_canvas = _VisorCanvas.new()
	_visor_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_canvas.visible = false
	add_child(_visor_canvas)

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
	_act_title_overlay = CenterContainer.new()
	_act_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_act_title_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_title_overlay.visible = false
	add_child(_act_title_overlay)

	var act_title_vb := VBoxContainer.new()
	act_title_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_title_vb.add_theme_constant_override("separation", 6)
	_act_title_overlay.add_child(act_title_vb)

	_act_roman_lbl = Label.new()
	_act_roman_lbl.text = "ACT II"
	_act_roman_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_roman_lbl.add_theme_font_size_override("font_size", 22)
	_act_roman_lbl.add_theme_color_override("font_color", Color(0.48, 0.91, 1.0))
	act_title_vb.add_child(_act_roman_lbl)

	_act_title_lbl = Label.new()
	_act_title_lbl.text = "CRADLE OF GRAVITY"
	_act_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_title_lbl.add_theme_font_size_override("font_size", 42)
	_act_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.92))
	act_title_vb.add_child(_act_title_lbl)

	_act_badge_lbl = Label.new()
	_act_badge_lbl.text = "COMING SOON"
	_act_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_badge_lbl.add_theme_font_size_override("font_size", 14)
	_act_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	_act_badge_lbl.visible = false
	act_title_vb.add_child(_act_badge_lbl)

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
	_cinema_cap_pill = cap_pill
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

	# 4b. Earth Freeplay Death Summary Modal
	_freeplay_summary_overlay = _build_modal_backdrop()
	add_child(_freeplay_summary_overlay)
	var fp_card := _make_pill_panel(Color(0.05, 0.09, 0.17, 0.96), Color(0.38, 0.92, 0.84, 0.60))
	fp_card.custom_minimum_size = Vector2(440, 230)
	(_freeplay_summary_overlay.get_meta("center") as CenterContainer).add_child(fp_card)
	var fp_vb := VBoxContainer.new()
	fp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	fp_vb.add_theme_constant_override("separation", 12)
	fp_card.add_child(fp_vb)

	var fp_title := Label.new()
	fp_title.text = "FREEPLAY SUMMARY"
	fp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fp_title.add_theme_font_size_override("font_size", 22)
	fp_title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	fp_vb.add_child(fp_title)

	_fp_summary_record_lbl = Label.new()
	_fp_summary_record_lbl.text = "NEW HIGH SCORE!"
	_fp_summary_record_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fp_summary_record_lbl.add_theme_font_size_override("font_size", 16)
	_fp_summary_record_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	_fp_summary_record_lbl.visible = false
	fp_vb.add_child(_fp_summary_record_lbl)

	_fp_summary_stats_lbl = Label.new()
	_fp_summary_stats_lbl.text = "SCORE: 0000"
	_fp_summary_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fp_summary_stats_lbl.add_theme_font_size_override("font_size", 15)
	_fp_summary_stats_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0))
	fp_vb.add_child(_fp_summary_stats_lbl)

	var fp_btns := HBoxContainer.new()
	fp_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	fp_btns.add_theme_constant_override("separation", 12)
	fp_vb.add_child(fp_btns)

	var fp_again := _make_action_button("Fly Again")
	fp_again.pressed.connect(func():
		hide_freeplay_summary()
		retry_requested.emit(false)
	)
	fp_btns.add_child(fp_again)

	var fp_title_btn := _make_action_button("Title")
	fp_title_btn.pressed.connect(func():
		hide_freeplay_summary()
		return_to_title_requested.emit()
	)
	fp_btns.add_child(fp_title_btn)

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

	var a3_btns := HBoxContainer.new()
	a3_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	a3_btns.add_theme_constant_override("separation", 12)
	avb.add_child(a3_btns)

	var chap_btn := _make_action_button("Chapters")
	chap_btn.pressed.connect(func():
		hide_act_three_complete()
		open_chapters_requested.emit()
	)
	a3_btns.add_child(chap_btn)

	var done_btn := _make_action_button("Title")
	done_btn.pressed.connect(func():
		hide_act_three_complete()
		return_to_title_requested.emit()
	)
	a3_btns.add_child(done_btn)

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
