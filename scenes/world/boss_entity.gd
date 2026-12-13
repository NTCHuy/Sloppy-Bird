class_name BossEntity
extends Node3D
## Planet-Native Multi-Phase Environmental Bosses (Mars, Venus, Jupiter, Saturn, Neptune).
## Sky-inspired non-violent encounter: dodge storm hazards while flying through glowing
## Resonance Rings to calm the storm across 3 phases.

signal phase_changed(phase: int, progress: float)
signal ring_resonated(phase: int, rings_done: int, rings_total: int)
signal boss_calmed

var boss_id: String = ""
var boss_name: String = ""
var active: bool = false
var current_phase: int = 1
var rings_in_phase: int = 0
const RINGS_PER_PHASE := 3
const TOTAL_PHASES := 3
const TELEGRAPH_DURATION := 0.8

var _time: float = 0.0
var _visual_root: Node3D
var _spin_parts: Array[Node3D] = []
var _hazard_timer: float = 0.0
var _ring_timer: float = 0.0
var _hazards: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _resonance_rings: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _calming: bool = false
var _calm_fade: float = 1.0
var _vortex_cooldown: float = 3.2
var _vortex_telegraph: float = 0.0
var _vortex_pull_timer: float = 0.0

# Cached shared meshes & materials per encounter (zero runtime allocations)
var _hazard_mesh: Mesh
var _hazard_mat: StandardMaterial3D
var _ring_mesh: TorusMesh
var _ring_mat: StandardMaterial3D
var _telegraph_mesh: SphereMesh
var _telegraph_mat: StandardMaterial3D


func _ready() -> void:
	_rng.randomize()


func configure(p_boss_id: String, p_boss_name: String) -> void:
	boss_id = p_boss_id
	boss_name = p_boss_name
	current_phase = 1
	rings_in_phase = 0
	active = false
	_calming = false
	_calm_fade = 1.0
	_hazard_timer = 1.45
	_ring_timer = 0.8
	_vortex_cooldown = 3.2
	_vortex_telegraph = 0.0
	_vortex_pull_timer = 0.0
	_clear_spawned()
	_build_cached_assets()
	_build_boss_visuals()


func start_encounter() -> void:
	active = true
	phase_changed.emit(current_phase, 0.0)


func step_boss(delta: float, bird: SloppyBird, camera: Camera3D = null) -> void:
	_time += delta
	# Anchor environmental storm cleanly near ~82%-85% right edge of viewport
	var target_x := bird.global_position.x + 14.8
	if camera != null and is_instance_valid(camera):
		var vp := camera.get_viewport()
		if vp:
			var vr := vp.get_visible_rect().size
			var aspect := vr.x / maxf(vr.y, 1.0)
			var half_h := absf(camera.global_position.z) * tan(deg_to_rad(camera.fov * 0.5))
			var half_w := half_h * aspect
			target_x = clampf(bird.global_position.x + 4.6 + half_w * 0.66, bird.global_position.x + 12.8, bird.global_position.x + 17.0)
	global_position.x = lerpf(global_position.x + bird.velocity.x * delta, target_x, clampf(delta * 8.0, 0.0, 1.0))
	global_position.y = sin(_time * 1.1) * 0.85
	global_position.z = 0.0

	# Animate swirling storm geometry + subtle wind-up pulse when telegraphing
	var spin_mult := (1.0 + float(current_phase - 1) * 0.40) * _calm_fade
	for i in range(_spin_parts.size()):
		var part := _spin_parts[i]
		if is_instance_valid(part):
			part.rotation.y += delta * (1.2 + float(i) * 0.35) * spin_mult
			if boss_id in ["great_red_spot", "great_dark_spot", "rogue_magnetar_probe", "singularity_core"]:
				part.rotation.z -= delta * (1.8 if boss_id == "singularity_core" else 1.4) * spin_mult

	if _calming:
		_calm_fade = maxf(_calm_fade - delta * 0.55, 0.0)
		scale = Vector3.ONE * maxf(_calm_fade, 0.01)
		return

	if not active:
		return

	var is_rebalanced := boss_id in ["dust_devil_colossus", "sulfuric_super_cell", "great_red_spot", "cryovolcano_geyser", "great_dark_spot", "rogue_magnetar_probe", "singularity_core"]
	var max_concurrent := (1 if current_phase == 1 else 2) if is_rebalanced else 4

	if boss_id in ["great_dark_spot", "rogue_magnetar_probe", "singularity_core"]:
		if _vortex_telegraph > 0.0:
			_vortex_telegraph -= delta
			if _vortex_telegraph <= 0.0:
				_vortex_pull_timer = 1.65 if boss_id == "singularity_core" else 1.55
		elif _vortex_pull_timer > 0.0:
			_vortex_pull_timer -= delta
			if bird.gyro_timer <= 0.0:
				var pull_y := 2.8 if boss_id == "singularity_core" else (2.4 if boss_id == "rogue_magnetar_probe" else 2.2)
				var pull_x := 1.85 if boss_id == "singularity_core" else (1.5 if boss_id == "rogue_magnetar_probe" else 1.35)
				bird.velocity.y += clampf((global_position.y - bird.global_position.y) * pull_y, -3.8, 3.8) * delta
				bird.velocity.x += pull_x * delta
		else:
			_vortex_cooldown -= delta
			if _vortex_cooldown <= 0.0:
				_vortex_telegraph = TELEGRAPH_DURATION
				_vortex_cooldown = maxf(4.6 - float(current_phase) * 0.45, 3.2)

	_hazard_timer -= delta
	if _hazard_timer <= 0.0:
		if (_hazards.size() + _telegraphs.size()) < max_concurrent:
			_queue_hazard_telegraph(bird)
		_hazard_timer = maxf(2.15 - float(current_phase) * 0.25, 1.45) if is_rebalanced else maxf(1.55 - float(current_phase) * 0.24, 0.82)

	_update_telegraphs(delta)
	if not _telegraphs.is_empty():
		scale = Vector3.ONE * (1.0 + sin(_time * 18.0) * 0.035)
	else:
		scale = Vector3.ONE

	# Spawn glowing Sky-style Resonance Rings for Sloppy Bird to fly through
	_ring_timer -= delta
	if _ring_timer <= 0.0 and _resonance_rings.size() < 2:
		_spawn_resonance_ring(bird)
		_ring_timer = 2.65

	_update_hazards(delta, bird)
	_update_rings(delta, bird)


func collect_visor_overlay_data(camera: Camera3D) -> Dictionary:
	var out := {
		"boss_screen": Vector2(-999.0, -999.0),
		"boss_radius_px": 72.0,
		"boss_tag": "%s · P%d" % [boss_name.to_upper(), current_phase],
		"telegraphs": [],
		"hazards": [],
	}
	if camera == null:
		return out
	var b_pos := global_position
	if not camera.is_position_behind(b_pos):
		out["boss_screen"] = camera.unproject_position(b_pos)
	var tgs: Array[Dictionary] = []
	for tg in _telegraphs:
		var tx: float = float(tg.get("x", global_position.x - 1.6)) if bool(tg.get("fixed_x", false)) else (global_position.x - 1.6)
		var from_w := Vector3(tx, float(tg["y"]), 0.0)
		var v: Vector2 = tg["vel"]
		var proj_t := 1.4 if bool(tg.get("fixed_x", false)) else 1.1
		var to_w := from_w + Vector3(v.x * proj_t, v.y * proj_t, 0.0)
		if not camera.is_position_behind(from_w) and not camera.is_position_behind(to_w):
			tgs.append({
				"from": camera.unproject_position(from_w),
				"to": camera.unproject_position(to_w),
				"progress": 1.0 - clampf(float(tg["time_left"]) / float(tg["duration"]), 0.0, 1.0),
			})
	if boss_id in ["great_dark_spot", "rogue_magnetar_probe", "singularity_core"] and _vortex_telegraph > 0.0:
		var vp_prog := 1.0 - clampf(_vortex_telegraph / TELEGRAPH_DURATION, 0.0, 1.0)
		for sign_y in [-1.0, 1.0]:
			var v_from := Vector3(global_position.x - 9.5, global_position.y + sign_y * 2.8, 0.0)
			if not camera.is_position_behind(v_from) and not camera.is_position_behind(b_pos):
				tgs.append({
					"from": camera.unproject_position(v_from),
					"to": camera.unproject_position(b_pos),
					"progress": vp_prog,
				})
	out["telegraphs"] = tgs
	var h_pts: Array[Vector2] = []
	for h in _hazards:
		var n: MeshInstance3D = h["node"]
		if is_instance_valid(n) and not camera.is_position_behind(n.global_position):
			h_pts.append(camera.unproject_position(n.global_position))
	out["hazards"] = h_pts
	return out


func _build_cached_assets() -> void:
	var h_mat := StandardMaterial3D.new()
	match boss_id:
		"dust_devil_colossus":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.62
			cyl.bottom_radius = 0.34
			cyl.height = 1.45
			cyl.radial_segments = 8
			_hazard_mesh = cyl
			h_mat.albedo_color = Color(0.88, 0.42, 0.24)
			h_mat.emission_enabled = true
			h_mat.emission = Color(0.95, 0.45, 0.20)
			h_mat.emission_energy_multiplier = 0.65
		"sulfuric_super_cell":
			var orb := SphereMesh.new()
			orb.radius = 0.66
			orb.height = 1.32
			orb.radial_segments = 12
			orb.rings = 8
			_hazard_mesh = orb
			h_mat.albedo_color = Color(1.0, 0.76, 0.22)
			h_mat.emission_enabled = true
			h_mat.emission = Color(1.0, 0.82, 0.28)
			h_mat.emission_energy_multiplier = 1.2
		"great_red_spot":
			var bolt := BoxMesh.new()
			bolt.size = Vector3(1.85, 0.34, 0.34)
			_hazard_mesh = bolt
			h_mat.albedo_color = Color(1.0, 0.86, 0.38)
			h_mat.emission_enabled = true
			h_mat.emission = Color(1.0, 0.42, 0.16)
			h_mat.emission_energy_multiplier = 1.6
		"cryovolcano_geyser":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.12
			cone.bottom_radius = 0.56
			cone.height = 2.2
			cone.radial_segments = 10
			_hazard_mesh = cone
			h_mat.albedo_color = Color(0.76, 0.96, 1.0)
			h_mat.emission_enabled = true
			h_mat.emission = Color(0.45, 0.90, 1.0)
			h_mat.emission_energy_multiplier = 1.35
		"rogue_magnetar_probe":
			var mag_bolt := BoxMesh.new()
			mag_bolt.size = Vector3(1.65, 0.42, 0.42)
			_hazard_mesh = mag_bolt
			h_mat.albedo_color = Color(1.0, 0.62, 0.24)
			h_mat.emission_enabled = true
			h_mat.emission = Color(1.0, 0.34, 0.18)
			h_mat.emission_energy_multiplier = 1.5
		"singularity_core":
			var lens_orb := SphereMesh.new()
			lens_orb.radius = 0.62
			lens_orb.height = 1.24
			lens_orb.radial_segments = 10
			lens_orb.rings = 8
			_hazard_mesh = lens_orb
			h_mat.albedo_color = Color(0.76, 0.42, 1.0)
			h_mat.emission_enabled = true
			h_mat.emission = Color(1.0, 0.68, 0.22)
			h_mat.emission_energy_multiplier = 1.65
		_:
			var shard := PrismMesh.new()
			shard.size = Vector3(1.25, 0.58, 0.58)
			_hazard_mesh = shard
			h_mat.albedo_color = Color(0.84, 0.96, 1.0)
			h_mat.emission_enabled = true
			h_mat.emission = Color(0.46, 0.72, 1.0)
			h_mat.emission_energy_multiplier = 1.45
	_hazard_mat = h_mat

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 1.15
	_ring_mesh.outer_radius = 1.38
	_ring_mesh.rings = 24
	_ring_mesh.ring_segments = 10
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1.0, 0.92, 0.58)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.86, 0.42)
	_ring_mat.emission_energy_multiplier = 2.0

	_telegraph_mesh = SphereMesh.new()
	_telegraph_mesh.radius = 0.42
	_telegraph_mesh.height = 0.84
	_telegraph_mesh.radial_segments = 10
	_telegraph_mesh.rings = 6
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.albedo_color = Color(0.42, 0.94, 1.0) if boss_id == "cryovolcano_geyser" else (Color(0.82, 0.50, 1.0) if boss_id == "singularity_core" else (Color(0.56, 0.82, 1.0) if boss_id in ["great_dark_spot", "rogue_magnetar_probe"] else Color(1.0, 0.66, 0.24)))


func _pick_fair_y(bird: SloppyBird) -> float:
	var candidate := clampf(bird.global_position.y + _rng.randf_range(-2.2, 2.2), -3.6, 4.4)
	for _try in range(4):
		var too_close := false
		for h in _hazards:
			var n: MeshInstance3D = h["node"]
			if is_instance_valid(n) and absf(n.global_position.y - candidate) < 3.4:
				too_close = true
				break
		if not too_close:
			for tg in _telegraphs:
				if absf(float(tg["y"]) - candidate) < 3.4:
					too_close = true
					break
		if not too_close:
			return candidate
		candidate = clampf(candidate + (3.5 if candidate < 0.4 else -3.5), -3.6, 4.4)
	return candidate


func _queue_hazard_telegraph(bird: SloppyBird) -> void:
	var vx := -3.9 - float(current_phase) * 0.55
	var vy := 0.0
	var radius := 0.72
	var start_y := _pick_fair_y(bird)
	var start_x := global_position.x - 1.6
	var fixed_x := false
	var spin := true

	match boss_id:
		"dust_devil_colossus":
			vx = -3.9 - float(current_phase) * 0.55
			radius = 0.74
		"sulfuric_super_cell":
			vx = -3.7 - float(current_phase) * 0.50
			vy = _rng.randf_range(-0.55, 0.55)
			radius = 0.68
		"great_red_spot":
			vx = -4.3 - float(current_phase) * 0.55
			radius = 0.68
			spin = false
		"cryovolcano_geyser":
			fixed_x = true
			start_x = bird.global_position.x + _rng.randf_range(8.5, 13.0)
			for _try in range(4):
				var x_busy := false
				for tg in _telegraphs:
					if absf(float(tg.get("x", 0.0)) - start_x) < 4.2:
						x_busy = true
						break
				if not x_busy:
					for h in _hazards:
						var hn: MeshInstance3D = h["node"]
						if is_instance_valid(hn) and absf(hn.global_position.x - start_x) < 4.2:
							x_busy = true
							break
				if not x_busy:
					break
				start_x = bird.global_position.x + _rng.randf_range(8.5, 13.8)
			start_y = -5.4
			vy = 4.2 + float(current_phase) * 0.55
			vx = -1.0
			radius = 0.72
			spin = false
		_:
			# Great Dark Spot Vortex / Magnetar / Singularity Core: 3 telegraphed phases
			if current_phase == 2 and _hazards.is_empty() and _telegraphs.is_empty():
				var y1 := clampf(bird.global_position.y, -2.6, 2.8)
				var y2 := y1 + (3.5 if y1 < 0.0 else -3.5)
				_append_telegraph(start_x, y1, -4.8, 0.0, 0.68, false, true)
				_append_telegraph(start_x, y2, -4.8, 0.0, 0.68, false, true)
				return
			elif current_phase >= 3 and _hazards.is_empty() and _telegraphs.is_empty():
				var corridor_y := clampf(bird.global_position.y + _rng.randf_range(-1.4, 1.4), -1.8, 2.2)
				_append_telegraph(start_x, corridor_y + 2.35, -5.4, 0.0, 0.66, false, true)
				_append_telegraph(start_x, corridor_y - 2.35, -5.4, 0.0, 0.66, false, true)
				return
			vx = -4.5 - float(current_phase) * 0.45
			radius = 0.68

	_append_telegraph(start_x, start_y, vx, vy, radius, fixed_x, spin)


func _append_telegraph(start_x: float, start_y: float, vx: float, vy: float, radius: float, fixed_x: bool, spin: bool) -> void:
	var muzzle := MeshInstance3D.new()
	muzzle.mesh = _telegraph_mesh
	muzzle.material_override = _telegraph_mat
	muzzle.top_level = true
	add_child(muzzle)
	muzzle.global_position = Vector3(start_x, start_y, 0.0)
	_telegraphs.append({
		"time_left": TELEGRAPH_DURATION,
		"duration": TELEGRAPH_DURATION,
		"x": start_x,
		"fixed_x": fixed_x,
		"spin": spin,
		"y": start_y,
		"vel": Vector2(vx, vy),
		"radius": radius,
		"muzzle": muzzle,
	})


func _update_telegraphs(delta: float) -> void:
	var idx := _telegraphs.size() - 1
	while idx >= 0:
		var tg: Dictionary = _telegraphs[idx]
		tg["time_left"] = float(tg["time_left"]) - delta
		var muzzle: MeshInstance3D = tg["muzzle"]
		if is_instance_valid(muzzle):
			var p := 1.0 - clampf(float(tg["time_left"]) / float(tg["duration"]), 0.0, 1.0)
			var mx: float = float(tg.get("x", global_position.x - 1.6)) if bool(tg.get("fixed_x", false)) else (global_position.x - 1.6)
			muzzle.global_position = Vector3(mx, float(tg["y"]), 0.0)
			var s := 0.45 + p * 0.85 + sin(_time * 28.0) * 0.10
			muzzle.scale = Vector3(s, s, s)
		if float(tg["time_left"]) <= 0.0:
			if is_instance_valid(muzzle):
				muzzle.queue_free()
			_launch_telegraphed_hazard(tg)
			_telegraphs.remove_at(idx)
		idx -= 1


func _launch_telegraphed_hazard(tg: Dictionary) -> void:
	var h_node := MeshInstance3D.new()
	h_node.mesh = _hazard_mesh
	h_node.material_override = _hazard_mat
	h_node.top_level = true
	add_child(h_node)
	var hx: float = float(tg.get("x", global_position.x - 1.6)) if bool(tg.get("fixed_x", false)) else (global_position.x - 1.6)
	h_node.global_position = Vector3(hx, float(tg["y"]), 0.0)
	_hazards.append({
		"node": h_node,
		"vel": tg["vel"],
		"radius": float(tg["radius"]),
		"spin": bool(tg.get("spin", true)),
	})


func _spawn_resonance_ring(bird: SloppyBird) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.rotation = Vector3(0.0, PI * 0.5, 0.0)
	ring.material_override = _ring_mat
	ring.top_level = true
	add_child(ring)

	var ring_y := clampf(_rng.randf_range(-2.6, 3.6), -3.2, 4.0)
	ring.global_position = Vector3(bird.global_position.x + 12.5, ring_y, 0.0)
	_resonance_rings.append({
		"node": ring,
		"collected": false,
		"base_y": ring_y,
		"phase_offset": _rng.randf_range(0.0, TAU),
	})


func _update_hazards(delta: float, bird: SloppyBird) -> void:
	var idx := _hazards.size() - 1
	while idx >= 0:
		var h: Dictionary = _hazards[idx]
		var n: MeshInstance3D = h["node"]
		if not is_instance_valid(n):
			_hazards.remove_at(idx)
			idx -= 1
			continue
		var v: Vector2 = h["vel"]
		n.global_position.x += v.x * delta
		n.global_position.y += v.y * delta
		if bool(h.get("spin", true)):
			n.rotation.z += delta * 2.5

		var d := Vector2(n.global_position.x - bird.global_position.x, n.global_position.y - bird.global_position.y).length()
		if d < float(h["radius"]) + 0.46:
			var bounce := 1.0 if bird.global_position.y >= n.global_position.y else -1.0
			bird.take_damage(bounce, false)
			n.queue_free()
			_hazards.remove_at(idx)
		elif n.global_position.x < bird.global_position.x - 14.0 or n.global_position.y > 9.0:
			n.queue_free()
			_hazards.remove_at(idx)
		idx -= 1


func _update_rings(delta: float, bird: SloppyBird) -> void:
	var idx := _resonance_rings.size() - 1
	while idx >= 0:
		var r: Dictionary = _resonance_rings[idx]
		var n: MeshInstance3D = r["node"]
		if not is_instance_valid(n):
			_resonance_rings.remove_at(idx)
			idx -= 1
			continue
		n.global_position.y = float(r["base_y"]) + sin(_time * 2.2 + float(r["phase_offset"])) * 0.55
		n.rotation.x += delta * 0.9

		var dist := Vector2(n.global_position.x - bird.global_position.x, n.global_position.y - bird.global_position.y).length()
		if not bool(r["collected"]) and dist < 1.55:
			r["collected"] = true
			n.queue_free()
			_resonance_rings.remove_at(idx)
			_on_ring_resonated()
			idx -= 1
			continue

		if n.global_position.x < bird.global_position.x - 10.0:
			n.queue_free()
			_resonance_rings.remove_at(idx)
		idx -= 1


func _on_ring_resonated() -> void:
	rings_in_phase += 1
	var total_done := (current_phase - 1) * RINGS_PER_PHASE + rings_in_phase
	var total_needed := TOTAL_PHASES * RINGS_PER_PHASE
	AudioDirector.play_boss_resonance(current_phase)
	ring_resonated.emit(current_phase, total_done, total_needed)

	if rings_in_phase >= RINGS_PER_PHASE:
		if current_phase < TOTAL_PHASES:
			current_phase += 1
			rings_in_phase = 0
			phase_changed.emit(current_phase, float(total_done) / float(total_needed))
		else:
			active = false
			_calming = true
			_clear_spawned()
			boss_calmed.emit()


func _build_boss_visuals() -> void:
	if _visual_root and is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_spin_parts.clear()

	_visual_root = Node3D.new()
	add_child(_visual_root)

	var primary := Color(0.88, 0.44, 0.26)
	var accent := Color(1.0, 0.78, 0.42)
	match boss_id:
		"dust_devil_colossus":
			primary = Color(0.82, 0.36, 0.22)
			accent = Color(1.0, 0.64, 0.38)
			for i in range(6):
				var disc := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 1.0 + float(i) * 0.42
				cyl.bottom_radius = 0.65 + float(i) * 0.36
				cyl.height = 1.4
				disc.mesh = cyl
				disc.position = Vector3(0.0, -3.5 + float(i) * 1.35, 0.0)
				disc.material_override = _storm_mat(primary.lerp(accent, float(i) / 6.0), 0.78)
				_visual_root.add_child(disc)
				_spin_parts.append(disc)
		"sulfuric_super_cell":
			primary = Color(0.95, 0.68, 0.20)
			accent = Color(1.0, 0.94, 0.56)
			for i in range(5):
				var puff := MeshInstance3D.new()
				var sph := SphereMesh.new()
				sph.radius = 2.0 + float(i % 2) * 0.9
				sph.height = sph.radius * 1.6
				puff.mesh = sph
				puff.position = Vector3(sin(float(i) * 1.4) * 1.2, -2.5 + float(i) * 1.3, cos(float(i)) * 0.6)
				puff.material_override = _storm_mat(primary.lerp(accent, float(i) / 5.0), 0.84)
				_visual_root.add_child(puff)
				_spin_parts.append(puff)
		"great_red_spot":
			primary = Color(0.86, 0.30, 0.16)
			accent = Color(1.0, 0.74, 0.44)
			for i in range(4):
				var swirl := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = 1.1 + float(i) * 0.95
				torus.outer_radius = 1.7 + float(i) * 1.05
				swirl.mesh = torus
				swirl.rotation = Vector3(PI * 0.5, 0.0, 0.0)
				swirl.scale = Vector3(1.0, 1.35, 1.0)
				swirl.material_override = _storm_mat(primary.lerp(accent, float(i) / 4.0), 0.85)
				_visual_root.add_child(swirl)
				_spin_parts.append(swirl)
		"cryovolcano_geyser":
			primary = Color(0.55, 0.86, 0.98)
			accent = Color(0.92, 0.98, 1.0)
			for i in range(5):
				var spire := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.3 + float(i) * 0.38
				cone.bottom_radius = 1.6 - float(i) * 0.16
				cone.height = 2.2
				cone.radial_segments = 12
				spire.mesh = cone
				spire.position = Vector3(0.0, -4.0 + float(i) * 1.65, 0.0)
				spire.material_override = _storm_mat(primary.lerp(accent, float(i) / 5.0), 0.76)
				_visual_root.add_child(spire)
				_spin_parts.append(spire)
		"rogue_magnetar_probe":
			# Voyager Guardian — Rogue Magnetar Probe (Act IV Boss)
			var core_m := MeshInstance3D.new()
			var c_sph := SphereMesh.new()
			c_sph.radius = 1.15
			c_sph.height = 2.30
			core_m.mesh = c_sph
			core_m.material_override = _storm_mat(Color(0.18, 0.22, 0.34), 0.98)
			_visual_root.add_child(core_m)
			_spin_parts.append(core_m)
			for i in range(3):
				var gring := MeshInstance3D.new()
				var gtor := TorusMesh.new()
				gtor.inner_radius = 1.55 + float(i) * 0.72
				gtor.outer_radius = 1.82 + float(i) * 0.72
				gring.mesh = gtor
				gring.rotation = Vector3(0.45 * float(i), 0.25 * float(i), 0.35 * float(i))
				var rcol := Color(0.98, 0.74, 0.28) if i % 2 == 0 else Color(0.38, 0.88, 1.0)
				gring.material_override = _storm_mat(rcol, 0.92)
				_visual_root.add_child(gring)
				_spin_parts.append(gring)
			for si in range(4):
				var shard := MeshInstance3D.new()
				var sbox := BoxMesh.new()
				sbox.size = Vector3(0.55, 1.25, 0.35)
				shard.mesh = sbox
				var sang := float(si) * (TAU / 4.0)
				shard.position = Vector3(cos(sang) * 2.4, sin(sang) * 2.4, 0.0)
				shard.rotation.z = sang
				shard.material_override = _storm_mat(Color(0.98, 0.44, 0.22), 0.92)
				_visual_root.add_child(shard)
				_spin_parts.append(shard)
		"singularity_core":
			# The Singularity Core (Act V Final Boss)
			var void_core := MeshInstance3D.new()
			var vsph := SphereMesh.new()
			vsph.radius = 1.42
			vsph.height = 2.84
			void_core.mesh = vsph
			var vmat := StandardMaterial3D.new()
			vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			vmat.albedo_color = Color(0.01, 0.008, 0.025)
			void_core.material_override = vmat
			_visual_root.add_child(void_core)
			_spin_parts.append(void_core)
			for i in range(4):
				var pring := MeshInstance3D.new()
				var ptor := TorusMesh.new()
				ptor.inner_radius = 1.56 + float(i) * 0.68
				ptor.outer_radius = 1.84 + float(i) * 0.68
				pring.mesh = ptor
				pring.rotation = Vector3(PI * 0.5 - 0.32 * float(i % 2), 0.0, 0.28 * float(i))
				var pcol := Color(1.0, 0.72, 0.22) if i % 2 == 0 else Color(0.68, 0.36, 1.0)
				pring.material_override = _storm_mat(pcol, 0.94)
				_visual_root.add_child(pring)
				_spin_parts.append(pring)
		_:
			# Great Dark Spot Vortex (Neptune) with bright white companion cirrus clouds
			primary = Color(0.08, 0.14, 0.48)
			accent = Color(0.42, 0.34, 0.94)
			var eye := MeshInstance3D.new()
			var esph := SphereMesh.new()
			esph.radius = 1.05
			esph.height = 1.65
			eye.mesh = esph
			eye.material_override = _storm_mat(Color(0.04, 0.06, 0.24), 0.95)
			_visual_root.add_child(eye)
			_spin_parts.append(eye)
			for i in range(4):
				var vring := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = 1.0 + float(i) * 0.9
				torus.outer_radius = 1.6 + float(i) * 0.95
				vring.mesh = torus
				vring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
				vring.material_override = _storm_mat(primary.lerp(accent, float(i) / 4.0), 0.84)
				_visual_root.add_child(vring)
				_spin_parts.append(vring)
			var cirrus_mat := StandardMaterial3D.new()
			cirrus_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cirrus_mat.albedo_color = Color(0.95, 0.98, 1.0)
			for ci in range(4):
				var cband := MeshInstance3D.new()
				var cbox := BoxMesh.new()
				cbox.size = Vector3(2.8, 0.34, 0.42)
				cband.mesh = cbox
				var ang := float(ci) * (TAU / 4.0)
				cband.position = Vector3(cos(ang) * 2.1, sin(ang) * 2.5, 0.85)
				cband.material_override = cirrus_mat
				_visual_root.add_child(cband)
				_spin_parts.append(cband)


func _storm_mat(col: Color, _alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.55
	m.roughness = 0.85
	return m


func _clear_spawned() -> void:
	for h in _hazards:
		if is_instance_valid(h["node"]):
			h["node"].queue_free()
	_hazards.clear()
	for tg in _telegraphs:
		if is_instance_valid(tg["muzzle"]):
			tg["muzzle"].queue_free()
	_telegraphs.clear()
	for r in _resonance_rings:
		if is_instance_valid(r["node"]):
			r["node"].queue_free()
	_resonance_rings.clear()
