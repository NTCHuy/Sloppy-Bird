extends Node
## Procedural Sky-inspired audio synthesizer using Godot 4 AudioStreamGenerator.
## Generates harmonic ambient chords, filtered atmospheric wind/plasma swells,
## pentatonic resonance chimes, wing flaps, cold-gas RCS puffs, and hull cues.

const MIX_RATE := 22050.0
const BUFFER_LENGTH := 0.12

var _ambient_player: AudioStreamPlayer
var _ambient_playback: AudioStreamGeneratorPlayback
var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback

# Ambient synthesis state
var _chord_freqs: PackedFloat32Array = PackedFloat32Array([220.0, 277.18, 329.63, 440.0])
var _target_chord: PackedFloat32Array = PackedFloat32Array([220.0, 277.18, 329.63, 440.0])
var _chord_phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _ambient_gain: float = 0.18
var _target_ambient_gain: float = 0.18

# Wind, Rain & Re-entry plasma noise synthesis state
var _wind_intensity: float = 0.0
var _target_wind: float = 0.0
var _gust_boost: float = 0.0
var _airspeed_wind: float = 0.0
var _target_airspeed_wind: float = 0.0
var _rain_intensity: float = 0.0
var _target_rain: float = 0.0
var _plasma_intensity: float = 0.0
var _target_plasma: float = 0.0
var _supersonic_roar: float = 0.0
var _target_supersonic_roar: float = 0.0
var _lp_state: float = 0.0
var _lp_state2: float = 0.0
var _rain_lp: float = 0.0
var _lfo_phase: float = 0.0
var _rng := RandomNumberGenerator.new()

# Polyphonic procedural SFX voice queue
# Each voice: {type, freq, freq_end, age, dur, vol, phase}
var _voices: Array[Dictionary] = []

# Pentatonic ratios for Sky-like musical chimes
const PENTATONIC := [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25]
var _chime_step: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()

	_ambient_player = AudioStreamPlayer.new()
	var amb_gen := AudioStreamGenerator.new()
	amb_gen.mix_rate = MIX_RATE
	amb_gen.buffer_length = BUFFER_LENGTH
	_ambient_player.stream = amb_gen
	_ambient_player.volume_db = -4.0
	add_child(_ambient_player)
	_ambient_player.play()
	_ambient_playback = _ambient_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_sfx_player = AudioStreamPlayer.new()
	var sfx_gen := AudioStreamGenerator.new()
	sfx_gen.mix_rate = MIX_RATE
	sfx_gen.buffer_length = BUFFER_LENGTH
	_sfx_player.stream = sfx_gen
	_sfx_player.volume_db = -2.0
	add_child(_sfx_player)
	_sfx_player.play()
	_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _process(delta: float) -> void:
	_wind_intensity = move_toward(_wind_intensity, _target_wind, delta * 1.8)
	_gust_boost = move_toward(_gust_boost, 0.0, delta * 0.9)
	_airspeed_wind = move_toward(_airspeed_wind, _target_airspeed_wind, delta * 2.4)
	_rain_intensity = move_toward(_rain_intensity, _target_rain, delta * 1.2)
	_plasma_intensity = move_toward(_plasma_intensity, _target_plasma, delta * 2.2)
	_supersonic_roar = move_toward(_supersonic_roar, _target_supersonic_roar, delta * 2.6)
	_ambient_gain = move_toward(_ambient_gain, _target_ambient_gain, delta * 0.6)
	for i in range(mini(_chord_freqs.size(), _target_chord.size())):
		_chord_freqs[i] = lerpf(_chord_freqs[i], _target_chord[i], clampf(delta * 1.5, 0.0, 1.0))

	_fill_ambient_buffer()
	_fill_sfx_buffer()


func set_planet_soundscape(planet_id: String) -> void:
	_target_rain = 0.72 if planet_id == "earth_gale" else 0.0
	match planet_id:
		"moon":
			# Airless hush with distant glassy high harmonic
			_target_chord = PackedFloat32Array([196.0, 293.66, 392.0, 587.33])
			_target_ambient_gain = 0.08
			_target_wind = 0.0
		"earth":
			# Warm sunlit major-9th Sky chord
			_target_chord = PackedFloat32Array([261.63, 329.63, 392.0, 587.33])
			_target_ambient_gain = 0.22
			_target_wind = 0.16
		"earth_gale":
			# Moody minor-add9 storm wind chord
			_target_chord = PackedFloat32Array([174.61, 207.65, 261.63, 349.23])
			_target_ambient_gain = 0.22
			_target_wind = 0.65
		"mars":
			# Open fifth desert resonance
			_target_chord = PackedFloat32Array([220.0, 293.66, 329.63, 440.0])
			_target_ambient_gain = 0.19
			_target_wind = 0.28
		"venus":
			# Dense shimmering golden Lydian cloud pad
			_target_chord = PackedFloat32Array([174.61, 220.0, 261.63, 369.99])
			_target_ambient_gain = 0.22
			_target_wind = 0.42
		"jupiter":
			# Deep majestic brass-like sub-fifth drone
			_target_chord = PackedFloat32Array([110.0, 164.81, 220.0, 329.63])
			_target_ambient_gain = 0.25
			_target_wind = 0.58
		"saturn":
			# Crystalline bell-like ring chord
			_target_chord = PackedFloat32Array([246.94, 329.63, 369.99, 493.88])
			_target_ambient_gain = 0.20
			_target_wind = 0.34
		"uranus":
			# Tilted crystalline suspended cyan fourths
			_target_chord = PackedFloat32Array([207.65, 277.18, 311.13, 466.16])
			_target_ambient_gain = 0.20
			_target_wind = 0.48
		"neptune":
			# Deep sapphire minor-9th storm abyss
			_target_chord = PackedFloat32Array([130.81, 196.0, 233.08, 311.13])
			_target_ambient_gain = 0.24
			_target_wind = 0.68
		"heliopause":
			# Vast silent interstellar shimmer (vacuum)
			_target_chord = PackedFloat32Array([164.81, 246.94, 329.63, 493.88])
			_target_ambient_gain = 0.14
			_target_wind = 0.0
		"proxima_b":
			# Warm crimson twilight Lydian chord
			_target_chord = PackedFloat32Array([146.83, 220.0, 277.18, 369.99])
			_target_ambient_gain = 0.22
			_target_wind = 0.36
		"accretion_spiral":
			# Deep relativistic low fifth + haunting high shimmer
			_target_chord = PackedFloat32Array([98.0, 146.83, 220.0, 329.63])
			_target_ambient_gain = 0.26
			_target_wind = 0.44
		"photon_sphere":
			# Ethereal suspended golden-violet chord at the edge of time
			_target_chord = PackedFloat32Array([110.0, 164.81, 246.94, 369.99])
			_target_ambient_gain = 0.28
			_target_wind = 0.52
		_:
			_target_chord = PackedFloat32Array([220.0, 277.18, 329.63, 440.0])
			_target_ambient_gain = 0.16
			_target_wind = 0.1


func set_reentry_intensity(amount: float) -> void:
	_target_plasma = clampf(amount, 0.0, 1.0)


func set_wind_override(amount: float) -> void:
	_target_wind = clampf(amount, 0.0, 1.0)


func set_airspeed(speed: float, is_airless: bool) -> void:
	if is_airless:
		_target_airspeed_wind = 0.0
	else:
		_target_airspeed_wind = clampf((speed - 4.0) / 12.0, 0.0, 1.0) * 0.45


func set_rain_intensity(amount: float) -> void:
	_target_rain = clampf(amount, 0.0, 1.0)


func set_supersonic_roar(intensity: float) -> void:
	_target_supersonic_roar = clampf(intensity, 0.0, 1.2)


func play_sonic_boom() -> void:
	# Deep sub-bass Mach 1 pressure shockwave + sharp atmospheric crack + turbine resonance
	_gust_boost = maxf(_gust_boost, 0.80)
	_add_voice({
		"type": "impact",
		"freq": 105.0,
		"freq_end": 26.0,
		"age": 0.0,
		"dur": 0.52,
		"vol": 0.62,
		"phase": 0.0,
	})
	_add_voice({
		"type": "noise",
		"freq": 0.9,
		"freq_end": 0.12,
		"age": 0.0,
		"dur": 0.16,
		"vol": 0.44,
		"phase": 0.0,
	})
	_add_voice({
		"type": "gust_roar",
		"freq": 160.0,
		"freq_end": 620.0,
		"age": 0.0,
		"dur": 0.85,
		"vol": 0.36,
		"phase": 0.0,
		"lp": 0.0,
	})


func play_wind_gust_roar(intensity: float = 1.0) -> void:
	var s := clampf(intensity, 0.4, 1.8)
	_gust_boost = maxf(_gust_boost, clampf(s * 0.55, 0.25, 0.85))
	_add_voice({
		"type": "gust_roar",
		"freq": 115.0,
		"freq_end": 420.0 * clampf(s, 0.8, 1.6),
		"age": 0.0,
		"dur": 1.15,
		"vol": clampf(0.36 * s, 0.20, 0.56),
		"phase": 0.0,
		"lp": 0.0,
	})


func play_flap(pitch_scale: float = 1.0) -> void:
	_add_voice({
		"type": "soft_whoosh",
		"freq": 135.0 * pitch_scale,
		"freq_end": 230.0 * pitch_scale,
		"age": 0.0,
		"dur": 0.16,
		"vol": 0.25,
		"phase": 0.0,
		"lp": 0.0,
	})


func play_rcs_puff() -> void:
	_add_voice({
		"type": "noise",
		"freq": 0.35,
		"freq_end": 0.12,
		"age": 0.0,
		"dur": 0.11,
		"vol": 0.26,
		"phase": 0.0,
	})


func play_victory_fanfare() -> void:
	# Warm rising harmonic arpeggio chord (Sky-inspired finale resolution)
	var notes := [261.63, 329.63, 392.0, 493.88, 523.25, 659.25]
	for i in range(notes.size()):
		_add_voice({
			"type": "chime",
			"freq": notes[i],
			"freq_end": notes[i],
			"age": -float(i) * 0.14,
			"dur": 1.45,
			"vol": 0.22,
			"phase": 0.0,
		})


func play_chime(scale_index: int = -1, root_hz: float = 392.0) -> void:
	var idx := scale_index if scale_index >= 0 else _chime_step
	_chime_step = (_chime_step + 1) % PENTATONIC.size()
	var f: float = root_hz * PENTATONIC[idx % PENTATONIC.size()]
	_add_voice({
		"type": "bell",
		"freq": f,
		"freq_end": f * 1.002,
		"age": 0.0,
		"dur": 0.72,
		"vol": 0.28,
		"phase": 0.0,
	})
	_add_voice({
		"type": "bell",
		"freq": f * 2.0,
		"freq_end": f * 2.0,
		"age": 0.0,
		"dur": 0.45,
		"vol": 0.12,
		"phase": 0.0,
	})


func play_powerup() -> void:
	play_chime(0, 440.0)
	play_chime(2, 440.0)
	play_chime(4, 440.0)


func play_hull_hit() -> void:
	_add_voice({
		"type": "impact",
		"freq": 150.0,
		"freq_end": 48.0,
		"age": 0.0,
		"dur": 0.28,
		"vol": 0.42,
		"phase": 0.0,
	})


func play_boss_resonance(phase_num: int) -> void:
	var base := 293.66 + float(phase_num) * 55.0
	play_chime(0, base)
	play_chime(3, base)
	play_chime(5, base)


func play_orbital_ignition() -> void:
	_add_voice({
		"type": "whoosh",
		"freq": 110.0,
		"freq_end": 540.0,
		"age": 0.0,
		"dur": 0.9,
		"vol": 0.34,
		"phase": 0.0,
	})
	play_chime(5, 329.63)


func play_window_thud() -> void:
	_add_voice({
		"type": "impact",
		"freq": 175.0,
		"freq_end": 46.0,
		"age": 0.0,
		"dur": 0.24,
		"vol": 0.48,
		"phase": 0.0,
	})
	_add_voice({
		"type": "bell",
		"freq": 495.0,
		"freq_end": 445.0,
		"age": 0.0,
		"dur": 0.15,
		"vol": 0.18,
		"phase": 0.0,
	})


func play_glass_slide() -> void:
	_add_voice({
		"type": "squeak",
		"freq": 940.0,
		"freq_end": 540.0,
		"age": 0.0,
		"dur": 0.65,
		"vol": 0.16,
		"phase": 0.0,
	})


func play_console_peck(step: int) -> void:
	var f: float = 587.33 * PENTATONIC[step % 5]
	_add_voice({
		"type": "bell",
		"freq": f,
		"freq_end": f * 1.01,
		"age": 0.0,
		"dur": 0.28,
		"vol": 0.28,
		"phase": 0.0,
	})


func play_hologram_stabilized() -> void:
	play_chime(0, 440.0)
	play_chime(2, 440.0)
	play_chime(4, 440.0)


func play_suit_equip_click(step: int) -> void:
	_add_voice({
		"type": "noise",
		"freq": 0.4,
		"freq_end": 0.15,
		"age": 0.0,
		"dur": 0.07,
		"vol": 0.20,
		"phase": 0.0,
	})
	play_chime(step % 5, 392.0)


func play_visor_boot_chime() -> void:
	# Warm harmonic major-9th synth pad + crystalline chime bloom
	_target_chord = PackedFloat32Array([261.63, 329.63, 392.0, 587.33])
	_target_ambient_gain = 0.24
	for freq in [261.63, 329.63, 392.0, 493.88, 587.33]:
		_add_voice({
			"type": "warm_pad",
			"freq": freq,
			"freq_end": freq,
			"age": 0.0,
			"dur": 1.65,
			"vol": 0.14,
			"phase": 0.0,
		})
	for freq in [523.25, 659.25]:
		_add_voice({
			"type": "bell",
			"freq": freq,
			"freq_end": freq,
			"age": 0.0,
			"dur": 0.85,
			"vol": 0.14,
			"phase": 0.0,
		})


func play_egg_crack() -> void:
	_add_voice({
		"type": "impact",
		"freq": 680.0,
		"freq_end": 180.0,
		"age": 0.0,
		"dur": 0.08,
		"vol": 0.34,
		"phase": 0.0,
	})
	_add_voice({
		"type": "noise",
		"freq": 0.65,
		"freq_end": 0.25,
		"age": 0.0,
		"dur": 0.06,
		"vol": 0.24,
		"phase": 0.0,
	})


func play_baby_chirp(pitch_scale: float = 1.0) -> void:
	var p := clampf(pitch_scale, 0.75, 1.35)
	_add_voice({
		"type": "chirp",
		"freq": 1080.0 * p,
		"freq_end": 1880.0 * p,
		"age": 0.0,
		"dur": 0.12,
		"vol": 0.24,
		"phase": 0.0,
	})
	_add_voice({
		"type": "chirp",
		"freq": 1340.0 * p,
		"freq_end": 2240.0 * p,
		"age": 0.0,
		"dur": 0.10,
		"vol": 0.16,
		"phase": 0.0,
	})


func _add_voice(v: Dictionary) -> void:
	if _voices.size() >= 14:
		_voices.pop_front()
	_voices.append(v)


func _fill_ambient_buffer() -> void:
	if _ambient_playback == null:
		return
	var frames := _ambient_playback.get_frames_available()
	if frames <= 0:
		return
	var inv_rate := 1.0 / MIX_RATE
	for _i in range(frames):
		_lfo_phase += inv_rate * 0.22 * TAU
		var swell := 0.85 + 0.15 * sin(_lfo_phase)
		var pad := 0.0
		for c in range(_chord_freqs.size()):
			_chord_phases[c] = fmod(_chord_phases[c] + _chord_freqs[c] * inv_rate * TAU, TAU)
			pad += sin(_chord_phases[c]) * (0.28 if c < 2 else 0.18)
		pad *= _ambient_gain * swell

		# Filtered wind (base + airspeed rush) + Chapter 2 storm rain + plasma/supersonic roar
		var eff_wind := clampf(_wind_intensity + _airspeed_wind + _gust_boost + _supersonic_roar * 0.55, 0.0, 1.8)
		var white := _rng.randf_range(-1.0, 1.0)
		var cutoff := clampf(0.03 + eff_wind * 0.13 + (_plasma_intensity + _supersonic_roar * 0.85) * 0.36, 0.02, 0.68)
		_lp_state += cutoff * (white - _lp_state)
		_lp_state2 += (cutoff * 0.65) * (_lp_state - _lp_state2)
		var wind_sig := _lp_state2 * (eff_wind * 0.19 + _plasma_intensity * 0.42 + _supersonic_roar * 0.32)
		# Storm rain ambience: high-pass hiss + subtle soft raindrop micro-clicks
		var rain_sig := 0.0
		if _rain_intensity > 0.005:
			_rain_lp += 0.28 * (white - _rain_lp)
			var rain_hp := white - _rain_lp
			var drop := 0.45 if _rng.randf() < 0.0028 else 0.0
			rain_sig = (rain_hp * 0.14 + drop * _rng.randf_range(-0.4, 0.4)) * _rain_intensity
		# Sub-rumble during plasma entry or supersonic rocket flight
		var rumble := sin(_lfo_phase * 180.0) * (_plasma_intensity * 0.18 + _supersonic_roar * 0.15)

		var out := clampf(pad + wind_sig + rain_sig + rumble, -0.92, 0.92)
		_ambient_playback.push_frame(Vector2(out, out))


func _fill_sfx_buffer() -> void:
	if _sfx_playback == null:
		return
	var frames := _sfx_playback.get_frames_available()
	if frames <= 0:
		return
	var inv_rate := 1.0 / MIX_RATE
	for _i in range(frames):
		var mix := 0.0
		var idx := _voices.size() - 1
		while idx >= 0:
			var v: Dictionary = _voices[idx]
			var age: float = v["age"]
			var dur: float = v["dur"]
			if age >= dur:
				_voices.remove_at(idx)
				idx -= 1
				continue
			var t := age / dur
			var env := 1.0
			var sig := 0.0
			var vtype: String = v["type"]
			if vtype == "bell":
				env = sin(minf(t * 25.0, 1.0) * PI * 0.5) * pow(1.0 - t, 2.2)
				var f := lerpf(v["freq"], v["freq_end"], t)
				v["phase"] = fmod(v["phase"] + f * inv_rate * TAU, TAU)
				sig = sin(v["phase"]) * 0.8 + sin(v["phase"] * 2.756) * 0.2
			elif vtype == "whoosh":
				env = sin(t * PI)
				var f2 := lerpf(v["freq"], v["freq_end"], t)
				v["phase"] = fmod(v["phase"] + f2 * inv_rate * TAU, TAU)
				sig = sin(v["phase"]) * 0.55 + _rng.randf_range(-0.35, 0.35) * (1.0 - t * 0.5)
			elif vtype == "soft_whoosh":
				env = pow(sin(t * PI), 1.6)
				var f_sw := lerpf(v["freq"], v["freq_end"], t)
				v["phase"] = fmod(v["phase"] + f_sw * inv_rate * TAU, TAU)
				var lp: float = float(v.get("lp", 0.0))
				lp += 0.14 * (_rng.randf_range(-1.0, 1.0) - lp)
				v["lp"] = lp
				sig = lp * 0.85 + sin(v["phase"]) * 0.25
			elif vtype == "gust_roar":
				env = pow(sin(t * PI), 1.15)
				var f_gr := lerpf(v["freq"], v["freq_end"], t)
				v["phase"] = fmod(v["phase"] + f_gr * inv_rate * TAU, TAU)
				var lp_gr: float = float(v.get("lp", 0.0))
				var cut := lerpf(0.08, 0.34, sin(t * PI))
				lp_gr += cut * (_rng.randf_range(-1.0, 1.0) - lp_gr)
				v["lp"] = lp_gr
				sig = lp_gr * 0.92 + sin(v["phase"]) * 0.28
			elif vtype == "squeak":
				env = sin(t * PI) * (0.65 + 0.35 * sin(t * 18.0 * TAU))
				var f_sq := lerpf(v["freq"], v["freq_end"], t) + sin(t * 22.0 * TAU) * 35.0
				v["phase"] = fmod(v["phase"] + f_sq * inv_rate * TAU, TAU)
				sig = sin(v["phase"]) * 0.72 + sin(v["phase"] * 2.0) * 0.18
			elif vtype == "warm_pad":
				env = minf(t * 6.0, 1.0) * pow(1.0 - t, 1.35)
				var f_wp := float(v["freq"])
				v["phase"] = fmod(v["phase"] + f_wp * inv_rate * TAU, TAU)
				sig = sin(v["phase"]) * 0.72 + sin(v["phase"] * 2.0) * 0.20 + sin(v["phase"] * 3.0) * 0.08
			elif vtype == "noise":
				env = pow(1.0 - t, 1.4)
				sig = _rng.randf_range(-1.0, 1.0)
			elif vtype == "impact":
				env = pow(1.0 - t, 1.8)
				var f3 := lerpf(v["freq"], v["freq_end"], t)
				v["phase"] = fmod(v["phase"] + f3 * inv_rate * TAU, TAU)
				sig = tanh(sin(v["phase"]) * 2.2) * 0.75 + _rng.randf_range(-0.4, 0.4) * (1.0 - t)
			elif vtype == "chirp":
				env = sin(t * PI) * pow(1.0 - t * 0.45, 1.2)
				var f_ch := lerpf(v["freq"], v["freq_end"], sin(t * PI * 0.85))
				v["phase"] = fmod(v["phase"] + f_ch * inv_rate * TAU, TAU)
				sig = sin(v["phase"]) * 0.82 + sin(v["phase"] * 2.0) * 0.18

			mix += sig * env * float(v["vol"])
			v["age"] = age + inv_rate
			idx -= 1
		var clamped := clampf(mix, -0.95, 0.95)
		_sfx_playback.push_frame(Vector2(clamped, clamped))
