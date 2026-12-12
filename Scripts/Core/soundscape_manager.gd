class_name SoundscapeManager
extends Node

## Cozy reactive audio engine for bikes, terrain surfaces, Himalayan ambience,
## and camp Relax Mode.
## Automatically prefers drop-in res://Audio/<name>.ogg files if present,
## falling back to warm, seamless, low-CPU procedural AudioStreamWAV loops.

const MIX_RATE: int = 22050
const SILENT_DB: float = -60.0

signal mute_changed(msg: String)

static var _stream_cache: Dictionary = {}

var muted: bool = false
var master_gain: float = 0.85

var _bike: BikeController
var _region: WorldRegion
var _camp_mgr: CampManager
var _snow_mode: SnowModeController

var _engine_230_stream: AudioStream
var _engine_450_stream: AudioStream
var _sfx_click_stream: AudioStream
var _sfx_stoke_stream: AudioStream
var _sfx_camp_in_stream: AudioStream
var _sfx_camp_out_stream: AudioStream

var _engine_player: AudioStreamPlayer
var _gravel_player: AudioStreamPlayer
var _water_player: AudioStreamPlayer
var _snow_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _fire_player: AudioStreamPlayer
var _camp_pad_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

var _active_bike_id: String = "kestrel_230"
var _engine_lin: float = 0.0
var _gravel_lin: float = 0.0
var _water_lin: float = 0.0
var _snow_lin: float = 0.0
var _wind_lin: float = 0.14
var _fire_lin: float = 0.0
var _pad_lin: float = 0.0
var _stoke_boost: float = 0.0
var _was_camped: bool = false


func setup(region: WorldRegion, bike: BikeController, camp_mgr: CampManager, snow_mode: SnowModeController) -> void:
	teardown()
	_region = region
	_bike = bike
	_camp_mgr = camp_mgr
	_snow_mode = snow_mode
	_was_camped = false

	_engine_230_stream = _load_or_build("engine_230", func() -> AudioStreamWAV: return _synth_thumper(52.0, 2.0, 0.28))
	_engine_450_stream = _load_or_build("engine_450", func() -> AudioStreamWAV: return _synth_thumper(36.0, 2.0, 0.18))
	var gravel_stream := _load_or_build("gravel_loop", func() -> AudioStreamWAV: return _synth_gravel(2.2))
	var water_stream := _load_or_build("water_ford", func() -> AudioStreamWAV: return _synth_water(2.4))
	var snow_stream := _load_or_build("snow_crunch", func() -> AudioStreamWAV: return _synth_snow(2.0))
	var wind_stream := _load_or_build("wind_high_alt", func() -> AudioStreamWAV: return _synth_wind(3.6))
	var fire_stream := _load_or_build("campfire_crackle", func() -> AudioStreamWAV: return _synth_campfire(3.2))
	var pad_stream := _load_or_build("camp_ambient", func() -> AudioStreamWAV: return _synth_camp_pad(4.0))

	_sfx_click_stream = _load_or_build("ui_soft_click", func() -> AudioStreamWAV: return _synth_soft_click())
	_sfx_stoke_stream = _synth_stoke_whoosh()
	_sfx_camp_in_stream = _synth_camp_chime(true)
	_sfx_camp_out_stream = _synth_camp_chime(false)

	var bike_id := "kestrel_230"
	if _bike != null and _bike.bike_def != null:
		bike_id = _bike.bike_def.id
	_active_bike_id = bike_id

	var initial_eng := _engine_450_stream if bike_id == "sherpa_450" else _engine_230_stream
	_engine_player = _make_loop_player("EngineLoop", initial_eng)
	_gravel_player = _make_loop_player("GravelLoop", gravel_stream)
	_water_player = _make_loop_player("WaterLoop", water_stream)
	_snow_player = _make_loop_player("SnowLoop", snow_stream)
	_wind_player = _make_loop_player("WindLoop", wind_stream)
	_fire_player = _make_loop_player("CampfireLoop", fire_stream)
	_camp_pad_player = _make_loop_player("CampPadLoop", pad_stream)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "UISfx"
	add_child(_sfx_player)


func set_bike_profile(bike_id: String) -> void:
	if bike_id == _active_bike_id or _engine_player == null:
		return
	_active_bike_id = bike_id
	_engine_player.stream = _engine_450_stream if bike_id == "sherpa_450" else _engine_230_stream
	if not _engine_player.playing:
		_engine_player.play()


func toggle_mute() -> void:
	set_muted(not muted)
	mute_changed.emit("Audio  ·  Muted" if muted else "Audio  ·  On")


func set_muted(value: bool) -> void:
	muted = value
	if muted:
		for p in [_engine_player, _gravel_player, _water_player, _snow_player, _wind_player, _fire_player, _camp_pad_player]:
			if p != null and is_instance_valid(p):
				p.volume_db = SILENT_DB


func set_master_gain(gain: float) -> void:
	master_gain = clampf(gain, 0.0, 1.2)


func play_ui_soft() -> void:
	if muted or _sfx_player == null or _sfx_click_stream == null:
		return
	_sfx_player.stream = _sfx_click_stream
	_sfx_player.pitch_scale = randf_range(0.95, 1.06)
	_sfx_player.volume_db = linear_to_db(maxf(0.001, 0.26 * master_gain))
	_sfx_player.play()


func play_stoke() -> void:
	_stoke_boost = 1.0
	if muted or _sfx_player == null or _sfx_stoke_stream == null:
		return
	_sfx_player.stream = _sfx_stoke_stream
	_sfx_player.pitch_scale = randf_range(0.94, 1.06)
	_sfx_player.volume_db = linear_to_db(maxf(0.001, 0.36 * master_gain))
	_sfx_player.play()


func play_camp_chime(pitched: bool) -> void:
	if muted or _sfx_player == null:
		return
	_sfx_player.stream = _sfx_camp_in_stream if pitched else _sfx_camp_out_stream
	_sfx_player.pitch_scale = 1.0
	_sfx_player.volume_db = linear_to_db(maxf(0.001, 0.24 * master_gain))
	_sfx_player.play()


func teardown() -> void:
	for p in [_engine_player, _gravel_player, _water_player, _snow_player, _wind_player, _fire_player, _camp_pad_player, _sfx_player]:
		if p != null and is_instance_valid(p):
			p.stop()
			if p.get_parent() == self:
				remove_child(p)
			p.queue_free()
	_engine_player = null
	_gravel_player = null
	_water_player = null
	_snow_player = null
	_wind_player = null
	_fire_player = null
	_camp_pad_player = null
	_sfx_player = null


func _process(delta: float) -> void:
	if _bike == null or not is_instance_valid(_bike) or _engine_player == null:
		return

	if _bike.bike_def != null and _bike.bike_def.id != _active_bike_id:
		set_bike_profile(_bike.bike_def.id)

	var is_camped := _camp_mgr != null and _camp_mgr.is_camped
	if is_camped != _was_camped:
		_was_camped = is_camped
		play_camp_chime(is_camped)

	_stoke_boost = maxf(0.0, _stoke_boost - delta * 0.14)

	var spd := absf(_bike.speed)
	var spd_norm := clampf(spd / maxf(_bike.max_speed, 1.0), 0.0, 1.0)
	var rpm := clampf(_bike.rpm_norm, 0.0, 1.0)
	var throttle := Input.get_action_strength("accelerate")
	var powered := _bike.fuel > 0.004 and not is_camped and not _bike.photo_locked

	# 1. Single-cylinder ADV engine pitch & gentle warm volume.
	var target_eng_lin := 0.0
	if powered:
		target_eng_lin = lerpf(0.11, 0.25, rpm) + throttle * 0.05
	var is_450 := _active_bike_id == "sherpa_450"
	var target_pitch := lerpf(0.84, 2.05 if is_450 else 2.28, rpm)
	if not powered:
		target_pitch = 0.72
	_engine_lin = lerpf(_engine_lin, target_eng_lin, 1.0 - exp(-7.0 * delta))
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, target_pitch, 1.0 - exp(-9.0 * delta))

	# 2. Surface foley driven directly by SurfaceSample + speed.
	var surf := _bike.current_surface
	var on_dry := (not is_camped) and (not _bike.in_water) and (not _bike.in_snow) and spd > 0.8
	var target_gravel := 0.0
	if on_dry:
		var grit := 1.0 if (surf.type == SurfaceSample.Type.GRAVEL or surf.type == SurfaceSample.Type.DIRT) else 0.72
		target_gravel = clampf((spd - 0.8) / 14.0, 0.0, 1.0) * 0.18 * grit
	_gravel_lin = lerpf(_gravel_lin, target_gravel, 1.0 - exp(-7.0 * delta))
	_gravel_player.pitch_scale = lerpf(0.75, 1.38, spd_norm)

	var target_water := 0.0
	if not is_camped and _bike.in_water:
		var depth := clampf(surf.water_depth, 0.25, 1.0)
		target_water = (0.08 + clampf(spd / 7.5, 0.0, 1.0) * 0.26) * depth
	elif _region != null:
		var prox := _region.get_river_proximity(_bike.global_position)
		target_water = prox * (0.055 if is_camped else 0.075)
	_water_lin = lerpf(_water_lin, target_water, 1.0 - exp(-6.0 * delta))
	_water_player.pitch_scale = lerpf(0.84, 1.24, clampf(spd / 9.0, 0.0, 1.0) if _bike.in_water else 0.12)

	var target_snow := 0.0
	if not is_camped and _bike.in_snow and spd > 0.5:
		var deep_mul := 1.25 if surf.type == SurfaceSample.Type.DEEP_SNOW else 0.92
		target_snow = clampf((spd - 0.5) / 11.0, 0.0, 1.0) * 0.20 * deep_mul
	_snow_lin = lerpf(_snow_lin, target_snow, 1.0 - exp(-7.0 * delta))
	_snow_player.pitch_scale = lerpf(0.82, 1.32, spd_norm)

	# 3. High-altitude Himalayan wind (rises gently with speed & snowfall).
	var snow_fall := _snow_mode.snowfall_intensity if _snow_mode != null else 0.0
	var base_wind := 0.08 if is_camped else 0.12
	var target_wind := base_wind + spd_norm * 0.14 + snow_fall * 0.09
	_wind_lin = lerpf(_wind_lin, target_wind, 1.0 - exp(-2.5 * delta))
	_wind_player.pitch_scale = lerpf(0.88, 1.26, clampf(spd_norm * 0.7 + snow_fall * 0.35, 0.0, 1.0))

	# 4. Campfire crackle & warm Relax Mode acoustic pad.
	var target_fire := (0.24 + _stoke_boost * 0.12) if is_camped else 0.0
	var target_pad := 0.14 if is_camped else 0.0
	_fire_lin = lerpf(_fire_lin, target_fire, 1.0 - exp(-2.8 * delta))
	_pad_lin = lerpf(_pad_lin, target_pad, 1.0 - exp(-1.2 * delta))

	_apply_volume(_engine_player, _engine_lin)
	_apply_volume(_gravel_player, _gravel_lin)
	_apply_volume(_water_player, _water_lin)
	_apply_volume(_snow_player, _snow_lin)
	_apply_volume(_wind_player, _wind_lin)
	_apply_volume(_fire_player, _fire_lin)
	_apply_volume(_camp_pad_player, _pad_lin)


func _apply_volume(player: AudioStreamPlayer, lin: float) -> void:
	if player == null:
		return
	var g := 0.0 if muted else (lin * master_gain)
	if g <= 0.0008:
		player.volume_db = SILENT_DB
	else:
		player.volume_db = linear_to_db(clampf(g, 0.0008, 1.2))


func _make_loop_player(node_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = stream
	p.volume_db = SILENT_DB
	add_child(p)
	p.play()
	return p


func _load_or_build(base_name: String, builder: Callable) -> AudioStream:
	if _stream_cache.has(base_name):
		return _stream_cache[base_name] as AudioStream
	for ext: String in [".ogg", ".wav"]:
		var path := "res://Audio/" + base_name + ext
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				_stream_cache[base_name] = res
				return res as AudioStream
	var built := builder.call() as AudioStreamWAV
	_stream_cache[base_name] = built
	return built


# ---------------------------------------------------------------------------
# Procedural warm AudioStreamWAV synthesizers (seamless, zero-click loops)
# ---------------------------------------------------------------------------

func _pack_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s := clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


## Seamless crossfade so filtered noise loops have zero seam click.
func _crossfade_loop(buf: PackedFloat32Array, fade_samples: int) -> PackedFloat32Array:
	var n := buf.size()
	var out_n := n - fade_samples
	var out := PackedFloat32Array()
	out.resize(out_n)
	for i in out_n:
		out[i] = buf[i]
	for i in fade_samples:
		var t := float(i) / float(fade_samples)
		out[i] = lerpf(buf[out_n + i], buf[i], t)
	return out


## Warm single-cylinder 4-stroke thumper loop with integer firing cycles.
func _synth_thumper(base_hz: float, approx_sec: float, brightness: float) -> AudioStreamWAV:
	var cycles := maxi(8, int(round(base_hz * approx_sec)))
	var n := int(round(float(cycles) * float(MIX_RATE) / base_hz))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base_hz * 100.0)
	var lp := 0.0
	var noise_lp := 0.0

	for i in n:
		var phase := float(i) * float(cycles) / float(n)
		var frac := phase - floorf(phase)
		# Soft combustion exhaust pulse (rounded half-bell, warm not buzzy).
		var pulse := exp(-pow((frac - 0.16) / 0.13, 2.0)) * 0.72
		var thump := sin(TAU * phase) * 0.45 + sin(TAU * phase * 2.0 + 0.4) * 0.24
		var overtone := sin(TAU * phase * 3.0) * (0.14 * brightness) + sin(TAU * phase * 4.0) * (0.06 * brightness)
		# Subtle mechanical intake air texture.
		noise_lp = lerpf(noise_lp, rng.randf_range(-1.0, 1.0), 0.12)
		var intake := noise_lp * (0.07 + pulse * 0.09)
		var raw := (pulse - 0.20) * 0.65 + thump * 0.55 + overtone + intake
		# Warm low-pass smoothing to remove harsh digital edges.
		lp = lerpf(lp, raw, 0.22 + brightness * 0.14)
		samples[i] = clampf(lp * 0.72, -0.95, 0.95)
	return _pack_wav(samples, true)


## Organic dirt & gravel tire crunch loop.
func _synth_gravel(sec: float) -> AudioStreamWAV:
	var fade := int(MIX_RATE * 0.18)
	var n := int(MIX_RATE * sec) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9012
	var lp1 := 0.0
	var lp2 := 0.0
	var pebble_env := 0.0

	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, w, 0.28)
		lp2 = lerpf(lp2, lp1, 0.05)
		var band := lp1 - lp2
		# Occasional crisp little pebble clicks under the tread.
		if rng.randf() < 0.006:
			pebble_env = rng.randf_range(0.35, 0.85)
		pebble_env *= 0.92
		var click := w * pebble_env * 0.55
		buf[i] = clampf((band * 0.85 + click) * 0.65, -0.95, 0.95)
	return _pack_wav(_crossfade_loop(buf, fade), true)


## Bubbling glacial river crossing splash loop.
func _synth_water(sec: float) -> AudioStreamWAV:
	var fade := int(MIX_RATE * 0.22)
	var n := int(MIX_RATE * sec) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4421
	var lp_low := 0.0
	var lp_mid := 0.0

	for i in n:
		var t := float(i) / float(MIX_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		var swell := 0.75 + 0.25 * sin(TAU * t * 1.8) * cos(TAU * t * 0.7)
		lp_low = lerpf(lp_low, w, 0.08)
		lp_mid = lerpf(lp_mid, w, 0.26)
		var rush := lp_low * 0.55 + (lp_mid - lp_low) * 0.80
		buf[i] = clampf(rush * swell * 0.95, -0.95, 0.95)
	return _pack_wav(_crossfade_loop(buf, fade), true)


## Crisp packed/deep snow tire crunch loop.
func _synth_snow(sec: float) -> AudioStreamWAV:
	var fade := int(MIX_RATE * 0.18)
	var n := int(MIX_RATE * sec) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731
	var lp1 := 0.0
	var lp2 := 0.0

	for i in n:
		var t := float(i) / float(MIX_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, w, 0.44)
		lp2 = lerpf(lp2, lp1, 0.18)
		var crisp := lp1 - lp2
		# Gentle tread-block compression rhythm.
		var tread := 0.72 + 0.28 * sin(TAU * t * 9.0)
		buf[i] = clampf(crisp * tread * 1.15, -0.95, 0.95)
	return _pack_wav(_crossfade_loop(buf, fade), true)


## Soft airy Himalayan mountain breeze loop.
func _synth_wind(sec: float) -> AudioStreamWAV:
	var fade := int(MIX_RATE * 0.35)
	var n := int(MIX_RATE * sec) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3104
	var lp1 := 0.0
	var lp2 := 0.0

	for i in n:
		var t := float(i) / float(MIX_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		var gust := 0.70 + 0.22 * sin(TAU * t / sec * 2.0) + 0.08 * sin(TAU * t / sec * 5.0 + 1.1)
		lp1 = lerpf(lp1, w, 0.045)
		lp2 = lerpf(lp2, lp1, 0.025)
		buf[i] = clampf(lp2 * gust * 2.4, -0.95, 0.95)
	return _pack_wav(_crossfade_loop(buf, fade), true)


## Cozy crackling bonfire loop (warm flame rumble + organic wood snaps).
func _synth_campfire(sec: float) -> AudioStreamWAV:
	var fade := int(MIX_RATE * 0.25)
	var n := int(MIX_RATE * sec) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8851
	var rumble_lp := 0.0
	var crackle_env := 0.0
	var pop_phase := 0.0
	var pop_freq := 1400.0

	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		rumble_lp = lerpf(rumble_lp, w, 0.035)
		if rng.randf() < 0.0022:
			crackle_env = rng.randf_range(0.45, 0.95)
			pop_freq = rng.randf_range(950.0, 2600.0)
			pop_phase = 0.0
		crackle_env *= 0.965
		pop_phase += TAU * pop_freq / float(MIX_RATE)
		var crackle := (sin(pop_phase) * 0.55 + w * 0.45) * crackle_env * 0.65
		buf[i] = clampf(rumble_lp * 1.9 + crackle, -0.95, 0.95)
	return _pack_wav(_crossfade_loop(buf, fade), true)


## Warm cozy pentatonic mountain drone/chime pad for Relax Mode.
func _synth_camp_pad(sec: float) -> AudioStreamWAV:
	var n := int(round(float(MIX_RATE) * sec))
	var samples := PackedFloat32Array()
	samples.resize(n)
	# Snap chord frequencies to exact integer cycles over `sec` for pure seamless looping.
	var notes: Array[float] = [146.83, 220.0, 293.66, 329.63, 440.0] # D3, A3, D4, E4, A4 (open Dsus2)
	var amps: Array[float] = [0.34, 0.26, 0.18, 0.12, 0.08]
	var freqs: Array[float] = []
	for hz in notes:
		freqs.append(round(hz * sec) / sec)

	for i in n:
		var t := float(i) / float(MIX_RATE)
		var breath := 0.82 + 0.18 * sin(TAU * t / sec)
		var v := 0.0
		for k in freqs.size():
			var sway := 0.85 + 0.15 * sin(TAU * t / sec * float(k + 1) + float(k) * 0.9)
			v += sin(TAU * freqs[k] * t) * amps[k] * sway
		samples[i] = clampf(v * breath * 0.62, -0.95, 0.95)
	return _pack_wav(samples, true)


## Gentle warm wooden click for UI/loadout toggles.
func _synth_soft_click() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.07)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var env := exp(-t * 58.0)
		var tone := sin(TAU * 480.0 * t) * 0.65 + sin(TAU * 720.0 * t) * 0.35
		samples[i] = clampf(tone * env * 0.75, -0.95, 0.95)
	return _pack_wav(samples, false)


## Warm fire-stoking whoosh + bright spark crackle.
func _synth_stoke_whoosh() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.52)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6123
	var lp := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var env := sin(clampf(t / 0.52, 0.0, 1.0) * PI)
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.14)
		var spark := w * (0.45 if rng.randf() < 0.015 else 0.0)
		samples[i] = clampf((lp * 1.4 + spark) * env, -0.95, 0.95)
	return _pack_wav(samples, false)


## Gentle cozy two-note acoustic chime for pitching or packing camp.
func _synth_camp_chime(pitched: bool) -> AudioStreamWAV:
	var dur := 0.75
	var n := int(MIX_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var f1 := 293.66 if pitched else 440.0
	var f2 := 440.0 if pitched else 293.66
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var v := 0.0
		var e1 := exp(-t * 5.2)
		v += (sin(TAU * f1 * t) * 0.75 + sin(TAU * f1 * 2.0 * t) * 0.25) * e1 * 0.55
		if t > 0.16:
			var t2 := t - 0.16
			var e2 := exp(-t2 * 4.6)
			v += (sin(TAU * f2 * t2) * 0.75 + sin(TAU * f2 * 2.0 * t2) * 0.25) * e2 * 0.55
		samples[i] = clampf(v, -0.95, 0.95)
	return _pack_wav(samples, false)
