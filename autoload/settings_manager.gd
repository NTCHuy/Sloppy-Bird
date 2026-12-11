extends Node
## Persistent Graphics Settings Manager optimized for mid-range Android phones
## (e.g. Redmi Note 13) as well as desktop, persisted to user://settings.cfg.

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"

enum Preset {
	LOW,
	MEDIUM,
	HIGH,
	CUSTOM,
}

enum GlowQuality {
	OFF,
	LOW,
	ON,
}

var current_preset: int = Preset.MEDIUM
var render_scale: float = 0.80
var msaa_mode: int = Viewport.MSAA_DISABLED
var glow_quality: int = GlowQuality.LOW
var particle_density: float = 0.65
var target_fps: int = 60
var show_fps: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	call_deferred("apply_all")


func apply_preset(preset: int) -> void:
	current_preset = preset
	match preset:
		Preset.LOW:
			render_scale = 0.65
			msaa_mode = Viewport.MSAA_DISABLED
			glow_quality = GlowQuality.OFF
			particle_density = 0.35
			target_fps = 60
		Preset.MEDIUM:
			render_scale = 0.80
			msaa_mode = Viewport.MSAA_DISABLED
			glow_quality = GlowQuality.LOW
			particle_density = 0.65
			target_fps = 60
		Preset.HIGH:
			render_scale = 1.0
			msaa_mode = Viewport.MSAA_2X
			glow_quality = GlowQuality.ON
			particle_density = 1.0
			target_fps = 60
	apply_all()
	save_settings()


func set_render_scale(val: float) -> void:
	render_scale = clampf(val, 0.50, 1.0)
	_recompute_preset()
	apply_all()
	save_settings()


func set_msaa_mode(mode: int) -> void:
	msaa_mode = mode
	_recompute_preset()
	apply_all()
	save_settings()


func set_glow_quality(q: int) -> void:
	glow_quality = q
	_recompute_preset()
	apply_all()
	save_settings()


func set_particle_density(mult: float) -> void:
	particle_density = clampf(mult, 0.20, 1.0)
	_recompute_preset()
	apply_all()
	save_settings()


func set_target_fps(fps: int) -> void:
	target_fps = 30 if fps <= 30 else 60
	_recompute_preset()
	apply_all()
	save_settings()


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	apply_all()
	save_settings()


func apply_all() -> void:
	var tree := get_tree()
	if tree and tree.root:
		tree.root.scaling_3d_scale = render_scale
		tree.root.msaa_3d = msaa_mode as Viewport.MSAA
	Engine.max_fps = target_fps
	settings_changed.emit()


func apply_to_environment(env: Environment) -> void:
	if env == null:
		return
	match glow_quality:
		GlowQuality.OFF:
			env.glow_enabled = false
		GlowQuality.LOW:
			env.glow_enabled = true
			env.glow_intensity = 0.14
			env.glow_strength = 0.42
			env.glow_bloom = 0.01
		GlowQuality.ON:
			env.glow_enabled = true
			env.glow_intensity = 0.22
			env.glow_strength = 0.52
			env.glow_bloom = 0.02


func is_low_or_medium() -> bool:
	return current_preset == Preset.LOW or current_preset == Preset.MEDIUM or particle_density <= 0.70


func apply_to_sun_light(light: DirectionalLight3D) -> void:
	if light == null:
		return
	var is_mobile := OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]
	light.shadow_enabled = (current_preset == Preset.HIGH) and not is_mobile


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "preset", current_preset)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "msaa_mode", msaa_mode)
	cfg.set_value("graphics", "glow_quality", glow_quality)
	cfg.set_value("graphics", "particle_density", particle_density)
	cfg.set_value("graphics", "target_fps", target_fps)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		var is_mobile := OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]
		apply_preset(Preset.MEDIUM if is_mobile else Preset.HIGH)
		return
	render_scale = float(cfg.get_value("graphics", "render_scale", 0.80))
	msaa_mode = int(cfg.get_value("graphics", "msaa_mode", Viewport.MSAA_DISABLED))
	glow_quality = int(cfg.get_value("graphics", "glow_quality", GlowQuality.LOW))
	particle_density = float(cfg.get_value("graphics", "particle_density", 0.65))
	target_fps = int(cfg.get_value("graphics", "target_fps", 60))
	show_fps = bool(cfg.get_value("graphics", "show_fps", false))
	_recompute_preset()


func _recompute_preset() -> void:
	if is_equal_approx(render_scale, 0.65) and msaa_mode == Viewport.MSAA_DISABLED and glow_quality == GlowQuality.OFF and is_equal_approx(particle_density, 0.35) and target_fps == 60:
		current_preset = Preset.LOW
	elif is_equal_approx(render_scale, 0.80) and msaa_mode == Viewport.MSAA_DISABLED and glow_quality == GlowQuality.LOW and is_equal_approx(particle_density, 0.65) and target_fps == 60:
		current_preset = Preset.MEDIUM
	elif is_equal_approx(render_scale, 1.0) and msaa_mode == Viewport.MSAA_2X and glow_quality == GlowQuality.ON and is_equal_approx(particle_density, 1.0) and target_fps == 60:
		current_preset = Preset.HIGH
	else:
		current_preset = Preset.CUSTOM
