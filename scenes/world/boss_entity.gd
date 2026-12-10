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

var _time: float = 0.0
var _visual_root: Node3D
var _spin_parts: Array[Node3D] = []
var _hazard_timer: float = 0.0
var _ring_timer: float = 0.0
var _hazards: Array[Dictionary] = []
var _resonance_rings: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _calming: bool = false
var _calm_fade: float = 1.0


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
	_hazard_timer = 1.1
	_ring_timer = 0.8
	_clear_spawned()
	_build_boss_visuals()


func start_encounter() -> void:
	active = true
	phase_changed.emit(current_phase, 0.0)


func step_boss(delta: float, bird: SloppyBird) -> void:
	_time += delta
	# Keep towering environmental storm anchored ahead on right flank of flight lane
	var target_x := bird.global_position.x + 12.8
	global_position.x = lerpf(global_position.x, target_x, clampf(delta * 5.0, 0.0, 1.0))
	global_position.y = sin(_time * 1.1) * 0.9
	global_position.z = 0.0

	# Animate swirling storm geometry
	var spin_mult := (1.0 + float(current_phase - 1) * 0.45) * _calm_fade
	for i in range(_spin_parts.size()):
		var part := _spin_parts[i]
		if is_instance_valid(part):
			part.rotation.y += delta * (1.2 + float(i) * 0.35) * spin_mult
			if boss_id == "great_red_spot" or boss_id == "great_dark_spot":
				part.rotation.z -= delta * 1.4 * spin_mult

	if _calming:
		_calm_fade = maxf(_calm_fade - delta * 0.55, 0.0)
		scale = Vector3.ONE * maxf(_calm_fade, 0.01)
		return

	if not active:
		return

	# Spawn environmental storm hazards (speed & cadence scale cleanly across phases 1..3)
	_hazard_timer -= delta
	if _hazard_timer <= 0.0:
		_spawn_hazard(bird)
		_hazard_timer = maxf(1.55 - float(current_phase) * 0.24, 0.82)

	# Spawn glowing Sky-style Resonance Rings for Sloppy Bird to fly through
	_ring_timer -= delta
	if _ring_timer <= 0.0 and _resonance_rings.size() < 2:
		_spawn_resonance_ring(bird)
		_ring_timer = 2.65

	_update_hazards(delta, bird)
	_update_rings(delta, bird)


func _spawn_hazard(bird: SloppyBird) -> void:
	var h_node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	var vx := -7.2 - float(current_phase) * 1.4
	var vy := 0.0
	var radius := 0.72
	var start_y := clampf(bird.global_position.y + _rng.randf_range(-2.6, 2.6), -4.2, 5.2)

	match boss_id:
		"dust_devil_colossus":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.65
			cyl.bottom_radius = 0.35
			cyl.height = 1.6
			h_node.mesh = cyl
			mat.albedo_color = Color(0.88, 0.42, 0.24)
			mat.emission_enabled = true
			mat.emission = Color(0.95, 0.45, 0.20)
			mat.emission_energy_multiplier = 0.5
			radius = 0.78
		"sulfuric_super_cell":
			var orb := SphereMesh.new()
			orb.radius = 0.72
			orb.height = 1.44
			h_node.mesh = orb
			mat.albedo_color = Color(1.0, 0.76, 0.22)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.82, 0.28)
			mat.emission_energy_multiplier = 1.2
			vy = _rng.randf_range(-1.2, 1.2)
		"great_red_spot":
			var torus := TorusMesh.new()
			torus.inner_radius = 0.45
			torus.outer_radius = 0.85
			h_node.mesh = torus
			mat.albedo_color = Color(0.90, 0.32, 0.18)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.42, 0.22)
			mat.emission_energy_multiplier = 0.9
			vx -= 1.4
			radius = 0.86
		"cryovolcano_geyser":
			# Rising icy crystal plume from below!
			var cone := CylinderMesh.new()
			cone.top_radius = 0.06
			cone.bottom_radius = 0.62
			cone.height = 2.0
			cone.radial_segments = 10
			h_node.mesh = cone
			mat.albedo_color = Color(0.75, 0.95, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.55, 0.92, 1.0)
			mat.emission_energy_multiplier = 1.1
			start_y = -5.2
			vy = 4.6 + float(current_phase) * 0.7
			vx = -4.2
			radius = 0.82
		_:
			# Neptune Great Dark Spot supersonic shards
			var shard := PrismMesh.new()
			shard.size = Vector3(1.4, 0.65, 0.65)
			h_node.mesh = shard
			mat.albedo_color = Color(0.42, 0.68, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.58, 0.36, 1.0)
			mat.emission_energy_multiplier = 1.35
			vx -= 2.2
			radius = 0.76

	h_node.material_override = mat
	h_node.top_level = true
	add_child(h_node)
	h_node.global_position = Vector3(global_position.x - 1.4, start_y, 0.0)
	_hazards.append({
		"node": h_node,
		"vel": Vector2(vx, vy),
		"radius": radius,
	})


func _spawn_resonance_ring(bird: SloppyBird) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.38
	ring.mesh = torus
	ring.rotation = Vector3(0.0, PI * 0.5, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.58)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.86, 0.42)
	mat.emission_energy_multiplier = 2.1
	ring.material_override = mat
	ring.top_level = true
	add_child(ring)

	var ring_y := clampf(_rng.randf_range(-2.6, 3.6), -3.2, 4.0)
	ring.global_position = Vector3(bird.global_position.x + 15.5, ring_y, 0.0)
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
		_:
			# Great Dark Spot Vortex (Neptune)
			primary = Color(0.14, 0.24, 0.76)
			accent = Color(0.58, 0.40, 1.0)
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


func _storm_mat(col: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.65
	m.roughness = 0.65
	return m


func _clear_spawned() -> void:
	for h in _hazards:
		if is_instance_valid(h["node"]):
			h["node"].queue_free()
	_hazards.clear()
	for r in _resonance_rings:
		if is_instance_valid(r["node"]):
			r["node"].queue_free()
	_resonance_rings.clear()
