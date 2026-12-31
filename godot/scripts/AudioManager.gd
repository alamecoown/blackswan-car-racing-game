extends Node

# SUHAILA v10.2.0 — Need for Speed-Level 7-Pillar Studio Audio System
# Buses: Master (with Limiter), Music, SFX, EngineSiren

var sfx_streams: Dictionary = {}
var loop_players: Dictionary = {}
var oneshot_pool: Array[AudioStreamPlayer] = []
var stereo_pool: Array[AudioStreamPlayer2D] = []
var pool_idx: int = 0
var stereo_idx: int = 0

var bgm_garage_player: AudioStreamPlayer = null
var bgm_race_player: AudioStreamPlayer = null
var bgm_player: AudioStreamPlayer = null # points to currently active BGM player for backwards compatibility

var _in_race_mode: bool = false
var _bgm_suppressed: bool = false # true during intro video playback
var _race_intense: bool = false
var _bgm_base_db: float = -3.0
var _music_duck_db: float = 0.0
var _music_duck_target_db: float = 0.0
var _music_duck_hold: float = 0.0
var _last_sfx_time: Dictionary = {}

# Verified audio event counters (for automated v10.2 telemetry/testing)
var event_counts: Dictionary = {}

const SFX_FILES := [
	# Legacy v9/v10 SFX (kept 100% intact)
	"engine_v12", "engine_start", "nitro_roar", "rocket_launch", "explosion", "crash_metal",
	"fire_burn", "police_siren", "heli_rotor", "crowd_cheer", "garage_wrench",
	"paint_spray", "ui_click", "weapon_pickup", "jet_ignition", "launch_burnout",
	"gear_shift", "tire_screech", "brake_squeal", "bomb_whistle", "wind_rush",
	"countdown_beep", "victory_fanfare",
	# v10.2.0 NFS Studio Audio Assets
	"engine_idle_loop", "engine_mid_loop", "engine_high_loop",
	"turbo_bov", "exhaust_pop", "nitro_whoosh",
	"tire_screech_loop", "offtrack_gravel_loop",
	"crash_light", "crash_medium", "crash_heavy",
	"metal_scrape_loop", "explosion_layered",
	"police_siren_loop", "police_radio_start", "police_radio_escalate", "police_radio_escape",
	"car_horn_dual", "traffic_horn_short", "near_miss_whoosh"
]

const LOOP_KEYS := [
	"engine_v12", "nitro_roar", "fire_burn", "police_siren", "heli_rotor", "wind_rush",
	"engine_idle_loop", "engine_mid_loop", "engine_high_loop",
	"tire_screech_loop", "offtrack_gravel_loop", "metal_scrape_loop", "police_siren_loop"
]

const ENGINE_SIREN_LOOPS := [
	"engine_v12", "engine_idle_loop", "engine_mid_loop", "engine_high_loop",
	"nitro_roar", "police_siren", "police_siren_loop", "heli_rotor"
]

func _ready() -> void:
	_ensure_audio_buses()

	for name_key in SFX_FILES:
		var path := "res://assets/audio/%s.ogg" % name_key
		if ResourceLoader.exists(path):
			var st = load(path)
			if st:
				if st is AudioStreamOggVorbis and LOOP_KEYS.has(name_key):
					st.loop = true
				sfx_streams[name_key] = st

	# Capped one-shot polyphony pool (10 mono/global + 4 stereo-panned 2D) -> zero crackle on Infinix Hot 10i
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		oneshot_pool.append(p)

	for i in range(4):
		var sp := AudioStreamPlayer2D.new()
		sp.bus = "SFX"
		sp.attenuation = 0.001
		sp.max_distance = 6000.0
		sp.panning_strength = 1.35
		sp.position = Vector2(640.0, 360.0)
		add_child(sp)
		stereo_pool.append(sp)

	# Dynamic Dual-Track Soundtracks (Garage Chill + Adrenaline NFS Race)
	bgm_garage_player = AudioStreamPlayer.new()
	bgm_garage_player.name = "GarageBGMPlayer"
	bgm_garage_player.bus = "Music"
	var garage_path := "res://assets/audio/bgm_garage_chill.ogg"
	if not ResourceLoader.exists(garage_path):
		garage_path = "res://assets/audio/bgm_suhaila_theme.ogg"
	if ResourceLoader.exists(garage_path):
		var gst = load(garage_path)
		if gst is AudioStreamOggVorbis:
			gst.loop = true
		bgm_garage_player.stream = gst
	bgm_garage_player.volume_db = -3.0
	add_child(bgm_garage_player)

	bgm_race_player = AudioStreamPlayer.new()
	bgm_race_player.name = "RaceBGMPlayer"
	bgm_race_player.bus = "Music"
	var race_path := "res://assets/audio/bgm_race_nfs.ogg"
	if not ResourceLoader.exists(race_path):
		race_path = "res://assets/audio/bgm_suhaila_theme.ogg"
	if ResourceLoader.exists(race_path):
		var rst = load(race_path)
		if rst is AudioStreamOggVorbis:
			rst.loop = true
		bgm_race_player.stream = rst
	bgm_race_player.volume_db = -6.0
	add_child(bgm_race_player)

	bgm_player = bgm_garage_player

	for loop_key in LOOP_KEYS:
		var lp := AudioStreamPlayer.new()
		lp.bus = "EngineSiren" if ENGINE_SIREN_LOOPS.has(loop_key) else "SFX"
		if sfx_streams.has(loop_key):
			lp.stream = sfx_streams[loop_key]
		lp.volume_db = -80.0
		add_child(lp)
		loop_players[loop_key] = lp

	apply_audio_settings()
	if _can_play_music() and bgm_garage_player.stream != null:
		bgm_garage_player.play()

func _ensure_audio_buses() -> void:
	for req in ["Music", "SFX", "EngineSiren"]:
		if AudioServer.get_bus_index(req) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, req)
			AudioServer.set_bus_send(idx, "Master")
	# Ensure Master limiter exists so audio NEVER clips or distorts
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -0.5
		lim.threshold_db = -1.5
		AudioServer.add_bus_effect(0, lim, 0)

func _process(delta: float) -> void:
	# Smooth automatic music ducking recovery
	if _music_duck_hold > 0.0:
		_music_duck_hold = maxf(0.0, _music_duck_hold - delta)
	else:
		_music_duck_target_db = 0.0

	var rate := 16.0 if _music_duck_target_db < _music_duck_db else 3.8
	var new_duck := lerpf(_music_duck_db, _music_duck_target_db, clampf(delta * rate, 0.0, 1.0))
	if absf(new_duck - _music_duck_db) > 0.04:
		_music_duck_db = new_duck
		_apply_music_bus_volume()

	# Smooth race music intensity modulation (Nitro / Police Chase adrenaline lift)
	if _in_race_mode and bgm_race_player != null and bgm_race_player.playing:
		var target_db := -3.2 if _race_intense else -6.0
		var target_pitch := 1.045 if _race_intense else 1.0
		bgm_race_player.volume_db = lerpf(bgm_race_player.volume_db, target_db, clampf(delta * 4.0, 0.0, 1.0))
		bgm_race_player.pitch_scale = lerpf(bgm_race_player.pitch_scale, target_pitch, clampf(delta * 3.5, 0.0, 1.0))

func _record_event(tag: String) -> void:
	event_counts[tag] = int(event_counts.get(tag, 0)) + 1

func _can_play_sfx() -> bool:
	return (not GameData.mute_all) and GameData.sound_enabled and GameData.sfx_vol > 0.001

func _can_play_music() -> bool:
	return (not _bgm_suppressed) and (not GameData.mute_all) and GameData.sound_enabled and GameData.music_enabled and GameData.music_vol > 0.001

func _apply_music_bus_volume() -> void:
	var m_idx := AudioServer.get_bus_index("Music")
	if m_idx == -1:
		return
	var should_mute := GameData.mute_all or (not GameData.sound_enabled) or (not GameData.music_enabled) or GameData.music_vol <= 0.001
	AudioServer.set_bus_mute(m_idx, should_mute)
	if not should_mute:
		AudioServer.set_bus_volume_db(m_idx, clampf(linear_to_db(GameData.music_vol) + _music_duck_db, -60.0, 0.0))

func apply_audio_settings() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	var eng_idx := AudioServer.get_bus_index("EngineSiren")

	var muted_all := GameData.mute_all or (not GameData.sound_enabled)
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, muted_all or GameData.master_vol <= 0.001)
		if GameData.master_vol > 0.001:
			AudioServer.set_bus_volume_db(master_idx, linear_to_db(GameData.master_vol))

	_apply_music_bus_volume()

	var sfx_muted := muted_all or GameData.sfx_vol <= 0.001
	var sfx_db := linear_to_db(maxf(0.001, GameData.sfx_vol))
	if sfx_idx != -1:
		AudioServer.set_bus_mute(sfx_idx, sfx_muted)
		AudioServer.set_bus_volume_db(sfx_idx, sfx_db)
	if eng_idx != -1:
		AudioServer.set_bus_mute(eng_idx, sfx_muted)
		AudioServer.set_bus_volume_db(eng_idx, sfx_db)

	if not _can_play_music():
		if bgm_garage_player and bgm_garage_player.playing:
			bgm_garage_player.stop()
		if bgm_race_player and bgm_race_player.playing:
			bgm_race_player.stop()
	else:
		_sync_bgm_playback()

	if muted_all:
		stop_all_loops()

func _sync_bgm_playback() -> void:
	if not _can_play_music():
		return
	var target := bgm_race_player if _in_race_mode else bgm_garage_player
	var other := bgm_garage_player if _in_race_mode else bgm_race_player
	bgm_player = target
	if other != null and other.playing:
		other.stop()
	if target != null and target.stream != null and not target.playing:
		target.volume_db = -6.0 if _in_race_mode else -3.0
		target.pitch_scale = 1.0
		target.play()

func duck_music(depth_db: float = -4.5, hold_sec: float = 0.45) -> void:
	_music_duck_target_db = minf(_music_duck_target_db, clampf(depth_db, -12.0, 0.0))
	_music_duck_hold = maxf(_music_duck_hold, hold_sec)
	_record_event("music_duck")

# ==============================================================================
# PERSISTENT MIXER CONTROLS (Settings + Pause Menu)
# ==============================================================================
func set_music_enabled(enabled: bool) -> void:
	GameData.music_enabled = enabled
	GameData.save_game()
	apply_audio_settings()
	GameData.emit_signal("audio_settings_changed")

func set_mute_all(muted: bool) -> void:
	GameData.mute_all = muted
	GameData.sound_enabled = not muted
	GameData.save_game()
	apply_audio_settings()
	GameData.emit_signal("audio_settings_changed")

func set_sound_enabled(enabled: bool) -> void:
	set_mute_all(not enabled)

func set_master_volume(val: float) -> void:
	GameData.master_vol = clampf(val, 0.0, 1.0)
	GameData.save_game()
	apply_audio_settings()
	GameData.emit_signal("audio_settings_changed")

func set_music_volume(val: float) -> void:
	GameData.music_vol = clampf(val, 0.0, 1.0)
	GameData.save_game()
	apply_audio_settings()
	GameData.emit_signal("audio_settings_changed")

func set_sfx_volume(val: float) -> void:
	GameData.sfx_vol = clampf(val, 0.0, 1.0)
	GameData.save_game()
	apply_audio_settings()
	GameData.emit_signal("audio_settings_changed")

func set_bgm_muted(muted: bool) -> void:
	_bgm_suppressed = muted
	apply_audio_settings()

func set_bgm_mode(in_race: bool) -> void:
	_in_race_mode = in_race
	if not in_race:
		_race_intense = false
	_bgm_base_db = -6.0 if in_race else -3.0
	bgm_player = bgm_race_player if in_race else bgm_garage_player
	_record_event("bgm_race" if in_race else "bgm_garage")
	_sync_bgm_playback()

func set_race_music_intensity(intense: bool) -> void:
	if _race_intense != intense:
		_race_intense = intense
		if intense:
			_record_event("music_intense")

# ==============================================================================
# CORE ONE-SHOT & LOOP ENGINE (with rate limiting for zero Android crackle)
# ==============================================================================
func play_sfx(key: String, volume_db: float = -3.0, pitch: float = 1.0, bus_override: String = "") -> void:
	if not _can_play_sfx():
		return
	if not sfx_streams.has(key):
		return
	# Prevent identical SFX stacking on the same frame
	var now_ms := Time.get_ticks_msec()
	var last_ms := int(_last_sfx_time.get(key, -999))
	if now_ms - last_ms < 45 and key != "ui_click":
		return
	_last_sfx_time[key] = now_ms

	var p: AudioStreamPlayer = oneshot_pool[pool_idx]
	pool_idx = (pool_idx + 1) % oneshot_pool.size()
	p.bus = bus_override if bus_override != "" else "SFX"
	p.stream = sfx_streams[key]
	p.volume_db = clampf(volume_db, -40.0, 0.0)
	p.pitch_scale = clampf(pitch, 0.45, 2.4)
	p.play()
	_record_event("sfx:" + key)

func play_sfx_panned(key: String, pan_side: float, volume_db: float = -2.0, pitch: float = 1.0) -> void:
	if not _can_play_sfx():
		return
	if not sfx_streams.has(key):
		return
	var sp: AudioStreamPlayer2D = stereo_pool[stereo_idx]
	stereo_idx = (stereo_idx + 1) % stereo_pool.size()
	var vp_w := 1280.0
	var vp_h := 720.0
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		if sz.x > 10.0:
			vp_w = sz.x
			vp_h = sz.y
	# Pan cleanly left (-1) or right (+1) across stereo field
	sp.position = Vector2(vp_w * 0.5 + clampf(pan_side, -1.0, 1.0) * (vp_w * 0.42), vp_h * 0.5)
	sp.stream = sfx_streams[key]
	sp.volume_db = clampf(volume_db, -40.0, 0.0)
	sp.pitch_scale = clampf(pitch, 0.5, 2.2)
	sp.play()
	_record_event("sfx_pan:" + key)

func update_loop(key: String, active: bool, volume_db: float = -6.0, pitch: float = 1.0) -> void:
	if not loop_players.has(key):
		return
	var lp: AudioStreamPlayer = loop_players[key]
	if (not _can_play_sfx()) or (not active) or volume_db <= -38.0:
		if lp.playing:
			lp.stop()
		return
	if is_nan(volume_db) or is_inf(volume_db):
		volume_db = -8.0
	if is_nan(pitch) or is_inf(pitch):
		pitch = 1.0
	var target_db := clampf(volume_db, -38.0, -0.5)
	var target_pitch := clampf(pitch, 0.45, 2.5)
	if absf(lp.volume_db - target_db) > 0.25:
		lp.volume_db = target_db
	if absf(lp.pitch_scale - target_pitch) > 0.02:
		lp.pitch_scale = target_pitch
	if not lp.playing and lp.stream != null:
		lp.volume_db = target_db
		lp.pitch_scale = target_pitch
		lp.play()
		_record_event("loop_start:" + key)

func stop_all_loops() -> void:
	for k in loop_players.keys():
		var lp: AudioStreamPlayer = loop_players[k]
		if lp.playing:
			lp.stop()

# ==============================================================================
# NEED FOR SPEED SPECIALIZED AUDIO TRIGGERS
# ==============================================================================

# 1. Layered 3-band V10/V12 Engine RPM Blending (idle + mid growl + high scream)
func update_engine_rpm(rpm_norm: float, throttle: float, speed_norm: float, active: bool) -> void:
	if not active:
		update_loop("engine_idle_loop", false)
		update_loop("engine_mid_loop", false)
		update_loop("engine_high_loop", false)
		update_loop("engine_v12", false)
		return
	var r := clampf(rpm_norm, 0.0, 1.0)
	var spd := clampf(speed_norm, 0.0, 1.5)
	var load_boost := 1.5 if throttle >= 0.0 else -2.5

	# Smooth overlapping crossfade weights
	var w_idle := clampf(1.0 - r * 1.55, 0.0, 1.0)
	var w_mid := clampf(1.0 - absf(r - 0.50) * 2.15, 0.0, 1.0)
	var w_high := clampf((r - 0.42) * 1.85, 0.0, 1.0)

	# Ensure idle rumble never drops silently at grid
	if spd < 0.08:
		w_idle = maxf(w_idle, 0.85)

	# v10.5.0: Warm, realistic, non-fatiguing V10/V12 engine mix & natural RPM pitch range
	var idle_db := -13.5 + linear_to_db(maxf(0.01, w_idle)) + load_boost * 0.30
	var mid_db := -11.5 + linear_to_db(maxf(0.01, w_mid)) + load_boost * 0.45
	var high_db := -11.0 + linear_to_db(maxf(0.01, w_high)) + load_boost * 0.55

	update_loop("engine_idle_loop", w_idle > 0.05, idle_db, 0.85 + r * 0.30)
	update_loop("engine_mid_loop", w_mid > 0.05, mid_db, 0.80 + r * 0.52)
	update_loop("engine_high_loop", w_high > 0.05, high_db, 0.78 + r * 0.54 + maxf(0.0, spd - 1.0) * 0.14)
	# Keep legacy single engine_v12 silent so there is zero double-layer buzz
	update_loop("engine_v12", false)

# 2. Crisp Gear-Shift Turbo Blow-Off Valve (upshift) & Exhaust Backfire Pop (downshift)
func play_gear_shift(is_upshift: bool) -> void:
	if is_upshift:
		play_sfx("turbo_bov", -5.0, randf_range(0.95, 1.12), "EngineSiren")
		_record_event("gear_upshift_bov")
	else:
		play_sfx("exhaust_pop", -4.5, randf_range(0.90, 1.10), "EngineSiren")
		_record_event("gear_downshift_pop")

# 3. Cinematic Nitro Ignition Whoosh + Turbine Whine
func play_nitro_whoosh() -> void:
	play_sfx("nitro_whoosh", -2.0, randf_range(0.97, 1.06), "EngineSiren")
	duck_music(-3.5, 0.55)
	_record_event("nitro_whoosh")

# 4. Impact-Scaled Collisions (Light bump / Medium fender crunch / Heavy crash + glass shatter)
func play_collision(impact_speed: float) -> void:
	var spd := absf(impact_speed)
	if spd < 26.0:
		play_sfx("crash_light", -3.5, randf_range(0.92, 1.08))
		_record_event("collision_light")
	elif spd < 54.0:
		play_sfx("crash_medium", -2.0, randf_range(0.90, 1.10))
		duck_music(-3.5, 0.35)
		_record_event("collision_medium")
	else:
		play_sfx("crash_heavy", -0.8, randf_range(0.92, 1.06))
		duck_music(-5.0, 0.65)
		_record_event("collision_heavy")

# 5. Punchy Layered Explosion (sub-bass boom + fiery crackle + metallic debris)
func play_explosion(scale_val: float = 1.0) -> void:
	var db := clampf(-2.5 + (scale_val - 1.0) * 1.8, -4.0, -0.5)
	play_sfx("explosion_layered", db, randf_range(0.88, 1.10))
	duck_music(-5.0, 0.70)
	_record_event("explosion_layered")

# 6. 3D Spatial Police Siren with Distance Attenuation & Real Doppler Pitch Shift
func update_police_siren(active: bool, nearest_dist: float, closing_vel: float) -> void:
	if not active or nearest_dist > 140.0:
		update_loop("police_siren_loop", false)
		update_loop("police_siren", false)
		return
	var dist_norm := clampf(1.0 - (nearest_dist / 140.0), 0.0, 1.0)
	var siren_db := lerpf(-24.0, -3.5, pow(dist_norm, 1.35))
	# Real Doppler shift: approaching (+closing_vel) raises pitch, receding (-closing_vel) lowers pitch!
	var doppler_pitch := clampf(1.0 + clampf(closing_vel, -55.0, 55.0) / 170.0, 0.78, 1.32)
	update_loop("police_siren_loop", true, siren_db, doppler_pitch)
	update_loop("police_siren", false)
	if nearest_dist < 16.0:
		duck_music(-4.0, 0.25)

func play_police_radio(cue: String) -> void:
	var key := "police_radio_start"
	if cue == "escalate":
		key = "police_radio_escalate"
	elif cue == "escape":
		key = "police_radio_escape"
	play_sfx(key, -2.5, 1.0, "EngineSiren")
	duck_music(-4.5, 0.65)
	_record_event("police_radio:" + cue)

# 7. Player Dual-Tone Horn, AI Traffic Honk & Stereo High-Speed Near-Miss Doppler Whoosh
func play_player_horn() -> void:
	play_sfx("car_horn_dual", -2.0, randf_range(0.98, 1.02))
	_record_event("player_horn")

func play_traffic_honk(side: float) -> void:
	play_sfx_panned("traffic_horn_short", side, -4.0, randf_range(0.92, 1.12))
	_record_event("traffic_honk")

func play_near_miss(side: float, speed_kmh: float) -> void:
	var db := clampf(lerpf(-6.0, -1.0, clampf((speed_kmh - 140.0) / 180.0, 0.0, 1.0)), -6.0, -1.0)
	var pitch := clampf(0.92 + (speed_kmh - 140.0) / 480.0, 0.90, 1.35)
	play_sfx_panned("near_miss_whoosh", side, db, pitch)
	duck_music(-3.0, 0.30)
	_record_event("near_miss_whoosh")
